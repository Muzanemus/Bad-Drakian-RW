/datum/unit_test/grovekin/Run()
	var/mob/living/carbon/human/consistent/H = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/list/selectable = get_selectable_species()
	for(var/race in list(RACES_GROVEKIN))
		var/datum/species/S = new race()
		TEST_ASSERT(S.name in selectable, "[S.name] must be selectable at roundstart.")
		TEST_ASSERT_EQUAL(GLOB.species_list[S.name], race, "Loading the saved species name must return [race].")
		for(var/sheet in list(S.limbs_icon_m, S.limbs_icon_f))
			var/list/states = icon_states(sheet)
			for(var/zone in list("head", "chest", "r_arm", "l_arm", "r_hand", "l_hand", "r_leg", "l_leg"))
				TEST_ASSERT(zone in states, "[S.name] is missing [zone] on [sheet].")
		qdel(S)

	var/datum/preferences/prefs = new
	prefs.pref_species = new /datum/species/seelie
	prefs.vice1 = new /datum/charflaw/critweakness
	prefs.vice2 = new /datum/charflaw/badsight
	prefs.fix_duplicate_vices()
	TEST_ASSERT(istype(prefs.vice1, /datum/charflaw/eznoflaw) && prefs.get_quirk_points_earned() == 2, "Seelie must retain the existing Critical Weakness fallback and later vice points.")
	prefs.pref_species = new /datum/species/floran/myconid
	prefs.vice1 = new /datum/charflaw/mute
	prefs.fix_duplicate_vices()
	TEST_ASSERT(istype(prefs.vice1, /datum/charflaw/badsight) && !prefs.vice2 && !prefs.get_quirk_points_earned(), "The next vice should fill a required slot vacated by Mute.")
	prefs.vice1 = new /datum/charflaw/mute
	prefs.fix_duplicate_vices()
	TEST_ASSERT(istype(prefs.vice1, /datum/charflaw/randflaw), "Removing innate Mute must not spend Triumphs.")
	qdel(prefs)

	H.set_species(/datum/species/floran/ent)
	var/obj/item/bodypart/head = H.get_bodypart(BODY_ZONE_HEAD)
	TEST_ASSERT(!head.dismemberable, "An Ent's head must stay attached.")
	TEST_ASSERT(!H.accepts_flesh_healing(), "Healing miracles must not restore Ent heartwood.")
	TEST_ASSERT(!H.construct, "Heartwood must not enable metal repairs.")
	TEST_ASSERT(locate(/datum/action/innate/inroot) in H.actions, "Inroot must be granted.")
	H.set_blood_volume(0)
	H.handle_blood()
	H.updatehealth()
	TEST_ASSERT_EQUAL(H.stat, CONSCIOUS, "Losing sap must not knock an Ent out.")
	TEST_ASSERT_EQUAL(H.getOxyLoss(), 0, "Losing sap must not suffocate an Ent.")
	TEST_ASSERT(H.has_status_effect(/datum/status_effect/debuff/bleedingworst), "An empty trunk must still suffer the blood loss penalty.")
	H.mend_heartwood(6, 0.5)
	TEST_ASSERT_EQUAL(H.get_blood_volume(), 0.5, "Root healing must restore sap even from zero.")

	H.set_species(/datum/species/floran/myconid)
	TEST_ASSERT(!(locate(/datum/action/innate/inroot) in H.actions), "Inroot survived the species change.")
	TEST_ASSERT(!HAS_TRAIT(H, TRAIT_ENTCORE), "Heartwood survived the species change.")
	TEST_ASSERT(!H.has_status_effect(/datum/status_effect/debuff/bleedingworst), "Myconids must shed previous blood loss effects.")
	TEST_ASSERT_EQUAL(H.get_blood_volume(), BLOOD_VOLUME_NORMAL, "An old sap deficit must not put a bloodless Myconid into critical condition.")
	TEST_ASSERT(HAS_TRAIT(H, TRAIT_PERMAMUTE), "Myconids use telepathy instead of speech.")
	TEST_ASSERT(locate(/datum/action/innate/myconid_telepathy) in H.actions, "Myconids need Telepathy.")
	var/obj/item/clothing/head/roguetown/helmet/leather/advanced/mycohelm/cap = H.skin_armor
	TEST_ASSERT(istype(cap), "Myconids must have a natural crown.")
	var/datum/armor/initial_armor = cap.armor
	cap.obj_integrity -= 1
	cap.mend_cap(H)
	TEST_ASSERT_EQUAL(cap.armor, initial_armor, "Mending a damaged cap must preserve its armour.")
	TEST_ASSERT_EQUAL(cap.obj_integrity, cap.max_integrity, "Meditation must restore the cap.")
	cap.body_parts_covered_dynamic &= ~HEAD
	cap.mend_cap(H)
	TEST_ASSERT_EQUAL(cap.body_parts_covered_dynamic, cap.body_parts_covered, "Meditation must repair peeled coverage even at full integrity.")
	TEST_ASSERT(vice_conflicts_with_species(/datum/charflaw/mute, H.dna.species), "Innate silence cannot fund the Mute vice.")
	TEST_ASSERT(H.head_hair_choice() == CUSTOMIZER_CHOICE(/datum/customizer_choice/bodypart_feature/hair/head/myco_hat), "Editing a Myconid must offer caps.")
	cap.obj_integrity = 0
	cap.obj_break()
	cap.mend_cap(H)
	TEST_ASSERT(!cap.obj_broken && cap.armor == initial_armor, "A broken crown must regain its protection.")
	var/datum/status_effect/debuff/myconid_regrow/penalty = H.apply_status_effect(/datum/status_effect/debuff/myconid_regrow)
	TEST_ASSERT(penalty.needs_processing, "The regrowth penalty must process its expiry.")
	cap.obj_integrity -= 10
	H.set_species(/datum/species/floran/myconid)
	TEST_ASSERT(H.skin_armor == cap && cap.obj_integrity == cap.max_integrity - 10, "Reapplying a Myconid must retain crown damage.")
	TEST_ASSERT(H.has_status_effect(/datum/status_effect/debuff/myconid_regrow) == penalty, "Reapplying a Myconid must retain regrowth fatigue.")
	penalty.duration = world.time - 2
	penalty.process()
	TEST_ASSERT(!H.has_status_effect(/datum/status_effect/debuff/myconid_regrow), "An expired regrowth penalty must be removed.")

	H.set_species(/datum/species/floran/florans)
	TEST_ASSERT(!(locate(/datum/action/innate/myconid_telepathy) in H.actions), "Telepathy survived the species change.")
	TEST_ASSERT_NULL(H.skin_armor, "A Floran must not retain a Myconid crown.")
	TEST_ASSERT(!HAS_TRAIT(H, TRAIT_PERMAMUTE), "A Floran must be able to speak.")
	TEST_ASSERT(!vice_conflicts_with_species(/datum/charflaw/mute, H.dna.species), "A Floran may still choose Mute.")
	TEST_ASSERT(H.accepts_flesh_healing(), "Ordinary healing must return with the new species.")
	TEST_ASSERT(!HAS_TRAIT(H, TRAIT_NOBREATH), "A Floran needs air.")
	head = H.get_bodypart(BODY_ZONE_HEAD)
	TEST_ASSERT(head.dismemberable, "Only the Ent should have an inseparable head.")
