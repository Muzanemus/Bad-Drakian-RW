#define ATTACKS_UNTIL_SWITCHING_UP 3 // How many attack a NPC will use on the same place before switching it up

/mob/living/carbon/human
	var/aggressive=0 //0= retaliate only
	var/frustration=0
	var/pathing_frustration=0
	var/pickupTimer=0
	var/list/friends = list()
	var/mob/living/target
	var/obj/item/pickupTarget
	var/atom/pathfinding_target
	var/mode = NPC_AI_OFF
	var/list/myPath = list()
	var/is_currently_pathing = FALSE
	var/list/blacklistItems = list()
	var/maxStepsTick = 7 // can move a screen's width in one turn
	var/resisting = FALSE
	var/pickpocketing = FALSE
	var/del_on_deaggro = null
	var/last_aggro_loss = null
	var/wander = TRUE
	var/ai_when_client = FALSE
	var/next_idle = 0
	var/next_seek = 0
	var/next_passive_detect = 0
	var/flee_in_pain = FALSE
	/// When is the next time we'll attempt to stand up?
	var/next_stand_attempt = 0
	var/resist_attempts = 0
	var/ai_currently_active = FALSE
	var/attack_speed = 0

	/// (BOOL) If TRUE, the mob will taunt players in certain situations. Psychological warfare!
	var/rude = FALSE
	/// (BOOL) If TRUE, the mob will attempt to climb trees to chase players. Evil!
	var/tree_climber = FALSE
	/// The number of steps moved so far, used to limit the total number of steps per turn + affect attack reaction time
	var/steps_moved_this_turn = 0
	/// Whether or not to check for targets above us.
	var/find_targets_above = TRUE

	// LEAPING
	/// The probability that an NPC will leap/jump if certain conditions are met.
	var/npc_jump_chance = 5
	/// If the NPC's target is more than this many tiles away, they will try to leap ahead on their path.
	var/npc_jump_distance = 4
	/// When above this amount of stamina (Stamina is stamina damage), the NPC will not attempt to jump.
	var/npc_max_jump_stamina = 50

	/// Attack Selection
	var/attack_on_zone = 1

	///What distance should we be checking for interesting things when considering idling/deidling? Defaults to AI_DEFAULT_INTERESTING_DIST
	var/interesting_dist = AI_DEFAULT_INTERESTING_DIST
	///our current cell grid
	var/datum/cell_tracker/our_cells

	//If we utilize special attacks or not; All is handled within do_best_melee_attack() chain.
	var/special_attacker = FALSE

	//If we utilize our intents further outside of strong intent.
	var/smart_combatant = FALSE

/mob/living/carbon/human/Initialize(mapload)
	. = ..()
	our_cells = new(interesting_dist, interesting_dist, 1, mode != NPC_AI_OFF)
	set_new_cells()

/mob/living/carbon/human/Destroy()
	our_cells = null
	return ..()

/mob/living/carbon/human/proc/IsStandingStill()
	return doing || resisting || pickpocketing

/mob/living/carbon/human/proc/npc_ai_active()
	return !QDELETED(src) && mode != NPC_AI_OFF && mode != NPC_AI_SLEEP && (!client || ai_when_client) && !isnull(get_turf(src))

/mob/living/carbon/human/proc/handle_ai()
	if(!npc_ai_active())
		return FALSE
	if(our_cells && !our_cells.vertical_range) // Converted player bodies can acquire NPC AI later.
		our_cells.vertical_range = 1
		set_new_cells()
		if(!npc_ai_active())
			return FALSE
	START_PROCESSING(SShumannpc,src)
	return TRUE

/mob/living/carbon/human/proc/check_mouth_grabbed()
	var/obj/item/bodypart/head/head = get_bodypart(BODY_ZONE_HEAD)
	if(!head)
		return FALSE
	for(var/obj/item/grabbing/grab in head.grabbedby)
		if(grab.sublimb_grabbed == BODY_ZONE_PRECISE_MOUTH)
			return TRUE
	return FALSE

/mob/living/carbon/human/proc/npc_should_resist(ignore_grab = FALSE)
	// zombie antags don't try to resist non-mouthgrabs
	if(mind?.has_antag_datum(/datum/antagonist/zombie) && !check_mouth_grabbed())
		ignore_grab ||= TRUE
	if(on_fire || buckled || restrained(ignore_grab = ignore_grab))
		return TRUE
	return FALSE

// Remember the next action on this grip so a new grab starts with a fresh decision.
/obj/item/grabbing
	var/tmp/npc_counter_next

/mob/living/carbon/human/proc/npc_handle_grab()
	if(!can_resist() || surrendering || HAS_TRAIT(src, TRAIT_PARALYSIS))
		return
	var/mob/living/grabber = pulledby
	if(!istype(grabber) || QDELETED(grabber) || grabber.pulling != src || grabber.compliance \
		|| !isturf(loc) || !isturf(grabber.loc) || !Adjacent(grabber) || !should_target(grabber))
		execute_resist()
		return

	npc_alert_allies(grabber)
	for(var/obj/item/grabbing/grip in grabbedby)
		if(QDELETED(grip) || grip.grabbee != grabber || grip.grabbed != src)
			continue
		// Resist and attacks share next_move. Alternate only while this grip lasts.
		var/const/poor_escape_chance = 20
		var/counter = grip.npc_counter_next
		if(isnull(counter))
			counter = get_grab_resist_chance(grabber) <= poor_escape_chance
		else if(!counter && smart_combatant)
			grip.npc_counter_next = TRUE
			if(npc_bait_grab(grabber, grip))
				return
		if(counter && !has_status_effect(/datum/status_effect/buff/clash) && can_perform_combat_action(grabber))
			grip.npc_counter_next = FALSE
			if(npc_counter_grab(grabber, grip))
				return
		grip.npc_counter_next = TRUE
		break
	execute_resist()

/// On the escape turn after a strike, guess that the opponent is still aiming at the limb they grabbed.
/mob/living/carbon/human/proc/npc_bait_grab(mob/living/grabber, obj/item/grabbing/grip)
	if(!ishuman(grabber) || grabber.grab_state < GRAB_AGGRESSIVE || HAS_TRAIT(src, TRAIT_DEADITE))
		return FALSE
	var/bait_zone = grip.limb_grabbed?.body_zone
	if(!bait_zone || bait_zone == BODY_ZONE_CHEST || !(/datum/rmb_intent/aimed in possible_rmb_intents))
		return FALSE
	if(has_status_effect(/datum/status_effect/buff/clash) || has_status_effect(/datum/status_effect/debuff/baitcd) || grabber.has_status_effect(/datum/status_effect/debuff/baited))
		return FALSE
	if(!can_perform_combat_action(grabber))
		return FALSE
	face_atom(grabber)
	zone_selected = bait_zone
	return npc_try_rmb_attack(/datum/rmb_intent/aimed, grabber)

