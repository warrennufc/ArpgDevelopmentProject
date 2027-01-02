class_name EachUisce
extends ProceduralCreature
## Each-uisce, Act 1 elite chaser: the water-horse, bridled with a ship's
## anchor chain. The body is a PLACEHOLDER blockout; the motion is the point.

## Small things it does while it stands.
enum Fidget { SWISH, DIP, SNORT }

const CHAIN_LINKS := 9
const LINK := 0.13
## Iron falls like iron: pulled down harder than the world does, and braked as much harder,
## so it trails no further behind a run but hangs again at once (m/s^2, 1/s).
const CHAIN_PULL := 24.0
const CHAIN_DRAG := 3.5
## See HangingChain.least_bend. This lets a link turn 74 degrees against the next.
const CHAIN_BEND := 1.6
## What it can't pass through: the chest, and the forelegs from shoulder to hoof, as thick
## as they are and half a link more.
const CHEST_MIDDLE := Vector3(0.0, 1.25, -0.5)
const CHEST_RADIUS := 0.44
const FORELEG_RADII: Array[float] = [0.13, 0.09, 0.075]
const NECK_BASE := Vector3(0.0, 1.4, -0.56)
const NECK_MID := Vector3(0.0, 1.72, -0.88)
const POLL := Vector3(0.0, 2.02, -1.12)
const MUZZLE := Vector3(0.0, 1.6, -1.5)
const DOCK := Vector3(0.0, 1.46, 0.86)
const TAIL_LINK := 0.3
## Where the chain leaves the bit, along the head.
const BIT := Vector3(0.0, 1.57, -1.4)
const JAW_HINGE := Vector3(0.0, 1.84, -1.2)
## Root of the right ear; the left one mirrors it.
const EAR := Vector3(0.055, 2.08, -1.13)
## Locks of the mane that swing on their own, from the withers to the poll.
const MANE_LOCKS := 5

# At rest. All of it follows from gaze.time, so every frame rate sees the same.
## Seconds it stands on one hind leg, and in which it goes over (a spring: Hz and
## damping). Real horses change far less often; nobody would be there to see it.
const STAND_TIME := 3.7
const SHIFT_FREQUENCY := 0.5
const SHIFT_DAMPING := 0.62
## The fore feet: the croup swings over from one hind leg to the other about here.
const SHIFT_PIVOT := Vector3(0.0, 1.3, -0.43)
const SHIFT_YAW := 3.4
## Between the hips: the pelvis drops (m) and tips (degrees) to the idle leg.
const HIPS := Vector3(0.0, 1.28, 0.52)
const HIP_DROP := 0.034
const HIP_TIP := 11.0
## How far the idle hoof tips up onto its toe, in degrees.
const TOE_TIP := -32.0
## How low the neck hangs and the nose tucks while nothing stirs it, in degrees.
const DROWSE_NECK := -13.0
const DROWSE_HEAD := 7.0
## Hz in which it settles into that and comes out of it.
const REST_FREQUENCY := 1.3
## What a breath does: girth of the ribs as shares of width and
## depth, chest and neck in degrees, rise of the chest in metres.
const BREATH_GIRTH := Vector3(0.055, 0.035, 0.0)
const BREATH_CHEST := 0.5
const BREATH_NECK := 1.5
const RIBS := Vector3(0.0, 1.28, -0.2)
## Something small happens this often, in this order.
const FIDGET_EVERY := 2.9
const FIDGETS: Array[Fidget] = [
	Fidget.SWISH, Fidget.DIP, Fidget.SWISH, Fidget.SNORT, Fidget.SWISH, Fidget.SWISH, Fidget.DIP
]
const SWISH_TIME := 1.3
const SWISH := 46.0
const DIP_TIME := 1.9
const DIP := 15.0
const SNORT_TIME := 0.95
const SNORT_SHAKES := 3.0
const SNORT_ROLL := 9.0
const SNORT_GAPE := 0.35
## Ears, in degrees: x back, z out to the side. Idle, pricked, and at a run.
const EAR_IDLE := Vector3(14.0, 0.0, 20.0)
const EAR_PRICKED := Vector3(-14.0, 0.0, -2.0)
const EAR_RUN := 26.0
const EAR_FLICK_EVERY := 1.9
const EAR_FLICK_TIME := 0.34
const EAR_FLICK := 32.0

