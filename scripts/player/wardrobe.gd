class_name Wardrobe
extends RefCounted
## Puts what a hero's sheet says he wears on his body. Only the Riveted pieces have
## models so far (#101); anything else leaves the rags showing, and so does a piece that
## was never made for the body he or she has.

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
static func load_models(body := HeroKind.MALE) -> void:
	for piece: String in MODELS.values():
		var path := HeroKind.gear(body, piece)
		if path != "":
			_model(path)


static func _model(path: String) -> PackedScene:
	if not _models.has(path):
		_models[path] = load(path)
	return _models[path]


## The model a body wears for an item, or nothing when there is none.
static func model_of(item: GearItem, body := HeroKind.MALE) -> String:
	return HeroKind.gear(body, _piece_of(item))


static func dress(gear: WornGear, sheet: HeroSheet) -> void:
	for place: String in SLOTS:
		put(gear, place, _piece_of(sheet.worn.get(place)))


## The same pieces on another body, each in the cut made for that body.
static func carry_over(from: WornGear, to: WornGear) -> void:
	for place: String in SLOTS:
		put(to, place, from.get_meta(place, ""))


## Shows one piece at a place, or the rags for a piece without a model for this body.
static func put(gear: WornGear, place: String, piece: String) -> void:
	if gear.get_meta(place, "") == piece:
		return
	gear.set_meta(place, piece)
	var model := HeroKind.gear(gear.wearer, piece)
	if model == "" or not gear.wear(SLOTS[place], _model(model)):
		gear.take_off(SLOTS[place])


static func _piece_of(item: GearItem) -> String:
	return "" if item == null else MODELS.get(StringName(item.base["id"]), "")
