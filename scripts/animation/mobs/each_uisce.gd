class_name EachUisce
extends ProceduralCreature
## Each-uisce, Act 1 elite chaser: the water-horse, bridled with a ship's
## anchor chain. EachUisceBody hangs the modelled body on the bones made here.

const CHAIN_LINKS := 9
const LINK := 0.13
const NECK_BASE := Vector3(0.0, 1.4, -0.56)
const NECK_MID := Vector3(0.0, 1.72, -0.88)
const POLL := Vector3(0.0, 2.02, -1.12)
const MUZZLE := Vector3(0.0, 1.6, -1.5)
const DOCK := Vector3(0.0, 1.46, 0.86)
const TAIL_LINK := 0.3
## Where the chain leaves the bit, along the head.
const BIT := Vector3(0.0, 1.57, -1.4)

var pelvis: int
var chest: int
var neck: int
var neck_top: int
var head: int
var jaw: int
var tail: int
var chain: int
var eyes: MeshInstance3D

var _nod := DampedSpring.new()
var _whip := DampedSpring.new()
var _links := HangingChain.new()
var _flesh: ShaderMaterial
var _water: WaterBreak
var _fade: float = 0.0


func _ready() -> void:
	super()
	_water = WaterBreak.new()
	add_child(_water)


func _make_bones() -> void:
	super()
	pelvis = _add_bone("Pelvis", Transform3D.IDENTITY)
	chest = _add_bone("Chest", Transform3D.IDENTITY)
	neck = _add_bone("Neck", Transform3D.IDENTITY)
	neck_top = _add_bone("NeckTop", Transform3D.IDENTITY)
	head = _add_bone("Head", Transform3D.IDENTITY)
	jaw = _add_bone("Jaw", Transform3D.IDENTITY)
	tail = skeleton.get_bone_count()
	for i in 3:
		var at := DOCK + Vector3(0.0, -TAIL_LINK * i, 0.06)
		_add_bone("Tail%d" % i, aim(at, at + Vector3.DOWN, Vector3.BACK))
	chain = skeleton.get_bone_count()
	for i in CHAIN_LINKS:
		var at := BIT + Vector3.DOWN * (LINK * i)
		_add_bone("Chain%d" % i, aim(at, at + Vector3.DOWN, Vector3.BACK))
	_links.setup(CHAIN_LINKS + 1, LINK, BIT)
	_links.bumper_radius = 0.44


func _make_body() -> void:
	_flesh = ShaderMaterial.new()
	_flesh.shader = preload("res://scripts/animation/mobs/each_uisce_flesh.gdshader")
	var body := EachUisceBody.new()
	body.build(self, _flesh)


func snap() -> void:
	_links.reset(global_transform * BIT)
	super()


func _revive() -> void:
	_nod.reset()
	_whip.reset()
	_fade = 0.0
	eyes.visible = true
	_flesh.set_shader_parameter(&"fade", 0.0)
	_flesh.set_shader_parameter(&"iron_floor", 0.0)
	_water.clear()


func _pose_parts(delta: float) -> void:
	var tick := maxf(delta, 0.0001)
	var degree := deg_to_rad(1.0)
	# Spine: loins tuck and stretch with each bound, and bend into a turn.
	var bound := follow.front_load * maxf(rig.quad_gait - 1.0, 0.0) * 2.4
	var bend := clampf(rig.yaw_rate * 3.0, -7.0, 7.0)
	var loins := about(
		Vector3(0.0, 1.35, 0.2), Basis.from_euler(Vector3(-bound, -bend, 0.0) * degree)
	)
	var ribs := about(
		Vector3(0.0, 1.3, -0.2), Basis.from_euler(Vector3(bound * 0.5, bend, 0.0) * degree)
	)
	skeleton.set_bone_pose(pelvis, trunk * loins)
	skeleton.set_bone_pose(chest, trunk * ribs)
	_pose_neck(tick, trunk * ribs, bend)
	_pose_tail(tick, trunk * loins)
	_pose_chain(delta)
	_break_up(delta)


