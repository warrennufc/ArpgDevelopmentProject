class_name ArmourSounds
extends RefCounted
## What the hero's chest armour adds to the sounds of his body, by its material
## (data/audio/armour_sounds.json, same names as data/items/gear_bases.json).
##
## AnimationSoundBridge asks it which gear sounds go with an event. The armour
## moves when the body does: a little with each step, hard in a dodge, a landing,
## a fall or a sudden stop.

const DATA_PATH := "res://data/audio/armour_sounds.json"
## Events that throw the armour about, and how many dB that is over or under its
## burst takes (PROPOSED). cloth follows its own clip instead. A scuff is the foot
## that stops the body, so the armour swings on. A swing turns the trunk only.
const BURSTS := {
	&"scuff:l": 0.0, &"scuff:r": 0.0, &"whoosh": -5.0, &"land": -1.0, &"body:fall": 0.0
}
## Seconds in which the same kind of movement is one jolt: a landing and the cloth
## that settles after it. Only a harder one is still heard, and ends the first.
const REPEAT := 0.15

static var _materials: Dictionary = {}

var material: StringName = &""
## How much lower the steps of a body under this weight sound.
var step_pitch := 1.0
## Sound set ("mail") to its level in dB.
var layers: Dictionary = {}


## No material, or an unknown one, is the bare rags: nothing is added.
func _init(worn: StringName = &"") -> void:
	material = worn
	var row: Dictionary = materials().get(String(worn), {})
	if worn != &"" and row.is_empty():
		push_warning("ArmourSounds: no sounds for the material %s" % worn)
	step_pitch = float(row.get("step_pitch", 1.0))
	layers = row.get("layers", {})


static func materials() -> Dictionary:
	if _materials.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			_materials = parsed.get("materials", {})
		else:
			push_error("ArmourSounds: cannot read %s" % DATA_PATH)
	return _materials


## How the armour moves in an event: walk, run or burst, or &"" when it does not.
## cloth is the rag sound that goes with the event, if it has one.
static func movement(event: StringName, cloth: StringName) -> StringName:
	if BURSTS.has(event):
		return &"burst"
	return StringName(String(cloth).get_slice("_", 2)) if event == &"cloth" else &""


## Sound keys and their level in dB for one movement.
func keys_for(event: StringName, moves: StringName) -> Dictionary:
	var keys := {}
	if moves != &"":
		for set_name: String in layers:
			var level := float(layers[set_name]) + float(BURSTS.get(event, 0.0))
			keys[StringName("gear_%s_%s" % [set_name, moves])] = level
	return keys
