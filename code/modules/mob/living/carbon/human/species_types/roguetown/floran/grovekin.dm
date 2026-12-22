// Grovekin adapted from zRainbowcat, Azure Peak #9563 (96901a28dd23).
// https://github.com/Azure-Peak/Azure-Peak/pull/9563
// Code AGPL-3.0. Sprites in icons/mob/species/grovekin are CC BY-SA 3.0,
// https://creativecommons.org/licenses/by-sa/3.0/
// Repacked by body and growth with renamed states for Bad Drakian.

/datum/species/floran
	abstract_type = /datum/species/floran
	name = "Grovekin"
	race_groups = list("Grovekin")
	id = "grovekin"

	default_color = "FFFFFF"
	species_traits = list(EYECOLOR,HAIR,FACEHAIR,LIPS,STUBBLE,OLDGREY)
	default_features = MANDATORY_FEATURE_LIST
	use_skintones = TRUE
	possible_ages = ALL_AGES_LIST
	disliked_food = NONE
	liked_food = NONE
	changesource_flags = MIRROR_BADMIN | WABBAJACK | MIRROR_MAGIC | MIRROR_PRIDE | RACE_SWAP | SLIME_EXTRACT

	dam_icon = 'icons/roguetown/mob/bodies/dam/dam_male.dmi'
	dam_icon_f = 'icons/roguetown/mob/bodies/dam/dam_female.dmi'
	soundpack_m = /datum/voicepack/male
	soundpack_f = /datum/voicepack/female
	enflamed_icon = "widefire"

/datum/species/floran/qualifies_for_rank(rank, list/features)
	return TRUE

/datum/species/floran/get_skin_list_tooltip()
	return get_skin_list()

/mob/living/carbon/human/species/floran/florans
	race = /datum/species/floran/florans

/datum/species/floran/florans
	name = "Floran"
	id = "floran"
	race_bonus = list(STAT_SPEED = 1)
	desc = "<b>Floran</b><br>Travellers sometimes mistake a motionless Floran for a thicket of carnivorous flowers. Those who leave their hunting bands for the town soon learn to announce themselves before approaching a stable.<br>+1 SPD. You eat, breathe and bleed as other folk do."
	limbs_icon_m = 'icons/mob/species/grovekin/floran_male.dmi'
	limbs_icon_f = 'icons/mob/species/grovekin/floran_female.dmi'
	organs = list(
		ORGAN_SLOT_BRAIN = /obj/item/organ/brain/floran,
		ORGAN_SLOT_HEART = /obj/item/organ/heart/floran,
		ORGAN_SLOT_LUNGS = /obj/item/organ/lungs/floran,
		ORGAN_SLOT_EYES = /obj/item/organ/eyes/floran,
		ORGAN_SLOT_EARS = /obj/item/organ/ears,
		ORGAN_SLOT_TONGUE = /obj/item/organ/tongue/floran,
		ORGAN_SLOT_LIVER = /obj/item/organ/liver/floran,
		ORGAN_SLOT_STOMACH = /obj/item/organ/stomach/floran,
		ORGAN_SLOT_APPENDIX = /obj/item/organ/appendix,
		ORGAN_SLOT_GUTS = /obj/item/organ/guts/floran,
		)
	customizers = list(
		/datum/customizer/organ/eyes/humanoid/floran,
		/datum/customizer/bodypart_feature/hair/head/humanoid,
		/datum/customizer/bodypart_feature/hair/facial/humanoid,
		/datum/customizer/bodypart_feature/accessory,
		/datum/customizer/bodypart_feature/face_detail,
		/datum/customizer/bodypart_feature/underwear,
		/datum/customizer/bodypart_feature/legwear,
		/datum/customizer/organ/testicles/anthro,
		/datum/customizer/organ/penis/anthro,
		/datum/customizer/organ/breasts/human,
		/datum/customizer/organ/vagina/human_anthro,
		/datum/customizer/bodypart_feature/pubes,
		/datum/customizer/bodypart_feature/pits,
		/datum/customizer/organ/horns/petals,
		)
	body_marking_sets = list(
		/datum/body_marking_set/none,
		/datum/body_marking_set/belly,
		/datum/body_marking_set/bellysocks,
		/datum/body_marking_set/tiger,
		/datum/body_marking_set/tiger_dark,
		/datum/body_marking_set/gradient,
		)
	body_markings = list(
		/datum/body_marking/flushed_cheeks,
		/datum/body_marking/eyeliner,
		/datum/body_marking/tonage,
		/datum/body_marking/nose,
		/datum/body_marking/bangs,
		/datum/body_marking/bun,
		/datum/body_marking/waist,
		/datum/body_marking/womb_tattoo,
		/datum/body_marking/butterfly,
		/datum/body_marking/carni/overgrowth,
		)

/datum/species/floran/florans/check_roundstart_eligible()
	return TRUE

/datum/species/floran/florans/get_skin_list()
	return list("Floran" = "FFFFFF")