/mob/living/carbon/human/proc/npc_counter_grab(mob/living/grabber, obj/item/grabbing/grip)
	face_atom(grabber)
	var/obj/item/weapon = get_active_held_item()
	var/attack_index = npc_counter_intent(active_hand_index, 1, grabber)
	var/switch_hands = FALSE
	if(!weapon?.wielded)
		var/obj/item/other_weapon = get_inactive_held_item()
		var/other_attack = npc_counter_intent(get_inactive_hand_index(), 1, grabber)
		var/stronger_weapon = other_weapon && (!weapon || other_weapon.force_dynamic > weapon.force_dynamic)
		if(other_attack && (!attack_index || stronger_weapon))
			attack_index = other_attack
			switch_hands = TRUE

	var/can_push = ishuman(grabber) && loc != grabber.loc && (mobility_flags & MOBILITY_STAND) && !IsKnockdown() && get_step(grabber, get_dir(src, grabber))
	// A kick breaks a passive grip outright and can knock a vulnerable grabber down.
	var/prefer_kick = !attack_index || grabber.grab_state < GRAB_AGGRESSIVE || HAS_TRAIT(src, TRAIT_STRONGKICK) \
		|| grabber.IsOffBalanced() || grabber.stamina >= grabber.max_stamina
	if(can_push && prefer_kick && npc_try_kick(grabber))
		return TRUE
	if(ishuman(grabber) && (istype(src, /mob/living/carbon/human/species/orc/npc) || get_skill_level(/datum/skill/combat/wrestling) >= SKILL_LEVEL_EXPERT))
		for(var/obj/item/grabbing/counter in held_items)
			if(counter.grabbed == grabber && istype(counter.limb_grabbed, /obj/item/bodypart/head) && npc_try_use_grab(grabber, counter))
				return TRUE
		if(!pulling && prob(35) && npc_try_make_grab(grabber, BODY_ZONE_HEAD))
			return TRUE

	if(!attack_index || (switch_hands && !swap_hand()))
		return FALSE
	used_hand = active_hand_index
	var/grip_hand = grabber.get_held_index_of_item(grip)
	if(!(mobility_flags & MOBILITY_STAND) && (grabber.mobility_flags & MOBILITY_STAND))
		zone_selected = pick(BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)
	else if(grip_hand)
		zone_selected = (grip_hand % 2) ? BODY_ZONE_L_ARM : BODY_ZONE_R_ARM
	else
		zone_selected = BODY_ZONE_CHEST

	weapon = get_active_held_item()
	if(weapon)
		rog_intent_change(attack_index)
		weapon.melee_attack_chain(src, grabber)
		return TRUE
	// A shove can loosen or break a grip once the grabber reaches 30% pain.
	var/shove_index = base_intents.Find(INTENT_DISARM)
	if(can_push && shove_index)
		var/mob/living/carbon/human/human_holder = grabber
		if(human_holder.get_complex_pain() >= human_holder.get_pain_threshold() * 0.3 && prob(50))
			return npc_unarmed_attack(grabber, shove_index)
	return npc_unarmed_attack(grabber, attack_index)

/mob/living/carbon/human/proc/process_ai()
	if(!npc_ai_active())
		walk_to(src, 0)
		return TRUE
	if(IsDeadOrIncap())
		walk_to(src,0)
		return stat == DEAD // only stop processing if we're dead-dead
	// we assume we're conscious after this point since we aren't dead or incapacitated
	if(client)
		if(!ai_when_client)
			walk_to(src,0)
			return TRUE //remove us from processing
	cmode = 1
	update_cone_show()
	steps_moved_this_turn = 0
	if(resisting) // already busy from a prior turn! stop!
		walk_to(src, 0)
		NPC_THINK("Still resisting, passing turn!")
		return // Your turn is already being used to continue a resist.
	if(npc_should_resist())
		resisting = TRUE
		walk_to(src,0)
		if(pulledby && !npc_should_resist(ignore_grab = TRUE))
			npc_handle_grab()
		else
			execute_resist()
		resisting = FALSE
		return
	if((mobility_flags & MOBILITY_CANSTAND) && !(mobility_flags & MOBILITY_STAND) && (world.time >= next_stand_attempt))
		resisting = TRUE
		npc_stand()
		resisting = FALSE
		return // Standing passes your turn, you can't attack.
	if(mode == NPC_AI_HUNT && (length(myPath) || npc_search_until) && !npc_update_pursuit())
		if(mode == NPC_AI_HUNT && npc_search_until && length(myPath))
			steps_moved_this_turn += move_along_path()
		return
	// If we're pathfinding somewhere, move along that path
	if(length(myPath) && (mode != NPC_AI_HUNT || !npc_needs_rest()))
		steps_moved_this_turn += move_along_path()
		// We could return here if we wanted to make moving use your turn.
	if(!npc_ai_active() || stat == DEAD) // Movement can outlast the chase.
		return TRUE
	if(mode == NPC_AI_HUNT && target && z != target.z && !npc_update_pursuit())
		return
	// Special case: Taunt people hiding in trees directly above us.
	var/turf/my_turf = get_turf(src)
	var/turf/their_turf = get_turf(target)
	if(mode == NPC_AI_HUNT && !IsDeadOrIncap() && !length(myPath) && their_turf && my_turf.z < their_turf.z && my_turf.Distance_cardinal_3d(their_turf, src) == 1 && istransparentturf(their_turf))
		// They're directly above us, now are they in a tree?
		var/obj/structure/flora/newbranch/the_branch = locate() in their_turf
		var/should_try_taunt = prob(5) // this is a var so that when debugging i can just set it to TRUE
		if(tree_climber && can_zTravel(their_turf, UP)) // TIME TO BE EVIL
			if(the_branch)
				// follow the branch to get to the tree
				var/obj/structure/flora/newtree/the_tree = locate() in get_step_multiz(the_branch, GLOB.reverse_dir[the_branch.dir]|DOWN)
				the_tree.attack_hand(src)
				return TRUE // climbing uses your turn
		else if(rude && should_try_taunt) // taunt the enemy!
			npc_taunt_target()
			// don't return, taunting is a free action
	if(!handle_combat())
		if(mode == NPC_AI_IDLE && !pickupTarget)
			npc_idle()
			if(del_on_deaggro && last_aggro_loss && (world.time >= last_aggro_loss + del_on_deaggro))
				if(deaggrodel())
					return TRUE

// separate override to ensure it happens last
/mob/living/carbon/human/process_ai()
	. = ..()
	// TODO: Better converted-deadite AI than this.
	if(mind?.has_antag_datum(/datum/antagonist/zombie))
		try_do_deadite_idle() // sort of a misnomer, just handles zombie noises

/mob/living/carbon/human/proc/npc_stand()
	if(next_move > world.time)
		return
	walk_to(src, 0) // no walking while you stand up
	NPC_THINK("Trying to stand!")
	if(stand_up())
		next_stand_attempt = world.time
	else
		// Wait 1-3 seconds between attempts.
		next_stand_attempt = world.time + rand(1 SECONDS, 3 SECONDS)

/mob/living/carbon/human/proc/npc_idle()
	if(m_intent == MOVE_INTENT_SNEAK)
		return
	if(world.time < next_idle)
		return

	NPC_THINK("Idle...")
	next_idle = world.time + rand(3 SECONDS, 5 SECONDS)

	if((mobility_flags & MOBILITY_MOVE) && isturf(loc) && wander)
		if(prob(50))
			var/turf/T = get_step(loc, pick(GLOB.cardinals))
			if(T && T.can_traverse_safely(src)) // Don't wander into lava or open space unless we're immune to it/can't fall.
				step_towards(src, T, cached_multiplicative_slowdown)
		else
			setDir(turn(dir, pick(90, -90)))

	if(prob(3))
		emote("idle")

/mob/living/carbon/human/proc/deaggrodel()
	if(!isturf(loc))
		return FALSE // Stored in a shapeshift holder or carried, not loose scenery to clean up
	if(mind || key) // A player owns this body, never despawn it. Checked here to cover every path that can seat a player
		del_on_deaggro = null
		return FALSE
	if(aggressive)
		for(var/mob/living/L in view(3)) // scan for enemies
			if( should_target(L) && (L != src))
				if(!L.looks_dead())
					retaliate(L)
					return FALSE
	if(!target)
//		var/escape_path
//		for(var/obj/structure/flora/RT in view(6, src))
//			if(istype(RT,/obj/structure/table/wood/treestump))
//				continue
//			if(istype(RT,/obj/structure/flora/roguetree))
//				escape_path = RT
//				break
//			if(istype(RT,/obj/structure/flora/rogueshroom))
//				escape_path = RT
//				break
	//	if(escape_path)
		qdel(src)
		return TRUE