# Looking.
## Shares of a look taken by the neck, its top and the head. They add up to 1.
const LOOK_NECK := 0.3
const LOOK_TOP := 0.32
const LOOK_HEAD := 0.38
## Share of the look it keeps at a run and in a strike.
const LOOK_RUN := 0.5
const LOOK_STRIKE := 0.25
const LOOK_FREQUENCY := 1.6

# The mane trails behind the neck: seconds it lags, and its spring.
const MANE_LAG := 0.06
const MANE_MOST := 16.0
const MANE_FREQUENCY := 1.7
const MANE_DAMPING := 0.3
## Share of the neck's tilt the locks hang back out of.
const MANE_HANG := 0.5

var pelvis: int
var chest: int
var neck: int
var neck_top: int
var head: int
var jaw: int
var tail: int
var chain: int
var ears: int
var mane: int
var eyes: MeshInstance3D

var _nod := DampedSpring.new()
var _whip := DampedSpring.new()
## x: how far it has settled at rest. y: share of its look it takes up.
var _ease := DampedSpring.new()
var _mane := DampedSpring.new()
var _last_neck := Vector3.ZERO
## 0 to 1: rests with nothing to do. Weight on its right (1) or left (-1) hind leg.
var _rest: float = 0.0
var _weight: float = 0.0
## 0 to 1: how full its lungs are.
var _breath: float = 0.0
## Turn of the pelvis over the hind legs, in the trunk.
var _hips := Transform3D.IDENTITY
## Tip of each hoof by _rest, on top of the gait's own.
var _tips := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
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
	ears = skeleton.get_bone_count()
	for side: float in [-1.0, 1.0]:
		_add_bone("Ear%s" % ("L" if side < 0.0 else "R"), Transform3D.IDENTITY)
	mane = skeleton.get_bone_count()
	for i in MANE_LOCKS:
		_add_bone("Mane%d" % i, Transform3D.IDENTITY)
	_links.setup(CHAIN_LINKS + 1, LINK, BIT)
	_links.bumper_radius = CHEST_RADIUS
	_links.gravity = CHAIN_PULL
	_links.least_bend = CHAIN_BEND
	for leg in 2:
		_links.limb_radii.append_array(FORELEG_RADII)
	_links.limbs.resize(2 * _links.limb_radii.size())


func _make_body() -> void:
	_flesh = ShaderMaterial.new()
	_flesh.shader = preload("res://scripts/animation/mobs/each_uisce_flesh.gdshader")
	var body := EachUisceBody.new()
	body.build(self, _flesh)


func snap() -> void:
	_links.reset(global_transform * BIT)
	_ease.reset(Vector3(0.0, 1.0, 0.0))
	_mane.reset()
	_last_neck = Vector3.ZERO
	super()


func _revive() -> void:
	_nod.reset()
	_whip.reset()
	_fade = 0.0
	eyes.visible = true
	_flesh.set_shader_parameter(&"fade", 0.0)
	_water.clear()


## The bones that belong to a leg, for the body builder.
func leg_bone(leg: int) -> int:
	return _first_bones[leg]


func dress(mesh: ArrayMesh, extra := false) -> MeshInstance3D:
	if extra:
		return _dress_extra(mesh)
	_dress(mesh)
	return body_mesh


## Where a lock of the mane turns: on the crest of the neck.
static func lock_root(lock: int) -> Vector3:
	var along := (lock + 0.5) / MANE_LOCKS
	var root := Vector3(0.0, 1.62, -0.42).lerp(POLL + Vector3(0.0, 0.1, 0.0), along)
	return root + Vector3(0.0, 0.07, 0.07) * sin(PI * along)


func _look(delta: float) -> void:
	super(delta)
	var look := lerpf(1.0, LOOK_RUN, rig.activity)
	if main_move.is_playing():
		look = LOOK_STRIKE
	# What it has seen rouses it before it sets off.
	var settled := gaze.calm * (1.0 - gaze.alert)
	var eased := _ease.step(Vector3(settled, look, 0.0), REST_FREQUENCY, 1.0, delta)
	_rest = clampf(eased.x, 0.0, 1.0)
	_weight = _weight_side() * _rest
	# In quicker than out, and a little still between two breaths.
	var beat := TAU * data.breath_rate * gaze.time
	_breath = (0.5 - 0.5 * cos(beat - 0.5 * sin(beat))) * follow.breath


