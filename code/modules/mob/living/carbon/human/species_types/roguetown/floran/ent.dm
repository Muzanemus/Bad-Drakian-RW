/datum/species/floran/ent/on_species_gain(mob/living/carbon/C, datum/species/old_species, datum/preferences/pref_load)
	. = ..()
	if(!inroot)
		inroot = new
	inroot.Grant(C)
	var/obj/item/bodypart/head/ent_head = C.get_bodypart(BODY_ZONE_HEAD)
	if(ent_head)
		ent_head.dismemberable = FALSE

/datum/species/floran/ent/on_species_loss(mob/living/carbon/human/C, datum/species/new_species, pref_load)
	C.remove_status_effect(/datum/status_effect/buff/inrooting)
	C.remove_status_effect(/datum/status_effect/buff/ent_burial_regen)
	QDEL_NULL(inroot)
	var/obj/item/bodypart/head/old_head = C.get_bodypart(BODY_ZONE_HEAD)
	if(old_head)
		old_head.dismemberable = initial(old_head.dismemberable)
	return ..()

/datum/species/floran/ent/handle_digestion(mob/living/carbon/human/H)
	if(H.stat == DEAD)
		return
	var/turf/ground = H.loc
	var/light_amount = isturf(ground) ? ground.get_lumcount() : 0
	H.adjust_nutrition(CLAMP((light_amount - photosyn_threshold) * dark_starve_rate / photosyn_threshold, -dark_starve_rate, photosyn_feed_rate))
	H.hydration = HYDRATION_LEVEL_HYDRATED
	update_needs(H)

// Blood loss cannot kill an Ent. Fully destroyed vitals must still be
// lethal at low CON where limb damage caps can fall below the total thresholds.
/datum/species/floran/ent/spec_updatehealth(mob/living/carbon/human/H)
	. = ..()
	if(H.stat == DEAD || (H.status_flags & GODMODE))
		return
	var/obj/item/bodypart/head = H.get_bodypart(BODY_ZONE_HEAD)
	var/obj/item/bodypart/trunk = H.get_bodypart(BODY_ZONE_CHEST)
	if(!head || !trunk || !head.max_damage || !trunk.max_damage)
		return
	var/crushed = head.brute_dam >= head.max_damage && trunk.brute_dam >= trunk.max_damage
	var/charred = head.burn_dam >= head.max_damage && trunk.burn_dam >= trunk.max_damage
	if(crushed || charred || H.getBruteLoss() > 400 || H.getFireLoss() > 450)
		H.death()

/datum/emote/living/carbon/human/veil
	key = "veil"
	key_third_person = "veils"
	message = "draws their veil over their face."
	use_params_for_runechat = TRUE

/datum/emote/living/carbon/human/veil/can_run_emote(mob/user, status_check = TRUE, intentional = FALSE)
	if(!..() || !is_species(user, /datum/species/floran/ent))
		return FALSE
	var/mob/living/carbon/human/H = user
	var/obj/item/organ/snout/ent/veil = H.getorganslot(ORGAN_SLOT_SNOUT)
	return istype(veil) && veil.accessory_type

/datum/emote/living/carbon/human/veil/select_message_type(mob/user, intentional)
	var/mob/living/carbon/human/H = user
	var/obj/item/organ/snout/ent/veil = H.getorganslot(ORGAN_SLOT_SNOUT)
	if(istype(veil) && veil.veil_worn)
		return "draws their veil aside."
	return ..()

/datum/emote/living/carbon/human/veil/run_emote(mob/user, params, type_override, intentional)
	. = ..()
	if(!.)
		return
	var/mob/living/carbon/human/H = user
	var/obj/item/organ/snout/ent/veil = H.getorganslot(ORGAN_SLOT_SNOUT)
	if(istype(veil))
		veil.veil_worn = !veil.veil_worn
		H.update_body_parts(TRUE)

/datum/action/innate/inroot
	name = "Inroot"
	desc = "Take root in soil, grass or open water. Hold still to heal. In water, lost limbs return after a minute."
	check_flags = AB_CHECK_CONSCIOUS
	icon_icon = 'icons/mob/actions/roguespells.dmi'
	button_icon_state = "heal"
	var/channeling = FALSE