/// Attempts to jump towards our next pathfinding step if it's far enough, or our target if we don't have a path planned.
/mob/living/carbon/human/proc/npc_try_jump(force = FALSE)
	if(npc_search_until || QDELETED(target) || pathfinding_target != target || npc_needs_rest() || !prob(npc_jump_chance) || !npc_can_see(target))
		return FALSE
	if(next_move > world.time) // Jumped too recently!
		return FALSE
	if(stamina > npc_max_jump_stamina)
		NPC_THINK("Too little stamina to jump, skipping! My current stamina is [stamina], max is [npc_max_jump_stamina].")
		return FALSE
	var/turf/our_turf = get_turf(src)
	if(our_turf.Distance_cardinal(get_turf(target), src) <= npc_jump_distance)
		return FALSE
	if(!check_armor_skill() || get_item_by_slot(SLOT_LEGCUFFED)) // don't even try if we could only make it 1 tile
		return FALSE
	// Find the turf to jump to.
	var/atom/jump_destination
	var/old_m_intent = m_intent
	m_intent = MOVE_INTENT_RUN
	var/jump_range = get_jump_range()
	var/squared_jump_range = jump_range ** 2
	/// used when trying to intentionally overshoot to move quicker
	var/squared_jump_range_bonus = HAS_TRAIT(src, TRAIT_LEAPER) ? squared_jump_range : (jump_range + 1) ** 2
	// if we have no path or can try to jump ahead in a straight line, try it
	if(!length(myPath) || inLineOfTravel(src, target))
		jump_destination = target
	else
		// Find the farthest-along tile in our path that's within range and closest to our target.
		// Basically: Try to cut ahead.
		var/min_squared_distance = INFINITY
		for(var/i in 1 to length(myPath))
			var/turf/new_destination = myPath[i]
			var/new_squared_distance = get_dist_euclidean_squared(target, new_destination)
			var/new_jump_dist = get_dist_euclidean_squared(src, new_destination)
			if(!new_destination.can_traverse_safely(src))
				continue
			if(new_squared_distance > min_squared_distance)
				continue
			// Handle intentional overshoot
			if(new_jump_dist > squared_jump_range && squared_jump_range_bonus > new_jump_dist)
				var/turf/prior_turf = get_step_towards(new_destination, src) // backtrack a tile
				if(!prior_turf.can_traverse_safely(src)) // we'd be in danger if we tried to overshoot
					continue
			if(new_jump_dist <= squared_jump_range_bonus && inLineOfTravel(src, new_destination))
				jump_destination = new_destination
				min_squared_distance = new_squared_distance
	if(!jump_destination)
		return FALSE
	var/jump_dist = get_dist_euclidean_squared(src, jump_destination)
	if(jump_dist < (jump_range - 1) ** 2) // check if we can just do a slower jump to save stam
		m_intent = MOVE_INTENT_WALK
	else if(!HAS_TRAIT(src, TRAIT_LEAPER)) // handle overshoot checks
		if(jump_dist <= squared_jump_range) // we're not intending to explicitly overshoot
			var/overshoot_dir = get_dir(src, jump_destination)
			var/turf/overshoot_turf = get_step(jump_destination, overshoot_dir)
			if(overshoot_turf.density || !overshoot_turf.can_traverse_safely(src))
				// we'd overshoot and land somewhere unsafe, or slam into a wall
				return FALSE
	if(jump_dist > 1)
		NPC_THINK("Trying to jump to [jump_destination]!")
		if(mmb_intent?.type != INTENT_JUMP)
			mmb_intent = new INTENT_JUMP(src) // switch to jump intent
		used_intent = mmb_intent
		var/list/jump_path = myPath
		. = jump_action(jump_destination)
		used_intent = a_intent
		QDEL_NULL(mmb_intent) // unset our intent after
		m_intent = old_m_intent
		// Landing may have put us to sleep or interrupted the chase.
		if(. && myPath == jump_path && npc_ai_active() && stat != DEAD && npc_can_see(target))
			clear_path()
			start_pathing_to(target) // regenerate path now that we've jumped
		return
	m_intent = old_m_intent
	return FALSE

/// Force the NPC to jump to a specific destination. Handles
/mob/living/carbon/human/proc/npc_try_jump_to(atom/jump_destination)
	if(!jump_destination)
		return FALSE
	if(next_move > world.time) // Jumped too recently!
		return FALSE
	var/old_m_intent = m_intent
	m_intent = MOVE_INTENT_RUN
	var/jump_range = get_jump_range()
	var/jump_dist = get_dist_euclidean_squared(src, jump_destination)
	if(jump_dist < (jump_range - 2) ** 2) // check if we can just do a slower jump to save stam
		m_intent = MOVE_INTENT_WALK
	if(jump_dist > 0)
		NPC_THINK("Trying to jump to [jump_destination]!")
		if(mmb_intent?.type != INTENT_JUMP)
			mmb_intent = new INTENT_JUMP(src) // switch to jump intent
		used_intent = mmb_intent
		. = jump_action(jump_destination) // return whether the jump succeeded or failed
		used_intent = a_intent
		QDEL_NULL(mmb_intent) // unset our intent after
		m_intent = old_m_intent
		return
	m_intent = old_m_intent
	return FALSE

/// unsets my_path if it's not valid. that's it that's the proc
/mob/living/carbon/human/proc/validate_path()
	var/give_up = FALSE
	if(pathing_frustration > 8)
		NPC_THINK("Giving up on this path because of frustration!")
		give_up = TRUE
	if(length(myPath) && get_dist(src, myPath[1]) > 5)
		NPC_THINK("Giving up on this path because of distance!")
		give_up = TRUE
	if(give_up)
		clear_path()
	return !give_up // returns TRUE if the path is valid, FALSE otherwise

/mob/living/carbon/human/proc/clear_path()
	myPath = list()
	pathing_frustration = 0
	pathfinding_target = null

/// progress along an existing path or cancel it
/// returns # of steps taken
/mob/living/carbon/human/proc/move_along_path()
	if(!length(myPath))
		// no path, quit early
		NPC_THINK("Tried to move along a nonexistent path?!")
		return 0

	if(get_dist(src, myPath[1]) > 3) // too far away from our current path to continue
		if(!npc_try_jump()) // try jumping to get back on course
			pathing_frustration++
			NPC_THINK("TOO FAR! Strike [pathing_frustration]!")
			return 0
	// var/move_started = world.time
	var/old_pathfinding_target = pathfinding_target
	var/steps_to_take = maxStepsTick - steps_moved_this_turn // if this isn't our first movement step, limit how many we can take
	for(var/movement_turn in 1 to steps_to_take)
		if(QDELETED(src) || !npc_ai_active())
			return
		if(!length(myPath))
			NPC_THINK("MOVEMENT TURN [movement_turn]: Path complete!")
			return
		if(mode == NPC_AI_HUNT && pathfinding_target == target)
			if(!npc_can_see(target) || npc_in_reach(target))
				clear_path()
				return
			npc_last_seen = target.loc
		// Try jumping prior to validation to avoid losing our path from being too far away.
		// Basically a catch-up step. Won't run every time.
		if(npc_try_jump())
			NPC_THINK("MOVEMENT TURN [movement_turn]: Jumped, waiting 1ds!")
			sleep(1)
			continue
		if(!validate_path())
			NPC_THINK("MOVEMENT TURN [movement_turn]: Path invalidated!")
			return
		if(pathfinding_target != old_pathfinding_target)
			NPC_THINK("Changed pathfinding target, ending movement!")
			return
		// We have a valid path, but our target might be next to us due to movement. Check and bail if so.
		// Only apply this to movables; if we're going to a specific turf we want to go ONTO it.
		else if(ismovable(pathfinding_target) && z == pathfinding_target.z && Adjacent(pathfinding_target))
			clear_path()
			return
		var/movespeed = cached_multiplicative_slowdown // this is recalculated on Moved() so we don't need to do it ourselves
		if(!(mobility_flags & MOBILITY_MOVE) || IsDeadOrIncap() || IsStandingStill() || is_move_blocked_by_grab())
			NPC_THINK("MOVEMENT TURN [movement_turn]: Waiting to move!")
			sleep(1) // wait 1ds to see if we're finished/recovered
			continue
		// this is unnecessary, we don't re-call handle_ai until this is done