/mob/living/carbon/human/species/floran/myconid
	race = /datum/species/floran/myconid

/datum/species/floran/myconid
	name = "Myconid"
	id = "myconid"
	no_equip = list(SLOT_HEAD)
	custom_clothes = TRUE
	natural_armor_type = /obj/item/clothing/head/roguetown/helmet/leather/advanced/mycohelm
	clothes_id = "dwarf"
	race_bonus = list()
	inherent_traits = list(TRAIT_PERMAMUTE, TRAIT_EASYDISMEMBER, TRAIT_REGROW_LIMBS, TRAIT_ZOMBIE_IMMUNE, TRAIT_NOBREATH, TRAIT_NOHUNGER)
	limbs_icon_m = 'icons/mob/species/grovekin/myconid_male.dmi'
	limbs_icon_f = 'icons/mob/species/grovekin/myconid_female.dmi'
	organs = list(
		ORGAN_SLOT_BRAIN = /obj/item/organ/brain/myconid,
		ORGAN_SLOT_HEART = /obj/item/organ/heart/myconid,
		ORGAN_SLOT_LUNGS = /obj/item/organ/lungs/myconid,
		ORGAN_SLOT_EYES = /obj/item/organ/eyes/myconid,
		ORGAN_SLOT_EARS = /obj/item/organ/ears,
		ORGAN_SLOT_TONGUE = /obj/item/organ/tongue/myconid,
		ORGAN_SLOT_LIVER = /obj/item/organ/liver/myconid,
		ORGAN_SLOT_STOMACH = /obj/item/organ/stomach/myconid,
		ORGAN_SLOT_APPENDIX = /obj/item/organ/appendix,
		ORGAN_SLOT_GUTS = /obj/item/organ/guts/myconid,
		)
	offset_features = list(
		OFFSET_ID = list(0,0), OFFSET_GLOVES = list(0,0), OFFSET_WRISTS = list(0,0),\
		OFFSET_CLOAK = list(0,0), OFFSET_FACEMASK = list(0,-4), OFFSET_HEAD = list(0,-4), \
		OFFSET_FACE = list(0,-4), OFFSET_BELT = list(0,-5), OFFSET_BACK = list(0,-4), \
		OFFSET_NECK = list(0,-4), OFFSET_MOUTH = list(0,-4), OFFSET_PANTS = list(0,0), \
		OFFSET_SHIRT = list(0,0), OFFSET_ARMOR = list(0,0), OFFSET_HANDS = list(0,-3), \
		OFFSET_BREASTS = list(0,-4), \
		OFFSET_ID_F = list(0,-4), OFFSET_GLOVES_F = list(0,-4), OFFSET_WRISTS_F = list(0,-4), OFFSET_HANDS_F = list(0,-4), \
		OFFSET_CLOAK_F = list(0,0), OFFSET_FACEMASK_F = list(0,-5), OFFSET_HEAD_F = list(0,-5), \
		OFFSET_FACE_F = list(0,-5), OFFSET_BELT_F = list(0,-5), OFFSET_BACK_F = list(0,-5), \
		OFFSET_NECK_F = list(0,-5), OFFSET_MOUTH_F = list(0,-5), OFFSET_PANTS_F = list(0,0), \
		OFFSET_SHIRT_F = list(0,0), OFFSET_ARMOR_F = list(0,0), OFFSET_UNDIES = list(0,-4), OFFSET_UNDIES_F = list(0,-4), \
		OFFSET_BREASTS_F = list(0,-4), \
		)
	species_traits = list(EYECOLOR,LIPS,NOBLOOD)
	customizers = list(
		/datum/customizer/organ/eyes/humanoid/myconid,
		/datum/customizer/bodypart_feature/hair/head/myco_hat,
		/datum/customizer/bodypart_feature/accessory,
		/datum/customizer/bodypart_feature/face_detail,
		/datum/customizer/bodypart_feature/underwear,
		/datum/customizer/bodypart_feature/legwear,
		/datum/customizer/organ/testicles/anthro,
		/datum/customizer/organ/penis/anthro,
		/datum/customizer/organ/breasts/human,
		/datum/customizer/organ/vagina/human_anthro,
		/datum/customizer/bodypart_feature/pubes,
		/datum/customizer/bodypart_feature/pits,
		)
	desc = "<b>Myconid</b><br>These quiet folk come from fungal colonies deep below the mountains. Their voices carry from mind to mind.<br>Use Telepathy to speak to one or all visible minds within seven tiles. You cannot cast spells that require speech. You need no food, drink or breath, and have no blood. Alcohol poisons you. Your limbs come away easily and regrow in sleep at a cost of -2 CON and -2 WIL for 15 minutes. Your cap is your only head armour. Complete *meditate to mend it."

/datum/species/floran/myconid/check_roundstart_eligible()
	return TRUE

/datum/species/floran/myconid/get_skin_list()
	return list("Myconid" = "FFFFFF")

