/mob/living/carbon/human/proc/head_hair_choice()
	if(ismyconid(src))
		return CUSTOMIZER_CHOICE(/datum/customizer_choice/bodypart_feature/hair/head/myco_hat)
	return CUSTOMIZER_CHOICE(/datum/customizer_choice/bodypart_feature/hair/head/humanoid)

/datum/customizer/bodypart_feature/hair/head/myco_hat
	name = "Cap"
	customizer_choices = list(/datum/customizer_choice/bodypart_feature/hair/head/myco_hat)

/datum/customizer_choice/bodypart_feature/hair/head/myco_hat
	name = "Cap"
	sprite_accessories = list(
		/datum/sprite_accessory/hair/head/myco_hat/wide,
		/datum/sprite_accessory/hair/head/myco_hat/plain,
		/datum/sprite_accessory/hair/head/myco_hat/honey,
		/datum/sprite_accessory/hair/head/myco_hat/fancy,
		/datum/sprite_accessory/hair/head/myco_hat/chanterelle,
		/datum/sprite_accessory/hair/head/myco_hat/morel,
		/datum/sprite_accessory/hair/head/myco_hat/tall,
		/datum/sprite_accessory/hair/head/myco_hat/heretical,
		)

/datum/customizer_choice/bodypart_feature/hair/head/myco_hat/get_random_accessory(datum/customizer_entry/entry, datum/preferences/prefs)
	return pick(sprite_accessories)

/datum/customizer/organ/horns/petals
	name = "Petals"
	customizer_choices = list(/datum/customizer_choice/organ/horns/petals)
	allows_disabling = TRUE

/datum/customizer_choice/organ/horns/petals
	name = "Petals"
	organ_type = /obj/item/organ/horns
	sprite_accessories = list(
		/datum/sprite_accessory/horns/petals/flowery,
		/datum/sprite_accessory/horns/petals/rose,
		/datum/sprite_accessory/horns/petals/lily,
		/datum/sprite_accessory/horns/petals/lily_ribs,
		)

/datum/customizer/organ/snout/ent_veil
	customizer_choices = list(/datum/customizer_choice/organ/snout/ent_veil)
	name = "Veil"
	allows_disabling = TRUE
	default_disabled = FALSE

/datum/customizer_choice/organ/snout/ent_veil
	name = "Veil"
	organ_type = /obj/item/organ/snout/ent
	sprite_accessories = list(
		/datum/sprite_accessory/snout/ent_veil/hollow/birch,
		/datum/sprite_accessory/snout/ent_veil/hollow/oak,
		/datum/sprite_accessory/snout/ent_veil/hollow/swamp,
		/datum/sprite_accessory/snout/ent_veil/shrike,
		)

// Every ent preset wears the Sticks growth on the limbs by default; the Heartwood
// pieces sit on top of them.
/datum/body_marking_set/ent_birch
	name = "Birch"
	body_marking_list = list(
		/datum/body_marking/ent/chest/birch_mark,
		/datum/body_marking/ent/limbs/birch,
		/datum/body_marking/ent/limbs/sticks,
		)

/datum/body_marking_set/ent_oak
	name = "Oak"
	body_marking_list = list(
		/datum/body_marking/ent/chest/oak_mark,
		/datum/body_marking/ent/limbs/oak,
		/datum/body_marking/ent/limbs/sticks,
		)

/datum/body_marking_set/ent_swamp
	name = "Swamp"
	body_marking_list = list(
		/datum/body_marking/ent/chest/swamp_mark,
		/datum/body_marking/ent/chest/swamp_over,
		/datum/body_marking/ent/limbs/swamp,
		/datum/body_marking/ent/limbs/sticks,
		)

/datum/body_marking_set/ent_bloom
	name = "Bloom"
	body_marking_list = list(
		/datum/body_marking/ent/head/bloom,
		/datum/body_marking/ent/chest/grass,
		/datum/body_marking/ent/chest/petals_lower,
		/datum/body_marking/ent/limbs/petals,
		/datum/body_marking/ent/limbs/sticks,
		)

/datum/body_marking/ent
	icon = 'icons/mob/species/grovekin/growths.dmi'

	// Grayscale; painted with the Heartwood colour until recoloured.
	default_color = DEFAULT_SKIN_OR_PRIMARY

/datum/body_marking/ent/head
	affected_bodyparts = HEAD

/datum/body_marking/ent/chest
	affected_bodyparts = CHEST

/datum/body_marking/ent/limbs
	affected_bodyparts = ARM_LEFT | ARM_RIGHT | LEG_LEFT | LEG_RIGHT

/datum/body_marking/ent/head/bloom
	name = "Petal Crown"
	icon_state = "flower_overPETALS"

/datum/body_marking/ent/chest/birch_mark
	name = "Birch Mark"
	icon_state = "birch_mark"

/datum/body_marking/ent/chest/oak_mark
	name = "Oak Mark"
	icon_state = "oak_mark"

/datum/body_marking/ent/chest/swamp_mark
	name = "Swamp Mark"
	icon_state = "swamp_mark"

/datum/body_marking/ent/chest/swamp_over
	name = "Swamp Overgrowth"
	icon_state = "swamp_over"

/datum/body_marking/ent/chest/grass
	name = "Grass and Petals"
	icon_state = "flower_overGRASS"

/datum/body_marking/ent/chest/petals_lower
	name = "Petal Skirt"
	icon_state = "flower_overPETALSbottom"

/datum/body_marking/ent/limbs/birch
	name = "Birch"
	icon_state = "birch"

/datum/body_marking/ent/limbs/oak
	name = "Oak"
	icon_state = "oak"

