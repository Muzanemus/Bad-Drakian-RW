//AKA cryosleep.

/obj/structure/far_travel //Shamelessly jury-rigged from the way Fallout13 handles this.
	name = "far travel"
	desc = "Anywhere is better than here.\n(Drag your sprite onto this to exit the round!)"
	icon = 'icons/turf/roguefloor.dmi'
	icon_state = "fartravel"
	layer = BELOW_OBJ_LAYER
	density = FALSE
	anchored = TRUE
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF
	var/in_use = FALSE

/// A projection keeps the player's original mind on a separate body.
/mob/living/proc/get_far_travel_character()
	return src

/mob/living/simple_animal/undine/get_far_travel_character()
	if(QDELETED(original_body))
		return src
	if(original_body.incapacitated())
		to_chat(src, span_warning("I cannot depart while my body is incapacitated."))
		return null
	if(original_body.client || !original_body.mind || ckey(original_body.mind.key) != ckey)
		return null
	return original_body

/obj/structure/far_travel/proc/can_finish_departure(mob/living/departing_mob, mob/living/user, client/initiator, mob/living/character, datum/mind/departing_mind)
	if(QDELETED(src) || QDELETED(user) || QDELETED(departing_mob) || QDELETED(character))
		return FALSE
	if(!initiator || user.client != initiator || user.incapacitated())
		return FALSE
	if(departing_mob != user && (departing_mob.client || departing_mob.stat == DEAD))
		return FALSE
	if(departing_mob.get_far_travel_character() != character || character.mind != departing_mind)
		return FALSE
	return user.z == z && departing_mob.z == z && get_dist(src, user) <= 2 && get_dist(src, departing_mob) <= 2