func _pose_neck(delta: float, base: Transform3D, bend: float) -> void:
	var degree := deg_to_rad(1.0)
	# The neck gives back most of the trunk's pitch so the head rides level,
	# dips as each forefoot lands, and stretches out with speed.
	var level := -trunk.basis.get_euler().x / degree
	level = clampf(level, -20.0, 20.0) * (0.0 if dead else 0.7)
	var wanted := Vector3(level - follow.front_load * 5.0 - 17.0 * rig.pace, bend * 2.6, 0.0)
	var nod := _nod.step(wanted, 2.4, 0.6, delta)
	var keyed := _keys[MoveTrack.Channel.NECK_ROT]
	var low := (nod * 0.6 + keyed * 0.55) * degree
	var high := (nod * 0.4 + keyed * 0.45) * degree
	var first := base * about(NECK_BASE, Basis.from_euler(low, EULER_ORDER_YXZ))
	var second := first * about(NECK_MID, Basis.from_euler(high, EULER_ORDER_YXZ))
	var face := _keys[MoveTrack.Channel.HEAD_ROT] - Vector3(nod.x * 0.55, 0.0, 0.0)
	var skull := second * about(POLL, Basis.from_euler(face * degree, EULER_ORDER_YXZ))
	skeleton.set_bone_pose(neck, first)
	skeleton.set_bone_pose(neck_top, second)
	skeleton.set_bone_pose(head, skull)
	var gape := -_keys[MoveTrack.Channel.GRIP].z * 0.5
	skeleton.set_bone_pose(jaw, skull * about(Vector3(0.0, 1.84, -1.2), Basis(Vector3.RIGHT, gape)))


func _pose_tail(delta: float, base: Transform3D) -> void:
	var keyed := _keys[MoveTrack.Channel.TAIL_ROT]
	var sway := sin(TAU * rig.phases[2]) * 5.0 * rig.activity
	var wanted := Vector3(
		-10.0 - 34.0 * rig.pace - follow.front_load * 6.0, 0.0, sway - rig.yaw_rate * 9.0
	)
	var whip := _whip.step(wanted + keyed, 1.7, 0.3, delta)
	var at := base * (DOCK + Vector3(0.0, 0.0, 0.06))
	var turn := base.basis
	var share := Basis.from_euler(whip * (deg_to_rad(1.0) * 0.6))
	for i in 3:
		turn = turn * share
		var rest := skeleton.get_bone_rest(tail + i).basis
		if built and at.y < 0.1:
			at.y = 0.1
		skeleton.set_bone_pose(tail + i, Transform3D(turn * rest, at))
		at += turn * Vector3(0.0, -TAIL_LINK, 0.0)


func _pose_chain(delta: float) -> void:
	var anchor := skeleton.get_bone_pose(head) * BIT
	if rigid:
		_links.reset(frame * anchor)
	elif delta > 0.0:
		# Iron comes to rest while the water runs off it.
		_links.air_drag = 1.6 + 6.0 * _fade
		_links.floor_height = rig.ground_height(_links.points[CHAIN_LINKS])
		_links.bumper = frame * (skeleton.get_bone_pose(chest) * Vector3(0.0, 1.25, -0.5))
		_links.advance(delta, frame * anchor)
	var into := frame.affine_inverse()
	for i in CHAIN_LINKS:
		var from := into * _links.points[i]
		var to := into * _links.points[i + 1]
		var hint := Vector3(0.12, 0.05, 1.0)
		skeleton.set_bone_pose(chain + i, aim(from, to, hint))


## Where the bridle falls to, in the yaw frame.
func _floor_under_head() -> float:
	var at := frame * (skeleton.get_bone_pose(head) * POLL)
	return rig.ground.call(at) - rig.origin.y


func _break_up(delta: float) -> void:
	var fade := clampf(_keys[MoveTrack.Channel.FADE].x, 0.0, 1.0)
	if fade != _fade:
		if _fade <= 0.0:
			var ends := frame * trunk
			_water.burst(
				ends * Vector3(0.0, 1.3, -0.6),
				ends * Vector3(0.0, 1.3, 0.7),
				rig.origin.y,
				rig.ground
			)
			_flesh.set_shader_parameter(&"iron_floor", _floor_under_head())
			marker_reached.emit(&"burst")
		_fade = fade
		eyes.visible = fade < 0.35
		_flesh.set_shader_parameter(&"fade", fade)
	if _water:
		_water.advance(delta)