/proc/ent_rootable_turf(turf/ground)
	var/static/list/rootable_types = list(
		/turf/open/floor/rogue/dirt,
		/turf/open/floor/rogue/grass,
		/turf/open/floor/rogue/grasscold,
		/turf/open/floor/rogue/grassgrey,
		/turf/open/floor/rogue/grasspurple,
		/turf/open/floor/rogue/grassred,
		/turf/open/floor/rogue/grassyel,
		/turf/open/water,
	)
	return isturf(ground) && is_type_in_list(ground, rootable_types)

/datum/action/innate/inroot/Activate()
	var/mob/living/carbon/human/H = owner
	if(channeling || !is_species(H, /datum/species/floran/ent))
		return
	var/turf/ground = H.loc
	if(!ent_rootable_turf(ground))
		to_chat(H, span_warning("Only earth, grass or open water can hold my roots."))
		return
	if(H.cmode || length(H.grabbedby) || H.buckled)
		to_chat(H, span_warning("I must be free and out of combat to take root."))
		return
	channeling = TRUE
	H.visible_message(span_notice("[H] reaches down with slender roots."), span_notice("I reach down into the earth."))
	var/completed = do_after(H, 3 SECONDS, FALSE, H)
	if(QDELETED(src) || QDELETED(H) || owner != H)
		return
	channeling = FALSE
	if(!completed || H.loc != ground || !ent_rootable_turf(ground) || H.stat != CONSCIOUS || H.cmode || length(H.grabbedby) || H.buckled || !is_species(H, /datum/species/floran/ent))
		to_chat(H, span_warning("My roots fail to take hold."))
		return
	if(H.apply_status_effect(/datum/status_effect/buff/inrooting))
		active = TRUE

/datum/action/innate/inroot/Deactivate()
	var/mob/living/H = owner
	H.remove_status_effect(/datum/status_effect/buff/inrooting)
	active = FALSE

/datum/status_effect/buff/inrooting
	id = "inrooting"
	alert_type = /atom/movable/screen/alert/status_effect/buff/inrooting
	examine_text = "SUBJECTPRONOUN is rooted deep in the earth."
	duration = -1
	tick_interval = 1 SECONDS
	var/turf/ground
	var/regrow_start
	var/datum/progressbar/regrow_bar

/atom/movable/screen/alert/status_effect/buff/inrooting
	name = "Inrooted"
	desc = "My roots are mending me. Use Inroot again to draw them back."
	icon_state = "lesser_heal"

/datum/status_effect/buff/inrooting/on_apply()
	if(!..() || !ent_rootable_turf(owner.loc))
		return FALSE
	ground = owner.loc
	ADD_TRAIT(owner, TRAIT_MOVEMENT_BLOCKED, REF(src))
	RegisterSignal(owner, list(COMSIG_MOVABLE_MOVED, COMSIG_MOB_COMBAT_MODE_ENABLED), PROC_REF(uproot))
	owner.add_filter("inroot_aura", 2, list("type" = "outline", "color" = "#6bff6b", "alpha" = 60, "size" = 1))
	owner.visible_message(span_notice("[owner]'s roots sink into the ground!"), span_notice("I take root."))
	return TRUE

/datum/status_effect/buff/inrooting/proc/uproot()
	SIGNAL_HANDLER
	qdel(src)

/datum/status_effect/buff/inrooting/on_remove()
	QDEL_NULL(regrow_bar)
	UnregisterSignal(owner, list(COMSIG_MOVABLE_MOVED, COMSIG_MOB_COMBAT_MODE_ENABLED))
	REMOVE_TRAIT(owner, TRAIT_MOVEMENT_BLOCKED, REF(src))
	owner.remove_filter("inroot_aura")
	var/mob/living/carbon/human/H = owner
	var/datum/species/floran/ent/tree = H.dna?.species
	if(istype(tree) && tree.inroot)
		tree.inroot.active = FALSE
	to_chat(owner, span_notice("My roots come free."))
	return ..()

