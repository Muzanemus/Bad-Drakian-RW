/datum/species/floran/myconid/on_species_gain(mob/living/carbon/C, datum/species/old_species, datum/preferences/pref_load)
	. = ..()
	C.set_blood_volume(BLOOD_VOLUME_NORMAL)
	C.clear_blood_loss_effects()
	if(ishuman(C))
		var/mob/living/carbon/human/H = C
		if(covers_crown(H.wear_neck))
			H.dropItemToGround(H.wear_neck, TRUE)
	if(ishuman(C) && !(locate(/datum/action/innate/myconid_telepathy) in C.actions))
		var/datum/action/innate/myconid_telepathy/telepathy = new
		telepathy.Grant(C)

/datum/species/floran/myconid/on_species_loss(mob/living/carbon/human/C, datum/species/new_species, pref_load)
	for(var/datum/action/innate/myconid_telepathy/telepathy in C.actions)
		qdel(telepathy)
	if(!istype(new_species, /datum/species/floran/myconid))
		C.remove_status_effect(/datum/status_effect/debuff/myconid_regrow)
	return ..()

// Adjustable coifs can close again when equipped, even if currently lowered.
/datum/species/floran/myconid/proc/covers_crown(obj/item/gear)
	return gear && ((initial(gear.body_parts_covered) | gear.body_parts_covered) & (HEAD|HAIR))

/datum/species/floran/myconid/can_equip(obj/item/I, slot, disable_warning, mob/living/carbon/human/H, bypass_equip_delay_self = FALSE, datum/callback/extra_checks)
	if(slot == SLOT_NECK && covers_crown(I))
		if(!disable_warning)
			to_chat(H, span_warning("My crown won't fit under [I]."))
		return FALSE
	return ..()

// Keep the cap in the species armour slot. The hair customizer draws the visible cap.
/obj/item/clothing/head/roguetown/helmet/leather/advanced/mycohelm
	name = "myconid crown"
	desc = "A thick cap of fungal flesh. Meditation lets it knit itself back together."
	icon_state = null
	item_state = null
	slot_flags = NONE
	flags_inv = NONE
	salvage_result = null

/obj/item/clothing/head/roguetown/helmet/leather/advanced/mycohelm/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_NODROP, INNATE_TRAIT)

/obj/item/clothing/head/roguetown/helmet/leather/advanced/mycohelm/obj_destruction(damage_flag)
	// A ruined cap stays attached and unprotective until meditation.
	if(!obj_broken)
		obj_break(damage_flag)

/obj/item/clothing/head/roguetown/helmet/leather/advanced/mycohelm/proc/mend_cap(mob/living/carbon/human/H)
	if(H.skin_armor != src || (!obj_broken && obj_integrity >= max_integrity && body_parts_covered_dynamic == body_parts_covered))
		return
	if(obj_broken)
		obj_fix(H)
	else
		obj_integrity = max_integrity
	repair_coverage()
	to_chat(H, span_notice("My cap knits itself whole again."))

/mob/living/carbon/human/proc/effective_head_coverage(obj/item/clothing/garment, coverage)
	if(garment == skin_armor && garment.obj_broken && ismyconid(src))
		return NONE
	if(garment != skin_armor && ismyconid(src) && ((coverage | initial(garment.body_parts_covered)) & (HEAD|HAIR)))
		return coverage & ~(HEAD|HAIR|EARS|NOSE)
	return coverage

/datum/status_effect/debuff/myconid_regrow
	id = "myconid_regrow"
	alert_type = /atom/movable/screen/alert/status_effect/debuff/myconid_regrow
	effectedstats = list(STATKEY_CON = -2, STATKEY_WIL = -2)
	duration = 15 MINUTES
	examine_text = "<font color='#9b6dc6'>SUBJECTPRONOUN's newly regrown limbs still draw heavily on the rest of their body.</font>"

/atom/movable/screen/alert/status_effect/debuff/myconid_regrow
	name = "Regrowth"
	desc = "Flesh drawn forth anew so recently still claims its due - my body works slowly until it settles."
	icon_state = "debuff"

// Speech is innate. It should work even when the character has no spellcasting skill.
/datum/action/innate/myconid_telepathy
	name = "Telepathy"
	desc = "Send a thought to one mind or all visible minds within seven tiles."
	icon_icon = 'icons/mob/actions/actions_spells.dmi'
	button_icon_state = "telepathy"
	check_flags = AB_CHECK_CONSCIOUS
	var/composing = FALSE