/* 		if(world.time > (move_started + /datum/controller/subsystem/humannpc::wait))
			// we ran out of time and started the next tick!
			NPC_THINK("MOVEMENT TURN [movement_turn]: Out of time to move!")
			return */
		var/turf/next_path_turf = myPath[1]
		var/move_dir = get_dir(src, myPath[1])
		var/turf/next_step = get_step(src, move_dir)
		if(next_path_turf.z != z) // if moving up or down z-levels, need specific checks
			var/obj/structure/stairs/the_stairs = locate() in get_turf(src)
			if(!the_stairs && HAS_TRAIT(src, TRAIT_ZJUMP)) // do a fancy Z-jump!
				var/list/jump_path = myPath
				var/jumped = npc_try_jump_to(next_path_turf)
				if(myPath != jump_path || !npc_ai_active() || stat == DEAD)
					return
				if(jumped)
					pathing_frustration = 0
					myPath -= myPath[1]
					NPC_THINK("MOVEMENT TURN [movement_turn]: Z-jump succeeded, movement on cooldown for [movespeed/10] seconds!")
					sleep(movespeed) // wait until next move
				else
					var/time_to_wait = AmountOffBalanced() || (1 SECONDS)
					NPC_THINK("MOVEMENT TURN [movement_turn]: Z-jump failed, trying again in [time_to_wait/10] seconds!")
					pathing_frustration++
					sleep(time_to_wait)
				continue
			// if moving up, go in the direction of the stairs, else go the opposite direction
			if(the_stairs)
				move_dir = next_path_turf.z > z ? the_stairs.dir : GLOB.reverse_dir[the_stairs.dir]
				next_step = the_stairs.get_target_loc(move_dir)
		if(!next_step)
			pathing_frustration++
			NPC_THINK("MOVEMENT TURN [movement_turn]: Unable to find turf to move to! Strike [pathing_frustration]!")
			myPath -= myPath[1]
			continue
		if(!next_step.can_traverse_safely(src)) // some sort of hazard we'd want to jump over!
			var/old_m_intent = m_intent
			var/turf/jump_turf = LAZYACCESS(myPath, 2)
			if(jump_turf && !jump_turf.can_traverse_safely(src)) // we can jump 2-tile gaps if we sprint
				jump_turf = LAZYACCESS(myPath, 3)
				if(jump_turf)
					m_intent = MOVE_INTENT_RUN
			if(!jump_turf) // our path's screwed, give up and try again later
				clear_path()
				return
			var/list/gap_path = myPath
			var/did_jump = npc_try_jump_to(jump_turf)
			m_intent = old_m_intent
			if(myPath != gap_path || !npc_ai_active() || stat == DEAD)
				return
			if(did_jump)
				myPath.Cut(1, 3)
				pathing_frustration = 0
				NPC_THINK("MOVEMENT TURN [movement_turn]: Movement on cooldown for [movespeed/10] seconds!")
				sleep(movespeed) // wait until next move
			else
				var/time_to_wait = AmountOffBalanced() || (1 SECONDS)
				NPC_THINK("MOVEMENT TURN [movement_turn]: Jump failed, trying again in [time_to_wait/10] seconds!")
				pathing_frustration++
				sleep(time_to_wait)
			continue
		else if(!step(src, move_dir, cached_multiplicative_slowdown) && (next_step.climbable_atom_count > 0)) // try to move onto or along our path
			for(var/obj/structure/O in next_step)
				if(O.density && O.climbable)
					NPC_THINK("MOVEMENT TURN [movement_turn]: Trying to climb over [O]!")
					O.climb_structure(src)
					break
		if(loc != next_step) // movement failed and so did climb_structure
			pathing_frustration++
			NPC_THINK("MOVEMENT TURN [movement_turn]: Move failed! Strike [pathing_frustration]!")
			sleep(1)
		else if(length(myPath) && loc == myPath[1]) // if we made it to the right part of our path
			.++
			pathing_frustration = 0
			myPath -= myPath[1]
			NPC_THINK("MOVEMENT TURN [movement_turn]: Movement on cooldown for [movespeed/10] seconds!")
			sleep(movespeed) // wait until next move
// blocks, but only while path is being calculated
/mob/living/carbon/human/proc/start_pathing_to(new_target)
	if(!new_target)
		back_to_idle()
		return FALSE
	pathfinding_target = new_target
	var/turf/turf_of_target = get_turf(new_target)
	if(!turf_of_target)
		back_to_idle()
		return FALSE
	if(is_currently_pathing)
		NPC_THINK("Already pathing!")
		return FALSE
	if(!length(myPath)) // need a new path
		var/const/MAX_RANGE_FIND = 32
		NPC_THINK("Pathfinding to [pathfinding_target]...")
		is_currently_pathing = TRUE
		var/list/new_path = get_path_to(src, turf_of_target, TYPE_PROC_REF(/turf, Heuristic_cardinal_3d), MAX_RANGE_FIND + 1, 250, 1, adjacent = TYPE_PROC_REF(/turf, reachableTurftest3d))
		if(QDELETED(src))
			return FALSE
		is_currently_pathing = FALSE
		if(!npc_ai_active() || pathfinding_target != new_target)
			return FALSE
		myPath = new_path
		if(length(myPath))
			myPath -= get_turf(src) // remove the turf we start on
			pathing_frustration = 0
			NPC_THINK("Found a path with length [length(myPath)]!")
			return TRUE
	NPC_THINK("Failed to find a path!")
	//too far away or pathing failed; don't immediately lose aggro though
	return FALSE

// taken from /mob/living/carbon/human/interactive/
/mob/living/carbon/human/proc/IsDeadOrIncap(checkDead = TRUE)
	if(!(mobility_flags & MOBILITY_FLAGS_INTERACTION))
		return TRUE
	if(health <= 0 && checkDead)
		return TRUE
	if(incapacitated(ignore_restraints = TRUE))
		return TRUE
	return FALSE

/mob/living/carbon/human/proc/equip_item(obj/item/I)
	if(I.loc == src)
		return TRUE

	if(!I.anchored && put_in_hands(I))
		return TRUE

	if(!QDELETED(I) && !blacklistItems[I])
		blacklistItems[I] = TRUE
		RegisterSignal(I, COMSIG_QDELETING, PROC_REF(forget_rejected_weapon))
	return FALSE

/mob/living/carbon/human/proc/forget_rejected_weapon(obj/item/source)
	SIGNAL_HANDLER
	blacklistItems -= source

/mob/living/carbon/human/proc/pickup_and_wear(obj/item/clothing/C)
	if(!equip_to_appropriate_slot(C))
		monkeyDrop(get_item_by_slot(C)) // remove the existing item if worn
		addtimer(CALLBACK(src, PROC_REF(equip_to_appropriate_slot), C), 5)

/mob/living/carbon/human/proc/monkeyDrop(obj/item/A)
	if(A)
		dropItemToGround(A, TRUE)

