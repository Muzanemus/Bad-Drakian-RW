/mob/living/carbon/human
	var/npc_grab_chance = 10
	var/npc_guard_chance = 0
	var/npc_relentless = FALSE
	var/tmp/npc_misses = 0
	var/tmp/npc_last_attack
	var/tmp/npc_next_rearm = 0

/mob/living/carbon/human/species/goblin/npc
	npc_grab_chance = 25

/mob/living/carbon/human/species/orc/npc
	npc_grab_chance = 35

/mob/living/carbon/human/species/human/northern/highwayman
	npc_grab_chance = 20

/mob/living/carbon/human/species/human/northern/bog_deserters
	npc_guard_chance = 25

/mob/living/carbon/human/species/human/northern/deranged_knight
	npc_guard_chance = 20

/mob/living/carbon/human/species/skeleton/npc
	npc_relentless = TRUE

/mob/living/carbon/human/species/dwarfskeleton
	npc_relentless = TRUE

/mob/living/carbon/human/species/npc/deadite
	npc_grab_chance = 30
	npc_relentless = TRUE

/mob/living/carbon/human/proc/npc_needs_rest()
	return !npc_relentless && !HAS_TRAIT(src, TRAIT_DEADITE) && !HAS_TRAIT(src, TRAIT_INFINITE_STAMINA) && stamina >= max_stamina * 0.75

/mob/living/carbon/human/proc/npc_weapon_score(obj/item/weapon)
	if(!weapon || !(weapon.force_dynamic || weapon.force) || weapon.obj_broken || (weapon.item_flags & ABSTRACT))
		return 0
	var/skill = weapon.associated_skill ? get_skill_level(weapon.associated_skill) : 0
	return max(weapon.force_dynamic, weapon.force) + skill * 3

/mob/living/carbon/human/proc/npc_free_hand()
	for(var/hand in list(active_hand_index, get_inactive_hand_index()))
		if(hand && !get_item_for_held_index(hand) && !check_arm_grabbed(hand) && has_hand_for_held_index(hand, TRUE))
			return hand

/// Draw a backup or pick up an accessible weapon using normal item interaction.
/mob/living/carbon/human/proc/npc_rearm()
	if(world.time < npc_next_rearm || !(mobility_flags & MOBILITY_PICKUP) || HAS_TRAIT(src, TRAIT_CHUNKYFINGERS) || HAS_TRAIT(src, TRAIT_DEADITE))
		return FALSE
	if((get_active_held_item() && npc_counter_intent(active_hand_index)) || (get_inactive_held_item() && npc_counter_intent(get_inactive_hand_index())))
		return FALSE
	var/hand = npc_free_hand()
	if(!hand)
		return FALSE
	npc_next_rearm = world.time + 2 SECONDS
	var/list/candidates = list()
	for(var/slot in list(SLOT_BELT_L, SLOT_BELT_R, SLOT_BACK_L, SLOT_BACK_R))
		var/obj/item/backup = get_item_by_slot(slot)
		if(istype(backup, /obj/item/rogueweapon) && canUnEquip(backup))
			candidates += backup
	for(var/obj/item/dropped in view(1, src))
		if(isturf(dropped.loc) && dropped.force > 7 && !blacklistItems[dropped] && Adjacent(dropped))
			candidates += dropped
	var/obj/item/best
	var/best_score = 0
	for(var/obj/item/weapon in candidates)
		if(weapon.anchored || (weapon.resistance_flags & ON_FIRE) || weapon.acid_level > 20 || weapon.w_class == WEIGHT_CLASS_GIGANTIC)
			continue
		if(weapon.twohands_required && (get_num_arms() < 2 || get_active_held_item() || get_inactive_held_item() || HAS_TRAIT(src, TRAIT_TINY)))
			continue
		var/score = npc_weapon_score(weapon)
		if(score > best_score)
			best_score = score
			best = weapon
	if(!best || (hand != active_hand_index && !swap_hand(hand)))
		return FALSE
	used_hand = active_hand_index
	best.attack_hand(src)
	return next_move > world.time || (!QDELETED(best) && get_active_held_item() == best)