/datum/body_marking/ent/limbs/swamp
	name = "Swamp"
	icon_state = "swamp"

/datum/body_marking/ent/limbs/petals
	name = "Ent Petals"
	icon_state = "ent_petal"

/datum/body_marking/ent/limbs/sticks
	name = "Sticks"
	icon_state = "sticks_over"

/datum/body_marking/carni
	icon = 'icons/mob/species/grovekin/growths.dmi'

	// The pieces carry their own baked colours, so white leaves them as drawn.
	default_color = "FFF"

/datum/body_marking/carni/overgrowth
	name = "Carni Overgrowth"
	icon_state = "carni_over"
	affected_bodyparts = HAND_LEFT|HAND_RIGHT|LEG_LEFT|LEG_RIGHT

// Face hollows use the Heartwood colour until recoloured.
/datum/sprite_accessory/snout/ent_veil
	abstract_type = /datum/sprite_accessory/snout/ent_veil
	icon = 'icons/mob/species/grovekin/growths.dmi'

	// The sheet carries the finished state, so this draws it as-is instead of asking for
	// per-layer "_ADJ" copies the way the snout sheet does.
	relevant_layers = null
	layer = BODY_ADJ_LAYER - 0.2
	color_key_name = "Growth"
	color_key_defaults = list(KEY_SKIN_COLOR)
	gendered_variants = FALSE

/datum/sprite_accessory/snout/ent_veil/get_icon_state(obj/item/organ/organ, obj/item/bodypart/bodypart, mob/living/carbon/owner)
	return "[icon_state]_[owner?.gender == FEMALE ? "f" : "m"]"

/datum/sprite_accessory/snout/ent_veil/is_visible(obj/item/organ/organ, obj/item/bodypart/bodypart, mob/living/carbon/owner)
	// While the *veil emote has the veil pulled aside, nothing is drawn.
	if(istype(organ, /obj/item/organ/snout/ent))
		var/obj/item/organ/snout/ent/veil_organ = organ
		if(!veil_organ.veil_worn)
			return FALSE
	return ..()

/datum/sprite_accessory/snout/ent_veil/hollow/birch
	name = "Birch Hollow"
	icon_state = "birch_hollow_head"

/datum/sprite_accessory/snout/ent_veil/hollow/oak
	name = "Oak Hollow"
	icon_state = "oak_hollow_head"

/datum/sprite_accessory/snout/ent_veil/hollow/swamp
	name = "Swamp Hollow"
	icon_state = "swamp_hollow_head"

/datum/sprite_accessory/snout/ent_veil/shrike
	name = "Shrike"
	icon_state = "shrike_ent_head"
	// The shrike is painted, not bark: a white default leaves the bird its own
	// colours (it was the one growth that did not paint with the Heartwood).
	default_colors = list("#FFFFFF")

/datum/sprite_accessory/horns/petals
	abstract_type = /datum/sprite_accessory/horns/petals
	icon = 'icons/mob/species/grovekin/growths.dmi'
	relevant_layers = null
	layer = BODY_FRONT_LAYER
	color_key_name = "Petals"
	default_colors = list("#FFFFFF")
	gendered_variants = FALSE

/datum/sprite_accessory/horns/petals/get_icon_state(obj/item/organ/organ, obj/item/bodypart/bodypart, mob/living/carbon/owner)
	return "[icon_state]_[owner?.gender == FEMALE ? "f" : "m"]"

/datum/sprite_accessory/horns/petals/flowery
	name = "Flowery"
	icon_state = "head_carni_flowery"

/datum/sprite_accessory/horns/petals/rose
	name = "Rose"
	icon_state = "head_carni_rose"

/datum/sprite_accessory/horns/petals/lily
	name = "Lily"
	icon_state = "head_carni_lily"

/datum/sprite_accessory/horns/petals/lily_ribs
	name = "Lily Ribs"
	icon_state = "head_carni_lily_ribs"

/datum/sprite_accessory/hair/head/myco_hat
	abstract_type = /datum/sprite_accessory/hair/head/myco_hat
	icon = 'icons/mob/species/grovekin/caps.dmi'

/datum/sprite_accessory/hair/head/myco_hat/wide
	name = "Wide Mushroom Cap"
	icon_state = "wide_cap"

/datum/sprite_accessory/hair/head/myco_hat/plain
	name = "Plain Mushroom Cap"
	icon_state = "plain_cap"

/datum/sprite_accessory/hair/head/myco_hat/honey
	name = "Honey Mushroom Cap"
	icon_state = "honey_cap"

/datum/sprite_accessory/hair/head/myco_hat/fancy
	name = "Fancy Mushroom Cap"
	icon_state = "fancy_cap"

/datum/sprite_accessory/hair/head/myco_hat/chanterelle
	name = "Chanterelle Cap"
	icon_state = "chanterelle_cap"

/datum/sprite_accessory/hair/head/myco_hat/morel
	name = "Morel Cap"
	icon_state = "morel_cap"

/datum/sprite_accessory/hair/head/myco_hat/tall
	name = "Freakishly Tall Cap"
	icon_state = "tall_cap"

/datum/sprite_accessory/hair/head/myco_hat/heretical
	name = "Heretical Cap"
	icon_state = "heretical_cap"

/obj/item/organ/snout/ent
	name = "ent veil"
	/// Whether the veil hangs over the face. The *veil emote toggles it.
	var/veil_worn = TRUE

/obj/item/organ/snout/ent/get_icon_cache_key(obj/item/bodypart/bodypart)
	. = ..()
	if(!veil_worn)
		. += "-veil-aside"