/mob/living/carbon/human/resist_restraints()
	var/obj/item/I = null
	if(handcuffed)
		I = handcuffed
	else if(legcuffed)
		I = legcuffed
	if(I)
		changeNext_move(CLICK_CD_BREAKOUT)
		last_special = world.time + CLICK_CD_BREAKOUT
		cuff_resist(I)

/mob/living/carbon/human/proc/should_target(mob/living/L)
	if(HAS_TRAIT(src, TRAIT_PACIFISM))
		return FALSE

	if(L == src)
		return FALSE

	if (L.alpha == 0 && L.rogue_sneaking)
		return FALSE

	if(!is_in_zweb(src.z,L.z))
		return FALSE

	// a body that looks dead is left alone, whether or not it really is
	if(L.looks_dead())
		return FALSE

	if(L.InFullCritical())
		return FALSE

	if(L.name in friends)
		return FALSE

	if(enemies[L])
		return TRUE

	if(aggressive && !faction_check_mob(L))
		return TRUE

	return FALSE

/mob/living/carbon/human/proc/should_flee_from(mob/living/L)
	if (L == src)
		return FALSE

	if (L.alpha == 0 && L.rogue_sneaking)
		return FALSE

	if(!is_in_zweb(src.z,L.z))
		return FALSE

	if(L.stat >= UNCONSCIOUS)
		return FALSE

	if(L.InFullCritical())
		return FALSE

	if(L.name in friends)
		return FALSE

	if(enemies[L])
		return TRUE

	if(faction_check_mob(L))
		return FALSE

	if(ishuman(L))
		var/mob/living/carbon/human/human_attacker = L
		return human_attacker.client || human_attacker.aggressive

	if(istype(L, /mob/living/simple_animal/hostile/retaliate))
		var/mob/living/simple_animal/hostile/retaliate/retaliator = L
		return retaliator.aggressive
	else if(istype(L, /mob/living/simple_animal/hostile))
		return TRUE
	
	return FALSE

/mob/living/carbon/human/proc/npc_try_backstep()
	// JUKE: backstep after attacking if you're fast and have movement left
	var/const/base_juke_chance = 5
	// for every point of STASPD above 10 you get an extra 5% juke chance
	var/const/min_spd_for_juke = 10
	var/const/juke_per_overspd = 5
	if(mind?.has_antag_datum(/datum/antagonist/zombie)) // deadites cannot juke
		return FALSE
	if(!target)
		return FALSE
	if(steps_moved_this_turn >= maxStepsTick) // no movement left over
		return FALSE
	var/juke_spd_bonus = STASPD > min_spd_for_juke ? (STASPD - min_spd_for_juke) * juke_per_overspd : 0
	if(!prob(base_juke_chance + juke_spd_bonus))
		NPC_THINK("Failed juke roll ([base_juke_chance + juke_spd_bonus]%)!")
		return FALSE
	NPC_THINK("Succeeded juke roll ([base_juke_chance + juke_spd_bonus]%)!")
	set_tempfixeye(TRUE) //Change icon to 'target' red eye
	if(!fixedeye) //If fixedeye isn't already enabled, we need to set this var
		nodirchange = TRUE
	var/list/newPath = list()
	var/turf/lastTurf
	// Use up to half your remaining distance, with a minimum of one tile.
	var/juke_distance = rand(1, ceil((maxStepsTick - steps_moved_this_turn)/2))
	for(var/i in 1 to juke_distance)
		// pick random turfs to juke to until we're out of movement
		var/list/turf/juke_candidates = get_dodge_destinations(target, lastTurf)
		if(!length(juke_candidates))
			break
		lastTurf = pick(juke_candidates)
		newPath += lastTurf
	if(!length(newPath))
		return FALSE
	// temporarily force us to use the juke path
	myPath = newPath
	var/old_pathfinding_target = pathfinding_target
	pathfinding_target = myPath[1]
	steps_moved_this_turn += move_along_path()
	// Movement may yield and let another action cancel or replace the path.
	if(myPath == newPath)
		pathfinding_target = old_pathfinding_target
	set_tempfixeye(FALSE)
	if(!fixedeye)
		nodirchange = FALSE
	return TRUE // juke succeeded

/mob/living/carbon/human/proc/handle_combat()
	switch(mode)
		if(NPC_AI_IDLE)
			if(world.time >= next_seek)
				next_seek = world.time + 3 SECONDS
				npc_seek_enemy()

		if(NPC_AI_HUNT)
			if(!npc_update_pursuit())
				return TRUE
			if(aggressive && world.time >= next_seek)
				next_seek = world.time + 3 SECONDS
				npc_seek_enemy()
			if(mode != NPC_AI_HUNT || QDELETED(target))
				return TRUE
			m_intent = MOVE_INTENT_WALK
			if(flee_in_pain && !npc_relentless && target.stat == CONSCIOUS && get_complex_pain() >= STAWIL * 9)
				if(pulling == target)
					stop_pulling()
				npc_alert_allies(target)
				mode = NPC_AI_FLEE
				m_intent = MOVE_INTENT_RUN
				clear_path()
				return TRUE
			if(frustration >= 15)
				back_to_idle()
				return TRUE
			if(npc_needs_rest() && !pulledby)
				if(pulling == target)
					stop_pulling()
				if(pathfinding_target || length(myPath))
					clear_path()
				face_atom(target)
				if(Adjacent(target))
					if(!npc_reposition(target, TRUE) && next_move <= world.time)
						npc_try_rmb_attack(/datum/rmb_intent/riposte, target)
				return TRUE
			if(next_move <= world.time && !has_status_effect(/datum/status_effect/buff/clash) && npc_rearm())
				return TRUE
			if(!npc_in_reach(target))
				frustration++
				validate_path()
				if(!length(myPath) && world.time >= npc_next_path)
					npc_next_path = world.time + 1 SECONDS
					start_pathing_to(target)
				return TRUE
			if(pathfinding_target || length(myPath))
				clear_path()
			frustration = 0
			face_atom(target)
			var/mob/living/opponent = target
			var/special_ready = special_attacker && !has_status_effect(/datum/status_effect/debuff/specialcd)
			if(monkey_attack(opponent))
				steps_moved_this_turn++
				// A delayed special can still require adjacency when its damage resolves.
				if(special_ready && has_status_effect(/datum/status_effect/debuff/specialcd))
					return TRUE
				if(!npc_ai_active() || target != opponent || !npc_can_see(opponent) || pulling || pulledby || has_status_effect(/datum/status_effect/buff/clash))
					return TRUE
				if(Adjacent(opponent) && npc_counter_intent(active_hand_index, 2))
					npc_reposition(opponent, TRUE)
				else if(Adjacent(opponent) && !npc_reposition(opponent) && !npc_relentless && opponent.stamina < opponent.max_stamina * 0.8)
					npc_try_backstep()
			return TRUE

		if(NPC_AI_FLEE)
			var/const/NPC_FLEE_DISTANCE = 8
			if(!npc_can_see(target) || target.stat != CONSCIOUS)
				target = null
				walk(src, 0)
			if(!target || get_dist(src, target) >= NPC_FLEE_DISTANCE)
				// try to flee from any enemies who aren't incapacitated
				for(var/mob/living/bystander in view(src, 7))
					if(ishuman(bystander))
						var/mob/living/carbon/human/human_bystander = bystander
						if(human_bystander.IsDeadOrIncap())
							continue
					else if(bystander.stat != CONSCIOUS)
						continue
					// found an enemy who might be able to hurt us!
					// if our current candidate is closer, ignore this one
					if(target && (get_dist(src, target) <= get_dist(src, bystander)))
						continue
					// don't flee from a cow or chicken just because you hate them
					if(should_flee_from(bystander) && npc_can_see(bystander))
						target = bystander // We're trying to run from this person now
			if(!target || get_dist(src, target) >= NPC_FLEE_DISTANCE)
				NPC_THINK("Done fleeing!")
				back_to_idle()
			else if(!is_move_blocked_by_grab()) // try to run offscreen if we aren't being grabbed by someone else
				NPC_THINK("Fleeing from [target]!")
				// todo: use A* to find the shortest path to the farthest tile away from the flee target?
				walk_away(src, target, NPC_FLEE_DISTANCE, cached_multiplicative_slowdown)
			else // can't flee and can't move, stop walking!
				NPC_THINK("I can't flee from [target]!")
				walk(src, 0)
			return TRUE

	return IsStandingStill()