/mob/living/carbon/human/proc/npc_visible_armor(mob/living/carbon/human/opponent, zone)
	if(!istype(opponent))
		return ARMOR_CLASS_NONE
	var/protection = ARMOR_CLASS_NONE
	for(var/obj/item/clothing/garment in list(opponent.head, opponent.wear_armor, opponent.wear_pants))
		if(!garment.obj_broken && zone2covered(zone, garment.body_parts_covered_dynamic))
			protection = max(protection, garment.armor_class)
	return protection

/// Return an index because a hand swap rebuilds both intent lists.
/mob/living/carbon/human/proc/npc_counter_intent(hand, distance = 1, mob/living/victim)
	if(!(mobility_flags & MOBILITY_USE) || !hand || check_arm_grabbed(hand))
		return
	var/obj/item/weapon = get_item_for_held_index(hand)
	if(!has_hand_for_held_index(hand, !!weapon) || (weapon && (!weapon.force_dynamic || weapon.obj_broken || istype(weapon, /obj/item/grabbing))))
		return
	var/list/intents = hand == active_hand_index ? possible_a_intents : possible_offhand_intents
	var/armor = victim ? npc_visible_armor(victim, zone_selected) : ARMOR_CLASS_NONE
	var/best_score = -INFINITY
	var/best_index
	for(var/index in 1 to length(intents))
		var/datum/intent/attack = intents[index]
		if(attack.reach < distance)
			continue
		if(!weapon)
			if(istype(attack, INTENT_HARM) || istype(attack, /datum/intent/unarmed/claw))
				return index
			continue
		if(attack.no_attack || attack.tranged || attack.tshield || attack.no_early_release)
			continue
		if(!attack.allow_offhand)
			var/other_hand = hand == active_hand_index ? get_inactive_hand_index() : active_hand_index
			if(get_num_arms(FALSE) < 2 || get_item_for_held_index(other_hand))
				continue
		if(!victim)
			return index
		if(attack.cleave && !npc_safe_cleave(attack.cleave, victim))
			continue
		var/score = attack.damfactor * 10
		// A legal swing outside its effective range loses half damage and penetration.
		if(attack.effective_range && ishuman(victim) && (victim.mobility_flags & MOBILITY_STAND))
			var/spacing = get_dist(src, victim)
			if((attack.effective_range_type == EFF_RANGE_EXACT && spacing != attack.effective_range) \
				|| (attack.effective_range_type == EFF_RANGE_ABOVE && spacing < attack.effective_range) \
				|| (attack.effective_range_type == EFF_RANGE_BELOW && spacing > attack.effective_range))
				score -= 15
		if(armor >= ARMOR_CLASS_MEDIUM)
			score += attack.item_d_type == "blunt" ? 10 : (attack.item_d_type == "stab" ? 6 : 0)
		else if(attack.item_d_type == (armor ? "stab" : "slash"))
			score += 6
		if(stamina >= max_stamina * 0.5)
			score -= attack.releasedrain
		if(attack.type == npc_last_attack)
			score += npc_misses >= 2 ? -20 : 2
		if(score > best_score)
			best_score = score
			best_index = index
	return best_index

/mob/living/carbon/human/proc/npc_in_reach(mob/living/enemy)
	if(QDELETED(enemy) || !isturf(enemy.loc) || z != enemy.z)
		return FALSE
	if(Adjacent(enemy))
		return TRUE
	if(get_dist(src, enemy) != 2 || HAS_TRAIT(src, TRAIT_DEADITE) || istype(src, /mob/living/carbon/human/species/npc/deadite))
		return FALSE
	var/obj/item/weapon = get_active_held_item()
	if(!npc_counter_intent(active_hand_index, 2, enemy) && (weapon?.wielded || !npc_counter_intent(get_inactive_hand_index(), 2, enemy)))
		return FALSE
	return CheckToolReach(src, enemy, 2)

