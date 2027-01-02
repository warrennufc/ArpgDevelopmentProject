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

static var _models := {}


## Loads every model with the zone, so that putting one on does not stall the fight.
static func load_models() -> void:
	for name: String in MODELS.values():
		_model(_path(name))


static func model_of(item: GearItem) -> String:
	if item == null or not MODELS.has(StringName(item.base["id"])):
		return ""
	return _path(MODELS[StringName(item.base["id"])])


static func _path(name: String) -> String:
	return "res://assets/models/gear/%s_soldier.glb" % name


static func _model(path: String) -> PackedScene:
	if not _models.has(path):
		_models[path] = load(path)
	return _models[path]


static func dress(gear: WornGear, sheet: HeroSheet) -> void:
	for place: String in SLOTS:
		var model := model_of(sheet.worn.get(place))
		if gear.get_meta(place, "") == model:
			continue
		gear.set_meta(place, model)
		if model == "":
			gear.take_off(SLOTS[place])
		else:
			gear.wear(SLOTS[place], _model(model))