/mob/living/carbon/human/proc/end_npc_pursuit()
	last_aggro_loss = world.time
	npc_last_seen = null
	npc_search_until = 0
	npc_next_path = 0
	npc_last_attack = null
	npc_recent_attacker = null
	npc_repeated_hit = FALSE
	npc_misses = 0
	target = null
	clear_path()
	frustration = 0

/mob/living/carbon/human/proc/back_to_idle()
	NPC_THINK("Losing interest in [target]!")
	if(pulling)
		stop_pulling()
	end_npc_pursuit()
	mode = NPC_AI_IDLE
	m_intent = MOVE_INTENT_WALK
	rog_intent_change(1)
	walk_to(src,0)

/mob/living/carbon/human/proc/npc_select_intent(intent_type)
	for(var/index in 1 to length(possible_a_intents))
		var/datum/intent/choice = possible_a_intents[index]
		if(choice.type == intent_type)
			rog_intent_change(index)
			return TRUE
	return FALSE

/mob/living/carbon/human/proc/npc_smash_target(mob/living/victim, obj/item/grabbing/grip)
	if(!(mobility_flags & MOBILITY_STAND) || !grip.limb_grabbed || !iscarbon(victim))
		return
	for(var/obj/structure/obstacle in view(1, src))
		if(obstacle.blade_dulling == DULLING_CUT || (!(obstacle.obj_flags & CAN_BE_HIT) && !grip.obj_flags_ignore))
			continue
		if(Adjacent(obstacle) && victim.Adjacent(obstacle))
			return obstacle
	for(var/turf/surface in range(1, src))
		if(!surface.max_integrity || !Adjacent(surface) || !victim.Adjacent(surface))
			continue
		if((victim.mobility_flags & MOBILITY_STAND) ? isclosedturf(surface) : isopenturf(surface))
			return surface

/mob/living/carbon/human/proc/npc_try_use_grab(mob/living/victim, obj/item/grabbing/grip)
	if(QDELETED(grip) || grip.grabbed != victim || grip.grabbee != src || pulling != victim || !Adjacent(victim))
		return FALSE
	var/hand = get_held_index_of_item(grip)
	if(!hand || check_arm_grabbed(hand) || !has_hand_for_held_index(hand, TRUE) || (active_hand_index != hand && !swap_hand(hand)))
		return FALSE
	used_hand = hand
	if(istype(grip.limb_grabbed, /obj/item/bodypart/head) && iscarbon(victim) && (pulledby == victim || istype(src, /mob/living/carbon/human/species/orc/npc)))
		var/mob/living/carbon/opponent = victim
		if(get_bodypart(BODY_ZONE_HEAD) && opponent.get_bodypart(BODY_ZONE_HEAD) == grip.limb_grabbed)
			rog_intent_change(1)
			grip.melee_attack_chain(src, src)
			return TRUE
	if(grip.grab_state < GRAB_AGGRESSIVE)
		if(!(victim.status_flags & CANPUSH) || HAS_TRAIT(victim, TRAIT_PUSHIMMUNE) || !npc_select_intent(/datum/intent/grab/upgrade))
			return FALSE
	else if(isitem(grip.sublimb_grabbed))
		if(!npc_select_intent(/datum/intent/grab/twistitem))
			return FALSE
	else if(grip.sublimb_grabbed == BODY_ZONE_PRECISE_L_HAND || grip.sublimb_grabbed == BODY_ZONE_PRECISE_R_HAND)
		var/obj/item/held = victim.get_item_for_held_index(grip.sublimb_grabbed == BODY_ZONE_PRECISE_L_HAND ? 1 : 2)
		if(!held || (held.item_flags & ABSTRACT) || !victim.canUnEquip(held) || !npc_select_intent(/datum/intent/grab/disarm))
			return FALSE
	else if((victim.mobility_flags & MOBILITY_STAND) && (mobility_flags & MOBILITY_STAND) && !buckled && npc_select_intent(/datum/intent/grab/shove))
		zone_selected = BODY_ZONE_CHEST
	else if(!npc_select_intent(/datum/intent/grab/choke))
		if(npc_select_intent(/datum/intent/grab/smash))
			var/atom/surface = npc_smash_target(victim, grip)
			if(surface)
				grip.melee_attack_chain(src, surface)
				return TRUE
		if(!npc_select_intent(/datum/intent/grab/twist))
			return FALSE
	grip.melee_attack_chain(src, victim)
	return TRUE

/mob/living/carbon/human/proc/npc_try_make_grab(mob/living/victim, desired_zone)
	if(pulling || !Adjacent(victim) || !(mobility_flags & MOBILITY_USE) || HAS_TRAIT(victim, TRAIT_GRABIMMUNE))
		return FALSE
	if(!(mobility_flags & MOBILITY_STAND) && (victim.mobility_flags & MOBILITY_STAND))
		return FALSE
	var/hand = npc_free_hand()
	if(!hand || (hand != active_hand_index && !swap_hand(hand)) || !npc_select_intent(INTENT_GRAB))
		return FALSE
	used_hand = hand
	if(desired_zone)
		zone_selected = desired_zone
	else
		npc_choose_grab_zone(victim)
	// The normal unarmed chain handles stamina and may immediately rebuild our intents.
	var/delay = get_rmb_clickcd(used_intent.clickcd)
	UnarmedAttack(victim, TRUE)
	changeNext_move(delay)
	if(!get_active_held_item())
		rog_intent_change(1)
	return TRUE

/mob/living/carbon/human/proc/npc_try_grapple(mob/living/victim)
	var/obj/item/grabbing/grip = get_active_held_item()
	if(!istype(grip))
		grip = get_inactive_held_item()
	if(istype(grip) && grip.grabbee == src)
		var/obj/item/other = get_active_held_item() == grip ? get_inactive_held_item() : get_active_held_item()
		if(grip.grabbed != victim || (other && other.force_wielded > other.force && npc_misses >= 2))
			stop_pulling()
			return FALSE
		if(!other || prob(65))
			if(npc_try_use_grab(victim, grip))
				return TRUE
			stop_pulling()
		return FALSE
	var/chance = npc_grab_chance
	if(!get_active_held_item() && !get_inactive_held_item())
		chance += 10
	if(victim.stamina >= victim.max_stamina * 0.8 || victim.IsOffBalanced())
		chance += 15
	return prob(chance) && npc_try_make_grab(victim)

/mob/living/carbon/human/proc/npc_try_kick(mob/living/opponent)
	if(!ishuman(opponent) || loc == opponent.loc || !(mobility_flags & MOBILITY_STAND) || IsKnockdown() || !get_step(opponent, get_dir(src, opponent)))
		return FALSE
	if(!(INTENT_KICK in possible_mmb_intents) || !can_kick(opponent, FALSE) || stamina >= max_stamina || check_leg_grabbed(1) || check_leg_grabbed(2))
		return FALSE
	zone_selected = BODY_ZONE_CHEST
	var/datum/intent/kick/kick = new(src)
	used_intent = kick
	try_kick(opponent, kick)
	used_intent = a_intent
	qdel(kick)
	return TRUE // Even a defended kick spent the action.