## Stands now on the right hind leg (1), now on the left (-1), and swings a
## little past as the weight arrives.
func _weight_side() -> float:
	var turns := gaze.time / STAND_TIME
	var side := 1.0 if floori(turns) % 2 == 0 else -1.0
	var since := fposmod(turns, 1.0) * STAND_TIME
	var omega := TAU * SHIFT_FREQUENCY
	var ring := omega * sqrt(1.0 - SHIFT_DAMPING * SHIFT_DAMPING)
	var left := cos(ring * since) + SHIFT_DAMPING * omega / ring * sin(ring * since)
	return side * (1.0 - 2.0 * exp(-SHIFT_DAMPING * omega * since) * left)


func _pose_trunk() -> void:
	super()
	var degree := deg_to_rad(1.0)
	trunk *= about(SHIFT_PIVOT, Basis(Vector3.UP, _weight * SHIFT_YAW * degree))
	_hips = about(HIPS, Basis(Vector3.BACK, _weight * HIP_TIP * degree))
	_hips.origin.y -= HIP_DROP * absf(_weight)


## The hind legs hang from the pelvis.
func _hip_place(leg: LegSpec, body: Transform3D, at: Vector3) -> Vector3:
	var hip := super(leg, body, at)
	if leg.hip.z > 0.0:
		hip += body.basis * (_hips * leg.hip - leg.hip)
	return hip


## The idle hind hoof tips onto its toe where it stands.
func _roll_toes(delta: float) -> void:
	for i in _tips.size():
		_drawn_leans[i] -= _tips[i]
	super(delta)
	_tips[2] = TOE_TIP * maxf(_weight, 0.0)
	_tips[3] = TOE_TIP * maxf(-_weight, 0.0)
	for i in _tips.size():
		_drawn_leans[i] += _tips[i]


## How far into the kind of fidget it is, 0 to 1, or -1 when it isn't at it.
func _fidget(kind: Fidget, lasts: float) -> float:
	var slot := gaze.time / FIDGET_EVERY
	if FIDGETS[posmod(floori(slot), FIDGETS.size())] != kind:
		return -1.0
	var into := fposmod(slot, 1.0) * FIDGET_EVERY / lasts
	return into if into < 1.0 else -1.0


## Swells and dies away smoothly over 0 to 1, nothing outside.
static func _swell(into: float) -> float:
	return pow(sin(PI * into), 2.0) if into > 0.0 and into < 1.0 else 0.0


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
		Vector3(0.0, 1.3, -0.2),
		Basis.from_euler(Vector3(bound * 0.5 + _breath * BREATH_CHEST, bend, 0.0) * degree)
	)
	# The croup sways over its hind legs; withers and neck stay where they were.
	var girth := about(RIBS, Basis.from_scale(Vector3.ONE + BREATH_GIRTH * _breath))
	skeleton.set_bone_pose(pelvis, trunk * _hips * loins)
	skeleton.set_bone_pose(chest, trunk * ribs * girth)
	_pose_neck(tick, trunk * ribs, bend)
	_pose_tail(tick, trunk * _hips * loins)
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
	var dip := _swell(_fidget(Fidget.DIP, DIP_TIME)) * DIP * _rest
	var idle := DROWSE_NECK * _rest - dip + BREATH_NECK * _breath
	var bow := Vector3(idle, -_weight * SHIFT_YAW, 0.0)
	var look := Vector3(gaze.turn.y, gaze.turn.x, 0.0) * _ease.value.y
	var low := (nod * 0.6 + keyed * 0.55 + bow * 0.6 + look * LOOK_NECK) * degree
	var high := (nod * 0.4 + keyed * 0.45 + bow * 0.4 + look * LOOK_TOP) * degree
	var first := base * about(NECK_BASE, Basis.from_euler(low, EULER_ORDER_YXZ))
	var second := first * about(NECK_MID, Basis.from_euler(high, EULER_ORDER_YXZ))
	var face := _keys[MoveTrack.Channel.HEAD_ROT] - Vector3(nod.x * 0.55, 0.0, 0.0)
	face += look * LOOK_HEAD
	face.x += DROWSE_HEAD * _rest - BREATH_NECK * _breath
	var snort := _fidget(Fidget.SNORT, SNORT_TIME)
	var blow := _swell(snort) * _rest
	face.z += SNORT_ROLL * blow * sin(TAU * SNORT_SHAKES * snort)
	var skull := second * about(POLL, Basis.from_euler(face * degree, EULER_ORDER_YXZ))
	skeleton.set_bone_pose(neck, first)
	skeleton.set_bone_pose(neck_top, second)
	skeleton.set_bone_pose(head, skull)
	var gape := -_keys[MoveTrack.Channel.GRIP].z * 0.5 - SNORT_GAPE * blow
	skeleton.set_bone_pose(jaw, skull * about(JAW_HINGE, Basis(Vector3.RIGHT, gape)))
	_pose_ears(skull)
	_pose_mane(delta, first, second)


