class_name Wardrobe
extends RefCounted
## Puts what a hero's sheet says he wears on his body. Only the Riveted pieces have
## models so far (#101); anything else leaves the rags showing.

const MODELS := {
	&"plate_head_b2": "riveted_coif",
	&"plate_chest_b2": "riveted_hauberk",
	&"plate_boots_b2": "riveted_greaves"
}
const SLOTS := {
	"head": WornGear.Slot.HEAD,
	"chest": WornGear.Slot.CHEST,
	"gloves": WornGear.Slot.GLOVES,
	"boots": WornGear.Slot.BOOTS,
	"belt": WornGear.Slot.BELT
}


static func model_of(item: GearItem) -> String:
	if item == null or not MODELS.has(StringName(item.base["id"])):
		return ""
	return "res://assets/models/gear/%s_soldier.glb" % MODELS[StringName(item.base["id"])]


static func dress(gear: WornGear, sheet: HeroSheet) -> void:
	for place: String in SLOTS:
		var model := model_of(sheet.worn.get(place))
		if gear.get_meta(place, "") == model:
			continue
		gear.set_meta(place, model)
		if model == "":
			gear.take_off(SLOTS[place])
		else:
			gear.wear(SLOTS[place], load(model))