/datum/action/innate/myconid_telepathy/proc/visible_minds(mob/living/carbon/human/speaker)
	. = list()
	if(is_blind(speaker))
		return
	for(var/mob/living/carbon/target in view(7, speaker))
		if(target == speaker || target.stat == DEAD || !target.alpha || target.invisibility > speaker.see_invisible)
			continue
		if(speaker.can_see_cone(target))
			. += target

/datum/action/innate/myconid_telepathy/Activate()
	var/mob/living/carbon/human/speaker = owner
	if(composing || !ismyconid(speaker) || speaker.stat != CONSCIOUS)
		return
	var/client/chooser = speaker.client
	if(!chooser)
		return
	var/list/minds = visible_minds(speaker)
	if(!length(minds))
		to_chat(speaker, span_warning("I sense no other minds nearby."))
		return
	composing = TRUE
	var/choice = tgui_input_list(speaker, "Whose mind should I reach?", name, list("All") + sortNames(minds))
	if(!choice || QDELETED(src) || QDELETED(speaker) || owner != speaker || !chooser || speaker.client != chooser || speaker.stat != CONSCIOUS)
		composing = FALSE
		return
	var/broadcast = (choice == "All")
	if(!broadcast && !(choice in minds))
		composing = FALSE
		return
	speaker.display_typing_indicator()
	var/message = stripped_input(speaker, broadcast ? "What should I broadcast?" : "What should I tell [choice]?", name)
	if(QDELETED(speaker))
		composing = FALSE
		return
	speaker.clear_typing_indicator()
	composing = FALSE
	if(!message || QDELETED(src) || owner != speaker || !chooser || speaker.client != chooser || !ismyconid(speaker) || speaker.stat != CONSCIOUS || !speaker.can_speak_basic(message))
		return
	if(!speaker.passes_ic_speech_filter(html_decode(message), message))
		return
	var/mob/living/carbon/private_target = broadcast ? null : choice
	if(!broadcast && QDELETED(private_target))
		return
	send_thought(speaker, minds, private_target, message)

/datum/action/innate/myconid_telepathy/proc/send_thought(mob/living/carbon/human/speaker, list/minds, mob/living/carbon/private_target, message)
	// Never add recipients who arrived during the prompts.
	if(private_target)
		minds &= list(private_target)
	minds &= visible_minds(speaker)
	var/delivered = FALSE
	for(var/mob/living/carbon/recipient in minds)
		if(QDELETED(recipient) || recipient.stat == DEAD || recipient.anti_magic_check(FALSE, FALSE, TRUE, 0))
			continue
		delivered = TRUE
		log_directed_talk(speaker, recipient, message, LOG_SAY, name)
		to_chat(recipient, span_boldnotice("[speaker]'s thoughts echo in my mind. ") + span_notice(message))
	if(!delivered)
		to_chat(speaker, span_warning("My thought finds no answer."))
		return FALSE
	var/audience = private_target ? "[private_target]" : "nearby minds"
	to_chat(speaker, span_boldnotice("I reach out to [audience]. ") + span_notice(message))
	for(var/mob/dead/observer/ghost in GLOB.player_list)
		if(ghost_can_hear(speaker, ghost, private_target))
			to_chat(ghost, "[FOLLOW_LINK(ghost, speaker)] [speaker] to [audience] (Telepathy): [message]")
	return TRUE

/datum/action/innate/myconid_telepathy/proc/ghost_can_hear(mob/living/carbon/human/speaker, mob/dead/observer/ghost, mob/living/carbon/private_target)
	if(isscryingeye(ghost) || !ghost.client?.prefs || !is_in_zweb(speaker.get_chat_z(), ghost.get_chat_z()))
		return FALSE
	if(is_hidden_from_ghosts(speaker, ghost) || (private_target && is_hidden_from_ghosts(private_target, ghost)))
		return FALSE
	if(ghost.z == speaker.z && get_dist(ghost, speaker) <= 7)
		return TRUE
	var/toggles = ghost.client.prefs.chat_toggles
	return (ghost.client in GLOB.admins) && (toggles & CHAT_GHOSTEARS) && (!private_target || (toggles & CHAT_GHOSTWHISPER))