/obj/structure/far_travel/MouseDrop_T(atom/dropping, mob/user)
	. = ..()
	if(!isliving(user) || user.incapacitated())
		return //No ghosts or incapacitated folk allowed to do this.
	// Only extend voluntary departure. Other players can still send away disconnected humans.
	if(!isliving(dropping) || !user.client || (dropping != user && !ishuman(dropping)))
		return
	if(in_use) // Someone's already going in.
		return
	var/mob/living/departing_mob = dropping
	var/client/initiator = user.client
	if(departing_mob != user && departing_mob.client)
		to_chat(user, "<span class='warning'>This one retains their free will. It's their choice if they want to leave the round or not.</span>")
		return
	if(departing_mob.stat == DEAD && !departing_mob.client) //died and respawned or disconnected, no free slots for far-traveling someone that already opened a slot
		to_chat(user, "<span class='warning'>This one is long dead and has passed unto another place. They have already left.</span>")
		return
	var/mob/living/character = departing_mob.get_far_travel_character()
	if(!character)
		return
	var/datum/mind/departing_mind = character.mind
	var/refund_notice = ""
	if(departing_mob == user)
		var/refund = departing_mind?.get_spawn_triumph_refund(character, departing_mob)
		if(refund)
			refund_notice = "\nIf you finish departing before your five-minute window expires, [refund] character-creation triumphs will be refunded, provided you do not retrieve any stash items or use a Nervelock."
	if(alert("Are you sure you want to [departing_mob == user ? "depart the round for good (you" : "send this person away (they"] will be removed from the current round, the job slot freed)?[refund_notice]", "Departing", "Confirm", "Cancel") != "Confirm")
		return
	if(in_use || !can_finish_departure(departing_mob, user, initiator, character, departing_mind))
		return //Things have changed since the alert happened.
	user.visible_message("<span class='warning'>[user] [departing_mob == user ? "is trying to depart from [SSticker.realm_name]!" : "is trying to send [departing_mob] away!"]</span>", "<span class='notice'>You [departing_mob == user ? "are trying to depart from [SSticker.realm_name]." : "are trying to send [departing_mob] away."]</span>")
	in_use = TRUE
	if(!do_after(user, 50, target = src))
		in_use = FALSE
		return
	in_use = FALSE
	update_icon()
	if(!can_finish_departure(departing_mob, user, initiator, character, departing_mind))
		return
	if(character != departing_mob)
		var/mob/living/simple_animal/undine/projection = departing_mob
		projection.come_back()
		if(QDELETED(character) || character.client != initiator || character.mind != departing_mind)
			return
		departing_mob = character
		user = character

	// Spell forms carry their caster inside a holder. Wildshapes can themselves be stored casters.
	var/obj/shapeshift_holder/holder = locate() in departing_mob
	var/mob/living/body = departing_mob
	if(holder)
		if(holder.restoring || holder.shape != departing_mob || QDELETED(holder.stored) || holder.stored.loc != holder || holder.stored.client)
			return
		body = holder.stored
	if(ishuman(body))
		var/mob/living/carbon/human/human_body = body
		body = human_body.get_shapeshift_owner() || human_body
	if(body != departing_mob && body.client)
		return
	var/datum/job/mob_job
	var/dat = "[ADMIN_LOOKUPFLW(user)] has despawned [departing_mob == user ? "themselves" : departing_mob], job [departing_mob.get_admin_job_name()], at [AREACOORD(src)]. Contents despawned along:"
	if(departing_mind)
		mob_job = SSjob.GetJob(departing_mind.assigned_role)
		if(mob_job)
			mob_job.current_positions = max(0, mob_job.current_positions - 1)
			var/target_job = SSrole_class_handler.get_advclass_by_name(body.advjob)
			if(target_job)
				SSrole_class_handler.adjust_class_amount(target_job, -1)
	if(!length(departing_mob.contents))
		dat += " none."
	else
		var/atom/movable/content = departing_mob.contents[1]
		dat += " [content.name]"
		for(var/content_index in 2 to length(departing_mob.contents))
			content = departing_mob.contents[content_index]
			dat += ", [content.name]"
		dat += "."
	if(departing_mind)
		departing_mind.unknow_all_people()
		if(ishuman(body))
			// Named forms such as werewolves can have their own records. Generic animal names aren't identities.
			var/list/character_names = list(body.real_name)
			if(ishuman(departing_mob))
				character_names |= departing_mob.real_name
			for(var/datum/mind/other_mind in get_minds())
				if(other_mind.known_people)
					other_mind.known_people -= character_names
			for(var/datum/bounty/removing_bounty in GLOB.head_bounties)
				for(var/subject_name in character_names)
					if(removing_bounty.matches_subject(subject_name))
						GLOB.head_bounties -= removing_bounty
						break
	if(SSticker.rulermob == body || SSticker.rulermob == departing_mob)
		SSticker.rulermob = null
	if(SSticker.regentmob == body || SSticker.regentmob == departing_mob)
		SSticker.regentmob = null
	if(ishuman(body))
		var/mob/living/carbon/human/original_body = body
		original_body.set_spawn_name_reservation(null)
	if(!mob_job)
		LAZYREMOVE(GLOB.actors_list[SSjob.bitflag_to_department(WANDERERS, FALSE)], body.mobid)
	else
		LAZYREMOVE(GLOB.actors_list[SSjob.bitflag_to_department(mob_job.department_flag, mob_job.obsfuscated_job)], body.mobid)
	LAZYREMOVE(GLOB.roleplay_ads, body.mobid)
	message_admins(dat)
	log_admin(dat)
	if(departing_mob.stat == DEAD)
		departing_mob.visible_message("<span class='notice'>[user] sends the body of [departing_mob] away. They're someone else's problem now.</span>")
	else
		departing_mob.visible_message("<span class='notice'>[departing_mob == user ? "Out of their own volition, " : "Ushered by [user], "][departing_mob] leaves [SSmapping.map_adjustment.realm_name].</span>")
	if(departing_mob == user && departing_mob.client)
		departing_mob.mind?.refund_spawn_triumphs(departing_mob)
	body.far_travel_cleanup(departing_mind, departing_mob.ckey)
	if(body != departing_mob)
		departing_mob.far_travel_cleanup()
	if(departing_mind)
		SEND_SIGNAL(departing_mind, COMSIG_MIND_PERMANENT_DEPARTURE)
	if(departing_mob.client)
		// Move players to lobby/new_player so they can choose if they want to spectate. For potential latency reduction
		departing_mob.returntolobby()
	if(holder)
		holder.discard_for_far_travel()
	qdel(departing_mob)