## Each ear minds its own business until something takes them both forward.
func _pose_ears(skull: Transform3D) -> void:
	var turn := EAR_IDLE.lerp(EAR_PRICKED, gaze.alert)
	turn.x += EAR_RUN * rig.pace
	var slot := gaze.time / EAR_FLICK_EVERY
	var flicks := posmod(floori(slot), 2)
	var flick := _swell(fposmod(slot, 1.0) * EAR_FLICK_EVERY / EAR_FLICK_TIME) * EAR_FLICK * _rest
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ear := turn + _keys[MoveTrack.Channel.ARM_L_ROT + i]
		ear.x += flick * float(i == flicks)
		var root := Vector3(side * EAR.x, EAR.y, EAR.z)
		var way := Vector3(ear.x, ear.y, -side * ear.z) * deg_to_rad(1.0)
		skeleton.set_bone_pose(ears + i, skull * about(root, Basis.from_euler(way)))


## The locks stay behind when the neck moves, swing past it and hang down again.
func _pose_mane(delta: float, low: Transform3D, high: Transform3D) -> void:
	var now := high.basis.get_euler(EULER_ORDER_YXZ)
	now.y += rig.yaw
	var gone := Vector3(
		now.x - _last_neck.x, angle_difference(_last_neck.y, now.y), now.z - _last_neck.z
	)
	_last_neck = now
	var behind := (gone * (-MANE_LAG / delta)).limit_length(deg_to_rad(MANE_MOST))
	var lag := _mane.step(behind, MANE_FREQUENCY, MANE_DAMPING, delta)
	# Turning left throws the locks out to the right, as a roll about the crest.
	var turn := Basis.from_euler(Vector3(lag.x - now.x * MANE_HANG, 0.0, lag.z - lag.y))
	for i in MANE_LOCKS:
		var base := low if 2 * i < MANE_LOCKS else high
		skeleton.set_bone_pose(mane + i, base * about(lock_root(i), turn))


func _pose_tail(delta: float, base: Transform3D) -> void:
	var keyed := _keys[MoveTrack.Channel.TAIL_ROT]
	var sway := sin(TAU * rig.phases[2]) * 5.0 * rig.activity
	var wanted := Vector3(
		-10.0 - 34.0 * rig.pace - follow.front_load * 6.0, 0.0, sway - rig.yaw_rate * 9.0
	)
	var swish := _fidget(Fidget.SWISH, SWISH_TIME)
	wanted.z += SWISH * _rest * _swell(swish) * sin(TAU * 1.5 * swish)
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
		_links.air_drag = CHAIN_DRAG + 6.0 * _fade
		_links.floor_height = rig.origin.y
		_links.bumper = frame * (skeleton.get_bone_pose(chest) * CHEST_MIDDLE)
		var bones := FORELEG_RADII.size()
		for i in _links.limb_radii.size():
			var leg := i / bones
			_links.limbs[2 * i] = frame * leg_joint(leg, i % bones)
			_links.limbs[2 * i + 1] = frame * leg_joint(leg, i % bones + 1)
		_links.advance(delta, frame * anchor)
	var into := frame.affine_inverse()
	for i in CHAIN_LINKS:
		var from := into * _links.points[i]
		var to := into * _links.points[i + 1]
		var hint := Vector3(0.12, 0.05, 1.0)
		skeleton.set_bone_pose(chain + i, aim(from, to, hint))


func _break_up(delta: float) -> void:
	var fade := clampf(_keys[MoveTrack.Channel.FADE].x, 0.0, 1.0)
	if fade != _fade:
		if _fade <= 0.0:
			var ends := frame * trunk
			_water.burst(
				ends * Vector3(0.0, 1.3, -0.6), ends * Vector3(0.0, 1.3, 0.7), rig.origin.y
			)
			marker_reached.emit(&"burst")
		_fade = fade
		eyes.visible = fade < 0.35
		_flesh.set_shader_parameter(&"fade", fade)
	if _water:
		_water.advance(delta)