/datum/status_effect/buff/inrooting/tick()
	var/mob/living/carbon/human/H = owner
	if(H.stat == DEAD || H.cmode || length(H.grabbedby) || H.buckled || H.loc != ground || !ent_rootable_turf(ground) || !HAS_TRAIT(H, TRAIT_ENTCORE))
		qdel(src)
		return
	H.mend_heartwood(6, 0.5)
	if(!istype(ground, /turf/open/water))
		QDEL_NULL(regrow_bar)
		return
	var/list/missing = H.get_missing_limbs() & H.limb_regrowth_zones()
	if(!length(missing))
		QDEL_NULL(regrow_bar)
		return
	if(!regrow_bar)
		regrow_start = world.time
		regrow_bar = new(H, 1 MINUTES, H)
	regrow_bar.update(min(world.time - regrow_start, 1 MINUTES))
	if(world.time < regrow_start + 1 MINUTES)
		return
	QDEL_NULL(regrow_bar)
	for(var/zone in missing)
		H.regrow_missing_limb(zone)
	H.visible_message(span_notice("Fresh growth unfurls into new limbs on [H]."), span_green("My limbs grow anew."))

/mob/living/carbon/human/proc/mend_heartwood(amount, sap)
	heal_wounds(amount)
	heal_overall_damage(amount, amount, 0, BODYPART_ORGANIC, FALSE)
	adjustOxyLoss(-amount, FALSE)
	adjustToxLoss(-amount, FALSE)
	adjustCloneLoss(-amount, FALSE)
	adjustOrganLoss(ORGAN_SLOT_BRAIN, -amount)
	if(blood_volume < BLOOD_VOLUME_NORMAL)
		set_blood_volume(min(BLOOD_VOLUME_NORMAL, blood_volume + sap))
	updatehealth()
	update_damage_overlays()

// Only process a buried Ent. Digging the grave up cancels the effect, even for
// someone who remains inside a coffin or whose funeral flag persists.
/datum/status_effect/buff/ent_burial_regen
	id = "ent_burial_regen"
	duration = -1
	tick_interval = 2 SECONDS
	alert_type = /atom/movable/screen/alert/status_effect/buff/ent_burial_regen
	var/obj/structure/closet/dirthole/grave
	var/revive_after

/atom/movable/screen/alert/status_effect/buff/ent_burial_regen
	name = "Grave Regrowth"
	desc = "The earth cradles my roots while my trunk knits itself whole."
	icon_state = "lesser_heal"

/datum/status_effect/buff/ent_burial_regen/on_creation(mob/living/new_owner, obj/structure/closet/dirthole/hole)
	grave = hole
	// Allow time for hand rites (5s) or a marker (10s) after closing the grave.
	revive_after = world.time + 20 SECONDS
	return ..()

/datum/status_effect/buff/ent_burial_regen/tick()
	var/mob/living/carbon/human/H = owner
	if(QDELETED(grave) || grave.opened || grave.stage != 4 || !HAS_TRAIT(H, TRAIT_ENTCORE) || !(H in grave.get_interred_mobs()) || H.burialrited || H.funeral || (locate(/obj/structure/gravemarker) in grave.loc))
		qdel(src)
		return
	H.mend_heartwood(4, 20)
	if(H.getOxyLoss() || H.getToxLoss() || H.getCloneLoss())
		return
	for(var/obj/item/bodypart/part as anything in H.bodyparts)
		if(part.is_organic_limb() && (part.brute_dam || part.burn_dam))
			return
	if(H.stat == DEAD)
		if(world.time < revive_after)
			return
		var/mob/living/carbon/spirit/spirit = H.get_spirit()
		var/returning_soul = spirit?.client || H.get_ghost(ghosts_with_clients = TRUE)
		if(!H.check_revive(null, allow_inactive_mind = !!returning_soul) || !H.revive(full_heal = FALSE))
			qdel(src)
			return
		if(spirit?.client)
			var/mob/dead/observer/ghost = spirit.ghostize()
			if(ghost?.mind)
				qdel(spirit)
				ghost.mind.transfer_to(H, TRUE)
		H.grab_ghost(force = FALSE)
	H.set_blood_volume(max(H.get_blood_volume(), BLOOD_VOLUME_NORMAL))
	for(var/datum/wound/wound as anything in H.get_wounds())
		if(wound.whp > 0)
			wound.heal_wound(wound.whp)
	for(var/obj/item/bodypart/part as anything in H.bodyparts)
		part.remove_crit_paralysis()
	H.remove_CC()
	grave.visible_message(span_warning("The earth atop [grave] stirs and cracks."))
	to_chat(H, span_green("Sap flows through my trunk once more. The earth stirs around me."))
	qdel(src)