/mob/living/carbon/human/species/floran/ent
	race = /datum/species/floran/ent

/datum/species/floran/ent
	name = "Ent"
	id = "ent"
	race_bonus = list(STAT_SPEED = -2, STAT_INTELLIGENCE = 1)
	skin_tone_wording = "Heartwood"
	desc = "<b>Ent</b><br>Some say the Treefather taught the woods to walk. Ents carry their grove with them, from the grain of their bark to the hollow that veils their face.<br>+1 INT, -2 SPD. Light feeds you and darkness starves you. You need neither water nor breath. You take 50% more burn damage. Ordinary healing miracles cannot mend your wood, but Mending can. Sap loss weakens you but cannot make you faint. Your head cannot be severed, but enough damage destroys your heartwood.<br>Use *veil to move your veil. Use Inroot on soil, grass or water to heal in place. Combat, movement or a grab uproots you. A minute rooted in open water regrows lost limbs. Burial in a closed, unmarked grave without rites can restore you if your soul may return."
	limbs_icon_m = 'icons/mob/species/grovekin/ent_male.dmi'
	limbs_icon_f = 'icons/mob/species/grovekin/ent_female.dmi'
	customizers = list(
		/datum/customizer/organ/eyes/humanoid/ent,
		/datum/customizer/bodypart_feature/hair/head/humanoid,
		/datum/customizer/bodypart_feature/hair/facial/humanoid,
		/datum/customizer/bodypart_feature/accessory,
		/datum/customizer/bodypart_feature/face_detail,
		/datum/customizer/bodypart_feature/underwear,
		/datum/customizer/bodypart_feature/legwear,
		/datum/customizer/organ/testicles/anthro,
		/datum/customizer/organ/penis/anthro,
		/datum/customizer/organ/breasts/human,
		/datum/customizer/organ/vagina/human_anthro,
		/datum/customizer/bodypart_feature/pubes,
		/datum/customizer/bodypart_feature/pits,
		/datum/customizer/organ/snout/ent_veil,
		)
	body_marking_sets = list(
		/datum/body_marking_set/none,
		/datum/body_marking_set/ent_birch,
		/datum/body_marking_set/ent_oak,
		/datum/body_marking_set/ent_swamp,
		/datum/body_marking_set/ent_bloom,
		)
	body_markings = list(
		/datum/body_marking/ent/head/bloom,
		/datum/body_marking/ent/chest/birch_mark,
		/datum/body_marking/ent/chest/oak_mark,
		/datum/body_marking/ent/chest/swamp_mark,
		/datum/body_marking/ent/chest/swamp_over,
		/datum/body_marking/ent/chest/grass,
		/datum/body_marking/ent/chest/petals_lower,
		/datum/body_marking/ent/limbs/birch,
		/datum/body_marking/ent/limbs/oak,
		/datum/body_marking/ent/limbs/swamp,
		/datum/body_marking/ent/limbs/petals,
		/datum/body_marking/ent/limbs/sticks,
		)
	species_traits = list(EYECOLOR,HAIR,FACEHAIR,LIPS,STUBBLE,OLDGREY)
	burnmod = 1.5
	heatmod = 1.5
	inherent_traits = list(
		TRAIT_ENTCORE,
		TRAIT_NOPAINSTUN,
		TRAIT_NOBREATH,
		TRAIT_TOXIMMUNE,
		TRAIT_ZOMBIE_IMMUNE,
		TRAIT_BLOODLOSS_IMMUNE,
		TRAIT_STABLEHEART,
		)
	organs = list(
		ORGAN_SLOT_BRAIN = /obj/item/organ/brain/ent,
		ORGAN_SLOT_HEART = /obj/item/organ/heart/ent,
		ORGAN_SLOT_LUNGS = /obj/item/organ/lungs/ent,
		ORGAN_SLOT_EYES = /obj/item/organ/eyes/ent,
		ORGAN_SLOT_EARS = /obj/item/organ/ears,
		ORGAN_SLOT_TONGUE = /obj/item/organ/tongue/ent,
		ORGAN_SLOT_LIVER = /obj/item/organ/liver/ent,
		ORGAN_SLOT_STOMACH = /obj/item/organ/stomach/ent,
		ORGAN_SLOT_GUTS = /obj/item/organ/guts/ent,
		)

	var/datum/action/innate/inroot/inroot
	var/photosyn_threshold = 0.15 // turf lumcount where drain turns into feeding (same bar as sneak/shadow lighting)
	var/photosyn_feed_rate = 3.6 // nutrition gained per Life tick once well lit
	var/dark_starve_rate = 7.2 // nutrition lost per Life tick in pitch darkness

/datum/species/floran/ent/check_roundstart_eligible()
	return TRUE

/datum/species/floran/ent/get_skin_list()
	return list(
		"Birch" = "FFFFFF",
		"Swamp" = "E3F2C6",
		"Oak" = "FFEFBA",
		)
