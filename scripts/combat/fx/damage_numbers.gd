class_name DamageNumbers
extends Node
## The number that jumps off a struck enemy: pops, rises and fades. A fixed pool,
## so a hit in the middle of a fight makes no new nodes (spec 0003).

const FONT_SIZE := 64
## Share of its life in which it pops to full size, and from which it fades.
const POP := 0.15
const FADE_FROM := 0.5

var _look: Dictionary = HitTable.block(&"number")
## Oldest first.
var _labels: Array[Label3D] = []
var _ages := {}
var _starts := {}


func _ready() -> void:
	for i in int(_look["pool"]):
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.render_priority = 10
		label.outline_render_priority = 9
		label.outline_size = 16
		label.font_size = FONT_SIZE
		label.outline_modulate = Color(0.05, 0.04, 0.03, 0.9)
		label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		label.hide()
		add_child(label)
		_labels.append(label)


func put(at: Vector3, damage: float, crit := false) -> void:
	var label: Label3D = _labels.pop_front()
	_labels.append(label)
	label.text = str(maxi(roundi(damage), 1))
	var size: float = _look["height_m"] * (HitTable.crit()["number_scale"] if crit else 1.0)
	label.pixel_size = size / FONT_SIZE
	label.modulate = Color(_look["crit_color" if crit else "color"] as String)
	_starts[label] = at + Vector3.UP * float(_look["above_m"])
	_ages[label] = 0.0
	_pose(label)
	label.show()


## The numbers on screen, oldest first.
func shown() -> Array[Label3D]:
	return _labels.filter(func(label: Label3D) -> bool: return label.visible)


func _process(delta: float) -> void:
	for label: Label3D in _ages.keys():
		_ages[label] += delta
		if _ages[label] >= _look["seconds"]:
			label.hide()
			_ages.erase(label)
		else:
			_pose(label)


func _pose(label: Label3D) -> void:
	var share: float = _ages[label] / _look["seconds"]
	label.global_position = _starts[label] + Vector3.UP * float(_look["rise_m"]) * ease(share, 0.4)
	label.scale = Vector3.ONE * lerpf(1.3, 1.0, clampf(share / POP, 0.0, 1.0))
	var alpha := 1.0 - smoothstep(FADE_FROM, 1.0, share)
	label.modulate.a = alpha
	label.outline_modulate.a = 0.9 * alpha