/mob/living/carbon/human/proc/npc_weapon_hand(mob/living/victim)
	for(var/hand in list(victim.active_hand_index, victim.get_inactive_hand_index()))
		var/obj/item/held = victim.get_item_for_held_index(hand)
		if(held?.force_dynamic && !(held.item_flags & ABSTRACT) && victim.canUnEquip(held))
			return hand == 1 ? BODY_ZONE_PRECISE_L_HAND : BODY_ZONE_PRECISE_R_HAND

/mob/living/carbon/human/proc/npc_aim_at_opening(mob/living/carbon/human/opponent)
	var/armed_hand = npc_weapon_hand(opponent)
	var/weapon_arm = armed_hand ? (armed_hand == BODY_ZONE_PRECISE_L_HAND ? BODY_ZONE_L_ARM : BODY_ZONE_R_ARM) : null
	var/best_score = -INFINITY
	var/best_zone = BODY_ZONE_CHEST
	for(var/zone in list(BODY_ZONE_CHEST, BODY_ZONE_HEAD, BODY_ZONE_L_ARM, BODY_ZONE_R_ARM, BODY_ZONE_L_LEG, BODY_ZONE_R_LEG))
		if(!opponent.get_bodypart(zone) || (zone == zone_selected && npc_misses >= 2))
			continue
		var/score = rand(0, 4) - npc_visible_armor(opponent, zone) * 3
		if(zone == weapon_arm)
			score += 3
		if(score > best_score)
			best_score = score
			best_zone = zone
	zone_selected = best_zone

/mob/living/carbon/human/proc/npc_safe_tile(turf/affected, mob/living/victim)
	for(var/mob/living/bystander in affected)
		if(bystander == src || bystander == victim || bystander.stat == DEAD)
			continue
		if((npc_is_ally(bystander) || !should_target(bystander)) && npc_can_see(bystander))
			return FALSE
	return TRUE

/mob/living/carbon/human/proc/npc_safe_cleave(datum/cleave_pattern/cleave, mob/living/victim)
	for(var/turf/affected in cleave.get_cleave_turfs(src, get_turf(victim)))
		if(!npc_safe_tile(affected, victim))
			return FALSE
	return TRUE

/// Forecast the same rotated footprint as deployment, including all delayed waves.
/mob/living/carbon/human/proc/npc_safe_special(datum/special_intent/special, mob/living/victim)
	if(!special || victim.z != z || !special.check_range(src, victim))
		return FALSE
	var/turf/origin = special.use_clickloc ? get_turf(victim) : get_step(src, dir)
	var/hits_target = FALSE
	for(var/list/offset in special.attack_coordinates(used_hand))
		var/turf/affected = special.grid_turf(origin, offset, dir)
		if(!affected)
			continue
		if(affected == victim.loc)
			hits_target = TRUE
		if(!npc_safe_tile(affected, victim))
			return FALSE
	return hits_target

/mob/living/carbon/human/proc/npc_can_use_special(mob/living/victim)
	var/obj/item/rogueweapon/weapon = get_active_held_item()
	if(!special_attacker || !istype(weapon) || !weapon.special || has_status_effect(/datum/status_effect/debuff/specialcd))
		return FALSE
	var/datum/special_intent/special = weapon.special
	var/skill = special.custom_skill ? special.custom_skill : weapon.associated_skill
	if(!skill || get_skill_level(skill) < SKILL_LEVEL_JOURNEYMAN)
		return FALSE
	if(istype(special, /datum/special_intent/committed_sweep))
		var/datum/special_intent/committed_sweep/sweep = special
		if(sweep.pending_callbacks)
			return FALSE
	var/cost = special.stamcost < 1 ? special.stamcost * max_stamina : special.stamcost
	return !would_exhaust(cost) && npc_safe_special(special, victim)