/// A rejected special must leave both the ordinary attack and previous stance available.
/mob/living/carbon/human/proc/npc_try_rmb_attack(intent_type, mob/living/victim)
	if(!(intent_type in possible_rmb_intents) || !cmode || next_move > world.time || incapacitated() || HAS_TRAIT(src, TRAIT_DEADITE))
		return FALSE
	if(!can_perform_combat_action(victim))
		return FALSE
	switch(intent_type)
		if(/datum/rmb_intent/strong)
			if(!npc_can_use_special(victim))
				return FALSE
		if(/datum/rmb_intent/feint)
			if(has_status_effect(/datum/status_effect/debuff/feintcd))
				return FALSE
		if(/datum/rmb_intent/aimed)
			if(!ishuman(victim) || zone_selected == BODY_ZONE_CHEST || has_status_effect(/datum/status_effect/debuff/baitcd))
				return FALSE
	var/datum/rmb_intent/previous_intent = rmb_intent
	swap_rmb_intent(intent_type)
	if(rmb_intent?.type == intent_type)
		if(intent_type == /datum/rmb_intent/riposte)
			if(try_guard())
				return TRUE
		else if(try_special_attack(victim))
			if(intent_type != /datum/rmb_intent/strong)
				return TRUE
			. = TRUE
	// Strong is only needed for deployment. Avoid an ongoing stamina surcharge.
	rmb_intent = previous_intent
	if(hud_used?.rmb_intent)
		hud_used.rmb_intent.update_icon()

/mob/living/carbon/human/proc/npc_try_defense(mob/living/victim)
	var/datum/status_effect/buff/clash/guard = victim.has_status_effect(/datum/status_effect/buff/clash)
	if(guard && world.time >= guard.npc_reaction_time && npc_try_rmb_attack(/datum/rmb_intent/feint, victim))
		return TRUE
	if(victim.stamina >= victim.max_stamina * 0.8 || victim.IsOffBalanced())
		return FALSE
	if(npc_repeated_hit && world.time < npc_hit_until && npc_recent_attacker?.resolve() == victim)
		npc_repeated_hit = FALSE
		if(prob(50) && npc_hit_zone != BODY_ZONE_CHEST && !victim.has_status_effect(/datum/status_effect/debuff/baited))
			var/previous_zone = zone_selected
			zone_selected = npc_hit_zone
			if(npc_try_rmb_attack(/datum/rmb_intent/aimed, victim))
				return TRUE
			zone_selected = previous_zone
	return prob(npc_guard_chance) && npc_try_rmb_attack(/datum/rmb_intent/riposte, victim)

/mob/living/carbon/human/proc/do_best_melee_attack(mob/living/victim)
	var/close = Adjacent(victim)
	if(close && mind?.has_antag_datum(/datum/antagonist/zombie) && do_deadite_attack(victim))
		return TRUE
	var/distance = close ? 1 : 2
	if(close && smart_combatant && npc_try_defense(victim))
		return TRUE
	if(close && !npc_needs_rest() && npc_try_grapple(victim))
		return TRUE

	var/obj/item/weapon = get_active_held_item()
	var/attack_index = npc_counter_intent(active_hand_index, distance, victim)
	if(!weapon?.wielded)
		var/obj/item/other = get_inactive_held_item()
		var/other_index = npc_counter_intent(get_inactive_hand_index(), distance, victim)
		if(other_index && (!attack_index || npc_weapon_score(other) > npc_weapon_score(weapon)) && swap_hand())
			weapon = get_active_held_item()
			attack_index = npc_counter_intent(active_hand_index, distance, victim)
	used_hand = active_hand_index
	if(close && !pulling && (!attack_index || (npc_counter_intent(active_hand_index, 2) && prob(25))) && npc_try_kick(victim))
		return TRUE
	if(!attack_index)
		return FALSE
	if(weapon && !weapon.wielded && weapon.force_wielded > weapon.force && !get_inactive_held_item() && !check_arm_grabbed(get_inactive_hand_index()))
		weapon.attack_self(src)
		if(next_move > world.time || weapon != get_active_held_item())
			return TRUE
		attack_index = npc_counter_intent(active_hand_index, distance, victim)
		if(!attack_index)
			return FALSE
	if(weapon)
		rog_intent_change(attack_index)
		if(special_attacker && !npc_needs_rest() && prob(35) && npc_try_rmb_attack(/datum/rmb_intent/strong, victim))
			return TRUE
	// Body part damage may precede the next health update.
	var/brute_before = victim.getBruteLoss()
	if(weapon)
		npc_last_attack = used_intent.type
		weapon.melee_attack_chain(src, victim)
	else
		npc_unarmed_attack(victim, attack_index)
	if(!QDELETED(victim))
		npc_misses = victim.getBruteLoss() > brute_before ? 0 : npc_misses + 1
	return TRUE

/mob/living/carbon/human/proc/npc_unarmed_attack(mob/living/victim, intent_index)
	rog_intent_change(intent_index)
	var/delay = get_rmb_clickcd(used_intent.clickcd)
	UnarmedAttack(victim, TRUE)
	changeNext_move(delay)
	return TRUE

/mob/living/carbon/human/proc/npc_choose_grab_zone(mob/living/victim)
	// My life for a better way to handle deadite AI.
	var/victim_is_deadite = istype(victim, /mob/living/carbon/human/species/npc/deadite) || victim.mind?.has_antag_datum(/datum/antagonist/zombie)
	// if we're standing, or neither of us are, then we can grab mouth
	var/can_mouthgrab = (mobility_flags & MOBILITY_STAND) || !(victim.mobility_flags & MOBILITY_STAND)
	var/deadite_mouthgrab_chance = clamp(50 + (STAINT - 10)*5, 25, 100) // int of 5 -> 25%, int of 15 -> 75%, int of 20 -> 100%
	if(ishuman(victim) && !victim_is_deadite && !HAS_TRAIT(src, TRAIT_DEADITE))
		var/weapon_hand = npc_weapon_hand(victim)
		if(weapon_hand && (smart_combatant || prob(55)))
			zone_selected = weapon_hand
			return
		if(istype(src, /mob/living/carbon/human/species/orc/npc))
			zone_selected = pick(BODY_ZONE_CHEST, BODY_ZONE_HEAD)
			return
	if(prob(deadite_mouthgrab_chance) && can_mouthgrab && victim_is_deadite && !istype(victim.get_item_by_slot(SLOT_MOUTH), /obj/item/grabbing/bite)) // 60% chance to go for the mouth to stop biting
		zone_selected = BODY_ZONE_PRECISE_MOUTH
	else
		npc_choose_attack_zone(victim)

/mob/living/carbon/human/proc/npc_choose_attack_zone(mob/living/victim)
	if(ishuman(victim) && (mobility_flags & MOBILITY_STAND) && !HAS_TRAIT(src, TRAIT_DEADITE) && (smart_combatant || npc_misses >= 2))
		if(npc_misses >= 2 || attack_on_zone == 1 || attack_on_zone > ATTACKS_UNTIL_SWITCHING_UP)
			npc_aim_at_opening(victim)
			attack_on_zone = 1
		attack_on_zone++
		return
	if(attack_on_zone <= ATTACKS_UNTIL_SWITCHING_UP)
		attack_on_zone++
		return
	else
		attack_on_zone = 1
	// My life for a better way to handle deadite AI.
	if(mind?.has_antag_datum(/datum/antagonist/zombie))
		aimheight_change(deadite_get_aimheight(victim))
		return
	if(!(mobility_flags & MOBILITY_STAND))
		aimheight_change(rand(1, 4)) // Go for the knees!
		return
	if(HAS_TRAIT(victim, TRAIT_BLOODLOSS_IMMUNE)) // Go for the head!
		aimheight_change(rand(12, 19))
		return
	aimheight_change(pick(rand(5, 8), rand(9, 11), rand(12, 19))) // Arms, chest, head. Equal chance for each.

