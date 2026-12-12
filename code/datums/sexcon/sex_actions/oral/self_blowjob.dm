/datum/sex_action/self_blowjob
	name = "Suck my own pintle"
	category = SEX_CATEGORY_HANDS
	user_sex_part = SEX_PART_JAWS | SEX_PART_COCK
	solo = TRUE
	handles_user_climax = TRUE

/datum/sex_action/self_blowjob/shows_on_menu(mob/living/carbon/human/user, mob/living/carbon/human/target)
	return HAS_TRAIT(user, TRAIT_NO_RIBS) && ..()

/datum/sex_action/self_blowjob/can_perform(mob/living/carbon/human/user, mob/living/carbon/human/target)
	// The standard access check skips the groin when there is no pintle.
	return HAS_TRAIT(user, TRAIT_NO_RIBS) && user.getorganslot(ORGAN_SLOT_PENIS) && ..()

/datum/sex_action/self_blowjob/on_start(mob/living/carbon/human/user, mob/living/carbon/human/target)
	user.visible_message(span_warning("[user] bends down to suck [user.p_their()] own pintle..."), vision_distance = (user.sexcon.do_subtle_action ? 1 : DEFAULT_MESSAGE_RANGE))
	user.sexcon.show_progress = FALSE

/datum/sex_action/self_blowjob/on_perform(mob/living/carbon/human/user, mob/living/carbon/human/target)
	var/do_subtle = user.sexcon.do_subtle_action
	user.sexcon.show_progress = !do_subtle
	user.sexcon.suppress_moan = do_subtle

	user.sexcon_action_message(user.sexcon.spanify_force("[user] [user.sexcon.get_generic_force_adjective(is_stealth = do_subtle)] sucks [user.p_their()] own pintle..."), vision_distance = (do_subtle ? 1 : DEFAULT_MESSAGE_RANGE))
	if(!do_subtle)
		user.sexcon.oralcourse_noise(user)

	user.sexcon.perform_sex_action(user, 2, 0, TRUE, apply_sensitivity = FALSE)
	if(user.sexcon.check_active_ejaculation())
		user.sexcon.cum_into(oral = TRUE, splashed_user = user)
	user.sexcon.suppress_moan = FALSE

/datum/sex_action/self_blowjob/on_finish(mob/living/carbon/human/user, mob/living/carbon/human/target)
	user.visible_message(span_warning("[user] stops sucking [user.p_their()] own pintle."), vision_distance = (user.sexcon.do_subtle_action ? 1 : DEFAULT_MESSAGE_RANGE))

/datum/sex_action/self_blowjob/is_finished(mob/living/carbon/human/user, mob/living/carbon/human/target)
	return user.sexcon.finished_check()
