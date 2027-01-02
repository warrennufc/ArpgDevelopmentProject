class_name HitSpray
extends MultiMeshInstance3D
## What flies off a struck enemy: drops, chips and the dust at its feet.
##
## One mesh, drawn once for every piece in the air. A piece is written once, when it
## starts; the shader flies it from there. So a blow through a crowd costs no
## nodes, and nothing at all between blows.

const SHADER := preload("res://scripts/combat/fx/hit_spray.gdshader")

## The alpha tells the shader what a piece is: dust is soft and hangs, a chip is a
## splinter that tumbles, and a drop (1) is drawn out along its way.
const DUST := 0.0
const CHIP := 0.6

## A piece keeps its start time in half precision, which grows coarser as the number
## grows: after minutes of blows without a pause, pieces would start late or not at
## all. So the first blow after this many seconds sets the clock back.
const CLOCK_LIMIT := 1.0
## The start time of a piece that has landed: too long ago ever to show again.
const LANDED := -100.0

## Pieces started by the last tick that had a hit.
var started := 0

var _look: Dictionary = HitTable.block(&"spray")
var _life := HitTable.limit(&"particle_seconds")
var _paint := ShaderMaterial.new()
var _next := 0
var _now := 0.0
var _last := -INF
var _tick := -1
## What each piece was started with: its speed, and its start time as the alpha.
var _flights := PackedColorArray()


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pieces fly all over the zone, so there is no box worth culling by.
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	_paint.shader = SHADER
	# Under the flash of the blow and the red rings, which start at 0.
	_paint.render_priority = -2
	_paint.set_shader_parameter(&"life", _life)
	_paint.set_shader_parameter(&"gravity", _look["gravity"])
	var quad := QuadMesh.new()
	quad.material = _paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = int(HitTable.limit(&"particles_max"))
	multimesh.visible_instance_count = 0
	_flights.resize(multimesh.instance_count)


## Sprays share of one hit's pieces away from its attacker.
func burst(hit: Dictionary, share: float) -> void:
	if _tick != Engine.get_physics_frames():
		_tick = Engine.get_physics_frames()
		started = 0
	if _now - _last > _life:
		# Nothing is in the air, so everything starts again.
		_now = 0.0
		_next = 0
		multimesh.visible_instance_count = 0
	elif _now > CLOCK_LIMIT:
		_set_clock_back()
	_last = _now
	var made: Dictionary = HitTable.material(hit["made_of"])
	var way := MeleeChaser.knockback_offset(hit["from"], hit["at"], 1.0)
	var drops := HitTable.color(made["spray"])
	var chips := Color(HitTable.color(made["chips"] if made["chips"] else made["spray"]), CHIP)
	# A bursting body comes apart in bigger pieces, and faster.
	var larger: float = hit.get("larger", 1.0)
	var faster: float = hit.get("faster", 1.0)
	for i in floori(hit["pieces"] * share):
		var chip: bool = randf() < _look["chip_share"]
		var spread: float = _look["spread_degrees"]
		var turn := deg_to_rad(clampf(randfn(0.0, spread * 0.5), -spread, spread))
		# Few are big and many small, and the small ones fly farthest.
		var big := pow(randf(), _look["few_big"])
		var speed := lerpf(_look["speed"][1], _look["speed"][0], sqrt(big)) * randf_range(0.6, 1.0)
		speed = maxf(speed, _look["speed"][0]) * faster
		var fly := way.rotated(Vector3.UP, turn) * speed
		fly.y = randf_range(0.2, 1.0) * float(_look["rise"]) * sqrt(speed)
		# From the edge of the body: inside it nobody would see the first frames.
		var edge := Vector3(fly.x, 0.0, fly.z).normalized() * float(hit["radius"])
		edge.y = randf_range(-0.3, 0.5)
		var sizes: Array = _look["chip_m" if chip else "drop_m"]
		var size := lerpf(sizes[0], sizes[1], big) * larger
		_start(hit["at"] + edge, fly, size, chips if chip else drops)
	var dust := Color(HitTable.color("dust"), DUST)
	# A body that lands raises it along its whole length.
	var lies: Vector3 = hit.get("lies", Vector3.ZERO)
	for i in floori(hit["dust"] * share):
		var fly := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * _between("dust_speed")
		fly.y = 0.4
		_start(hit["ground"] + lies * randf() + Vector3.UP * 0.1, fly, _between("dust_m"), dust)


func _start(at: Vector3, fly: Vector3, size: float, color: Color) -> void:
	multimesh.set_instance_transform(_next, Transform3D(Basis.from_scale(Vector3.ONE * size), at))
	multimesh.set_instance_color(_next, color.srgb_to_linear())
	_flights[_next] = Color(fly.x, fly.y, fly.z, _now)
	multimesh.set_instance_custom_data(_next, _flights[_next])
	_next += 1
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next)
	_next %= multimesh.instance_count
	started += 1


## Starts the clock at 0 again with pieces in the air: each keeps its age.
func _set_clock_back() -> void:
	for i in multimesh.visible_instance_count:
		var start := _flights[i].a
		if start == LANDED:
			continue
		_flights[i].a = start - _now if _now - start < _life else LANDED
		multimesh.set_instance_custom_data(i, _flights[i])
	_now = 0.0


func _process(delta: float) -> void:
	if multimesh.visible_instance_count == 0:
		return
	_paint.set_shader_parameter(&"now", _now)
	if _now - _last > _life:
		multimesh.visible_instance_count = 0
	_now += delta


func _between(key: String) -> float:
	return randf_range(_look[key][0], _look[key][1])