// attack using a held weapon otherwise bite the enemy, then if we are angry there is a chance we might calm down a little
/mob/living/carbon/human/proc/monkey_attack(mob/living/L)
	if(next_move > world.time)
		return FALSE // no time to attack this turn!
	if(has_status_effect(/datum/status_effect/buff/clash))
		return FALSE //We're clashing right now! Don't fuck us up! Also give the player a chance to respond with a feint.

	if(!can_perform_combat_action(L) || !(mobility_flags & MOBILITY_USE) || !npc_in_reach(L))
		return FALSE
	npc_choose_attack_zone(L)
	NPC_THINK("Aiming for \the [zone_selected]!")
	return do_best_melee_attack(L)

// get angry at a mob
/mob/living/carbon/human/proc/retaliate(mob/living/L)
	// A killing blow can finish attackby after death has already cleared the chase.
	if(stat == DEAD)
		return
	if(!wander)
		wander = TRUE
	if(!isliving(L) || QDELETED(L) || L == src)
		return
	if(mode != NPC_AI_OFF)
		if(L.alpha == 0 && L.rogue_sneaking)
			// we just got hit by something hidden so try and find them
			if (prob(5))
				visible_message(span_notice("[src] begins searching around frantically..."))
			var/extra_chance = (health <= maxHealth * 0.5) ? 30 : 0 // if we're below half health, we're way more alert
			if (!npc_detect_sneak(L, extra_chance))
				return
		if(!npc_can_see(L))
			return
		var/mob/living/carbon/human/species/skeleton/npc/summoned/minion = src
		if(istype(minion) && minion.command_mode == "attack" && minion.command_target != L)
			return
		if(mode == NPC_AI_HUNT && target != L && npc_can_see(target) && should_target(target) && npc_threat(target) > npc_threat(L) + 4)
			return
		if(target != L)
			npc_misses = 0
			npc_last_attack = null
			attack_on_zone = 1
		npc_last_seen = L.loc
		npc_search_until = 0
		NPC_THINK("Hunting [L]!")
		mode = NPC_AI_HUNT
		// Interrupt ongoing actions on-hit, except for standing up or resisting.
		if(!resisting && (mobility_flags & MOBILITY_STAND))
			doing = FALSE
		last_aggro_loss = null
		face_atom(L)
		if(!target)
			emote("aggro")
		target = L
		if(pathfinding_target != target)
			clear_path() // Cancel pathfinding so that we can pursue our new enemy.
		if(faction_check_mob(L)) // only remember allies that attacked us, anyone outside our faction is already a target
			add_enemy(L)


/mob/living/carbon/human/attackby(obj/item/W, mob/user, params)
	. = ..()
	if((W.force) && (!target) && (W.damtype != STAMINA) )
		retaliate(user)

/mob/living/carbon/human/proc/npc_taunt_target()
	var/list/possible_taunts = list("laugh" = null)
	if(!restrained() && get_num_arms() != 0)
		possible_taunts["point"] = "\the [target]"
	var/the_emote = pick(possible_taunts)
	emote(the_emote, message = possible_taunts[the_emote])

/mob/living/proc/npc_detect_sneak(mob/living/target, extra_prob = 0)
	if (target.alpha > 0 || !target.rogue_sneaking)
		return TRUE
	var/probby = 4 * STAPER //this is 10 by default - npcs get an easier time to detect to slightly thwart cheese
	probby += extra_prob
	var/sneak_bonus = 0
	if(target.mind)
		if (world.time < target.mob_timers[MT_INVISIBILITY])
			// we're invisible as per the spell effect, so use the highest of our arcane magic (or holy) skill instead of our sneaking
			sneak_bonus = (max(target.get_skill_level(/datum/skill/magic/arcane), target.get_skill_level(/datum/skill/magic/holy)) * 10)
			probby -= 20 // also just a fat lump of extra difficulty for the npc since spells are hard, you know?
		else
			sneak_bonus = (target.get_skill_level(/datum/skill/misc/sneaking) * 5)
		probby -= sneak_bonus
	if(!target.check_armor_skill())
		probby += 85 //armor is loud as fuck
		if (sneak_bonus)
			probby += sneak_bonus // you don't get sneak bonus in heavy armor at all, on top of that
	if (target.badluck(5))
		probby += (10 - target.STALUC) * 5 // drop 5% chance for every bit of fortune we're missing
	if (target.goodluck(5))
		probby -= (10 - target.STALUC) * 5 // make it 5% harder for every bit of fortune over 10 that we do have

	if (prob(probby))
		// whoops it saw us
		target.mob_timers[MT_FOUNDSNEAK] = world.time
		to_chat(target, span_danger("[src] sees me! I'm found!"))
		target.update_sneak_invis(TRUE)
		return TRUE
	else
		return FALSE

/mob/living/carbon/human/proc/on_client_enter(datum/source, atom/target)
	SIGNAL_HANDLER
	if(mode == NPC_AI_OFF)
		return

	if(mode == NPC_AI_SLEEP)
		mode = NPC_AI_IDLE
		handle_ai()

/mob/living/carbon/human/proc/on_client_exit(datum/source, datum/exited)
	SIGNAL_HANDLER
	if(mode == NPC_AI_OFF)
		return

	consider_wakeup()

/mob/living/carbon/human/proc/set_new_cells()
	if(QDELETED(src) || !our_cells) // Movement can occur during initialization or deletion.
		return
	var/turf/our_turf = get_turf(src)
	if(isnull(our_turf))
		return

	var/list/cell_collections = our_cells?.recalculate_cells(our_turf)

	for(var/datum/old_grid as anything in cell_collections[2])
		UnregisterSignal(old_grid, list(SPATIAL_GRID_CELL_ENTERED(SPATIAL_GRID_CONTENTS_TYPE_CLIENTS), SPATIAL_GRID_CELL_EXITED(SPATIAL_GRID_CONTENTS_TYPE_CLIENTS)))

	for(var/datum/spatial_grid_cell/new_grid as anything in cell_collections[1])
		RegisterSignal(new_grid, SPATIAL_GRID_CELL_ENTERED(SPATIAL_GRID_CONTENTS_TYPE_CLIENTS), PROC_REF(on_client_enter))
		RegisterSignal(new_grid, SPATIAL_GRID_CELL_EXITED(SPATIAL_GRID_CONTENTS_TYPE_CLIENTS), PROC_REF(on_client_exit))
	consider_wakeup()

/mob/living/carbon/human/proc/update_grid()
	SIGNAL_HANDLER
	set_new_cells()

/mob/living/carbon/human/proc/consider_wakeup()
	if(mode == NPC_AI_OFF)
		return FALSE
	if(client || !our_cells)
		return TRUE

	for(var/datum/spatial_grid_cell/grid as anything in our_cells.member_cells)
		if(length(grid.client_contents))
			if(mode == NPC_AI_SLEEP)
				mode = NPC_AI_IDLE
				handle_ai()
			return TRUE

	// Waking starts a fresh search. Do not retain the previous quarry while AI is stopped.
	if(target || pathfinding_target)
		end_npc_pursuit()
	mode = NPC_AI_SLEEP
	walk_to(src, 0)
	STOP_PROCESSING(SShumannpc, src)
	return FALSE

/mob/living/carbon/human/Moved()
	. = ..()
	if(mode != NPC_AI_OFF)
		update_grid()
