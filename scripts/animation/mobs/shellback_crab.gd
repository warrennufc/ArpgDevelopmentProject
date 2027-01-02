class_name ShellbackCrab
extends ProceduralCreature
## Shellback Crab, Act 1 bruiser: a shore crab under a wreck's hatch cover.
## The body is a PLACEHOLDER blockout; the motion is what this scene is for.

const SHELL := Color(0.16, 0.23, 0.21)
const SHELL_PALE := Color(0.42, 0.45, 0.36)
const TIP := Color(0.09, 0.1, 0.1)
const PLANKS: Array[Color] = [
	Color(0.36, 0.31, 0.26),
	Color(0.31, 0.27, 0.23),
	Color(0.4, 0.35, 0.29),
	Color(0.33, 0.29, 0.25),
	Color(0.38, 0.32, 0.27),
	Color(0.29, 0.26, 0.23),
]
const IRON := Color(0.12, 0.13, 0.14)
const BARNACLE := Color(0.62, 0.62, 0.56)
const EYE := Color(0.713, 1.0, 0.227)
## From the middle of the hatch to the rim it rocks on, in metres, and the sine of
## the tilt below which it rolls over that rim softly instead of clacking.
const HATCH_RIM := 0.58
const RIM_ROUND := 0.03
## Seconds of one slow breath, how far it lifts the hull (m) and tips it (degrees).
const BREATH_TIME := 3.9
const BREATH_RISE := 0.042
const BREATH_PITCH := 2.0
## It leans its weight from side to side: seconds there and back, metres, degrees.
const LEAN_TIME := 10.7
const LEAN_SHIFT := 0.05
const LEAN_ROLL := 2.4
## Seconds the hatch hangs behind the hull at rest, and how much of it shows.
const CREAK_LAG := 0.45
const CREAK_SHARE := 1.6
## Seconds from one meal to the next: the left claw picks, the crusher does less.
## Unequal, so that the two never fall into step.
const FEED_TIMES: Array[float] = [5.7, 6.9]
## The least of the keyed meal a claw does; the rest differs from meal to meal.
const SMALLEST_MEAL := 0.7
## On its guard the claws only sway: metres, and seconds there and back.
const GUARD_SWAY := 0.05
const GUARD_TIMES: Array[float] = [2.9, 3.7]
## Where the stalks join the hull (left; the right one is mirrored).
const STALK_ROOT := Vector3(-0.12, 0.52, -0.48)
## The eye on the side it looks to turns further than the other.
const NEAR_EYE := 1.15
const FAR_EYE := 0.8
## Each stalk also feels about on its own: degrees, and seconds there and back.
const STALK_DRIFT := 9.0
const STALK_TIMES: Array[float] = [3.1, 4.3]

var _carapace: int
var _hatch: int
var _eyes := PackedInt32Array()
var _arm_bones := PackedInt32Array()
var _fingers := PackedInt32Array()
var _glow: StandardMaterial3D
var _shell_lag := DampedSpring.new()


func _make_bones() -> void:
	super()
	_carapace = _add_bone("Carapace", Transform3D.IDENTITY)
	_hatch = _add_bone("Hatch", Transform3D.IDENTITY)
	for side in 2:
		var root := STALK_ROOT * Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0)
		_eyes.append(_add_bone("Eye%d" % side, Transform3D(Basis.IDENTITY, root)))
	for side in 2:
		_solve_arm(side, Transform3D.IDENTITY)
		_arm_bones.append(skeleton.get_bone_count())
		var flat := _leg_plane(3)
		for k in 3:
			_add_bone("Arm%d_%d" % [side, k], _bone_place(k, flat))
		_fingers.append(_add_bone("Finger%d" % side, _bone_place(2, flat)))


func _pose_trunk() -> void:
	_add_rest()
	super()


## What it does while nothing happens, added to the keys. All of it follows from
## the gaze's clock, so every frame rate sees the same, and fades with its calm.
func _add_rest() -> void:
	var calm := smoothstep(0.0, 1.0, gaze.calm)
	if calm <= 0.0:
		return
	var time := gaze.time
	var hull := _rest_hull(time)
	var behind := _rest_hull(time - CREAK_LAG)
	_keys[MoveTrack.Channel.BODY_POS] += (
		calm * Vector3(hull.z * LEAN_SHIFT, hull.y * BREATH_RISE, 0)
	)
	_keys[MoveTrack.Channel.BODY_ROT] += (
		calm * Vector3(hull.y * BREATH_PITCH, 0.0, -hull.z * LEAN_ROLL)
	)
	var creak := (behind - hull) * CREAK_SHARE
	_keys[MoveTrack.Channel.SHELL_ROT] += (
		calm * Vector3(creak.y * BREATH_PITCH, 0.0, -creak.z * LEAN_ROLL)
	)
	# It eats while it is at ease and holds its claws ready once it sees somebody.
	var wary := smoothstep(0.0, 1.0, gaze.alert)
	_add_meal(calm * (1.0 - wary))
	for side in 2:
		var sway := time * TAU / GUARD_TIMES[side]
		_keys[MoveTrack.Channel.ARM_L_POS + side] += (
			calm * wary * GUARD_SWAY * Vector3(sin(sway), cos(0.7 * sway), 0.5 * cos(sway))
		)


## Breath (y) and weight on the right legs (z), each about -1 to 1. It fills
## slowly and sinks a little quicker.
static func _rest_hull(time: float) -> Vector3:
	var breath := time * TAU / BREATH_TIME
	var lean := time * TAU / LEAN_TIME
	return Vector3(
		0.0, sin(breath + 0.35 * sin(breath)), 0.8 * sin(lean) + 0.3 * sin(2.3 * lean + 1.0)
	)


## The keyed "feed", one claw at a time on its own clock and never twice as far.
func _add_meal(share: float) -> void:
	var meal := data.find_move(&"feed")
	if meal == null or share <= 0.0:
		return
	for track in meal.tracks:
		var right := track.channel in [MoveTrack.Channel.ARM_R_POS, MoveTrack.Channel.ARM_R_ROT]
		if track.channel == MoveTrack.Channel.GRIP:
			_keys[track.channel].x += share * _meal_keys(track, 0).x
			_keys[track.channel].y += share * _meal_keys(track, 1).y
		else:
			_keys[track.channel] += share * _meal_keys(track, int(right))


func _meal_keys(track: MoveTrack, side: int) -> Vector3:
	# Meals start and end at nothing, so their size may change in between.
	var count := gaze.time / FEED_TIMES[side] + 0.15 * side
	var size := lerpf(SMALLEST_MEAL, 1.0, fposmod(floorf(count) * CreatureGaze.YAW_STEP, 1.0))
	return track.sample(fposmod(count, 1.0) * FEED_TIMES[side]) * size


## Stalks stay level while the hull tips, and turn to what it looks at.
func _stalk_turn(side: int) -> Basis:
	var near := (gaze.turn.x > 0.0) == (side == 0)
	var drift := gaze.time * TAU / STALK_TIMES[side]
	var idle := STALK_DRIFT * smoothstep(0.0, 1.0, gaze.calm)
	var yaw := gaze.turn.x * (NEAR_EYE if near else FAR_EYE) + idle * sin(drift)
	var lift := _keys[MoveTrack.Channel.HEAD_ROT].x
	var pitch := gaze.turn.y + lift + 0.6 * idle * sin(1.7 * drift + side)
	var level := Basis(Vector3.RIGHT, -trunk.basis.get_euler().x * 0.7)
	return level * Basis.from_euler(Vector3(pitch, yaw, 0.0) * deg_to_rad(1.0))


func _pose_parts(delta: float) -> void:
	var degree := deg_to_rad(1.0)
	skeleton.set_bone_pose(_carapace, trunk)
	# The hatch is only wedged on, so it lags behind every jolt of the body.
	var jolt := Vector3(-follow.push.z, 0.0, -follow.push.x) * 0.25
	var loose := _shell_lag.step(jolt.limit_length(5.0), 4.5, 0.25, maxf(delta, 0.0001))
	var knock := (_keys[MoveTrack.Channel.SHELL_ROT] + loose) * degree
	var seat := about(Vector3(0.0, 0.7, 0.0), Basis.from_euler(knock))
	seat.origin += _keys[MoveTrack.Channel.SHELL_POS] + Vector3.UP * _rocked_up(knock)
	skeleton.set_bone_pose(_hatch, trunk * seat)
	for side in 2:
		var eye_rest := skeleton.get_bone_rest(_eyes[side])
		var stare := Transform3D(_stalk_turn(side), Vector3.ZERO)
		skeleton.set_bone_pose(_eyes[side], trunk * eye_rest * stare)
	if dead:
		# The green goes out of the eyes.
		var gone := clampf(_keys[MoveTrack.Channel.FADE].x, 0.0, 1.0)
		_glow.albedo_color = EYE.lerp(TIP, gone)
	for side in 2:
		_solve_arm(side, trunk)
		var first := _arm_bones[side]
		var flat := _leg_plane(3)
		for k in 3:
			skeleton.set_bone_pose(first + k, _bone_place(k, flat))
		var grip := _keys[MoveTrack.Channel.GRIP][side] + 0.12
		var hinge := _bone_place(2, flat)
		var inward := Basis(Vector3.RIGHT, -grip * 0.7)
		skeleton.set_bone_pose(_fingers[side], hinge * Transform3D(inward, Vector3.ZERO))


## A loose lid tips over its rim: as one edge lifts the other stays on the shell,
## so the middle comes up. Turned about its middle it would dip into the legs.
static func _rocked_up(knock: Vector3) -> float:
	var tipped := sin(Vector2(knock.x, knock.z).length())
	return HATCH_RIM * (sqrt(tipped * tipped + RIM_ROUND * RIM_ROUND) - RIM_ROUND)


func _solve_arm(side: int, body: Transform3D) -> void:
	var arm := data.arms[side]
	var turn := _keys[MoveTrack.Channel.ARM_L_ROT + side] * deg_to_rad(1.0)
	var pull := _keys[MoveTrack.Channel.ARM_L_POS + side]
	# Claws ride the gait a little, each against the other.
	pull.y += follow.tilt.z * (0.25 if side == 0 else -0.25)
	var back := body.basis * (Basis.from_euler(turn) * arm.tip_axis)
	var tip := body * (arm.foot + pull)
	if built:
		var low := rig.ground_height(frame * tip) - rig.origin.y + 0.07
		tip.y = maxf(tip.y, low)
	LegIK.solve(_joints, 0, arm, body * arm.hip, tip, back, body.basis * arm.bend)


func _revive() -> void:
	_shell_lag.reset()
	_glow.albedo_color = EYE


func _make_body() -> void:
	var cast := SkinnedBlockout.new()
	_build_shell(cast)
	_build_hatch(cast)
	for i in data.legs.size():
		_build_leg(cast, i)
	for side in 2:
		_build_claw(cast, side)
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.62
	_dress(cast.build(skin))
	_add_eyes()


func _build_shell(cast: SkinnedBlockout) -> void:
	var centres := PackedVector3Array()
	var sizes := PackedVector2Array(
		[
			Vector2(0.3, 0.05),
			Vector2(0.52, 0.12),
			Vector2(0.66, 0.17),
			Vector2(0.67, 0.19),
			Vector2(0.56, 0.18),
			Vector2(0.4, 0.13),
			Vector2(0.24, 0.06),
		]
	)
	for i in sizes.size():
		centres.append(Vector3(0.0, 0.52, -0.52 + i * 0.17))
	cast.add_rod(centres, sizes, Vector3.RIGHT, _carapace, SHELL)
	# Teeth along the front edge, as on a real shore crab.
	for i in 5:
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * (0.3 + 0.08 * i), 0.53, -0.5 + 0.055 * i)
			cast.add_ball(at, Vector3(0.05, 0.045, 0.06), _carapace, SHELL_PALE)
	cast.add_ball(Vector3(0.0, 0.46, -0.5), Vector3(0.17, 0.1, 0.08), _carapace, SHELL_PALE)


## Narrower than the shell, so the knees rise beside it and not through it.
func _build_hatch(cast: SkinnedBlockout) -> void:
	var tilt := Transform3D(Basis.from_euler(Vector3(0.07, 0.05, -0.03)), Vector3(0.0, 0.75, 0.02))
	for i in 6:
		var wide := 1.1 - (0.3 if i == 4 else 0.05 * (i % 3))
		var shift := -0.14 if i == 4 else 0.015 * (i % 2)
		var at := Vector3(shift, 0.012 * (i % 2), -0.48 + 0.192 * i)
		cast.add_slab(
			tilt * Transform3D(Basis.IDENTITY, at), Vector3(wide, 0.09, 0.178), _hatch, PLANKS[i]
		)
	for x: float in [-0.4, 0.34]:
		var strap := tilt * Transform3D(Basis.IDENTITY, Vector3(x, 0.06, 0.0))
		cast.add_slab(strap, Vector3(0.1, 0.05, 1.18), _hatch, IRON)
	for x: float in [-0.555, 0.54]:
		var rim := tilt * Transform3D(Basis.IDENTITY, Vector3(x, 0.03, -0.09))
		cast.add_slab(rim, Vector3(0.07, 0.15, 0.95), _hatch, PLANKS[1].darkened(0.25))
	var front := tilt * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.03, -0.6))
	cast.add_slab(front, Vector3(1.14, 0.16, 0.07), _hatch, PLANKS[3].darkened(0.2))
	# Lifting ring.
	var ring := PackedVector3Array()
	var ring_sizes := PackedVector2Array()
	for i in 9:
		var angle := PI * i / 8.0
		ring.append(tilt * Vector3(-0.03 + cos(angle) * 0.11, 0.06 + sin(angle) * 0.1, 0.02))
		ring_sizes.append(Vector2(0.018, 0.018))
	cast.add_rod(ring, ring_sizes, Vector3.BACK, _hatch, IRON)
	for i in 13:
		var x := fposmod(i * 0.618, 1.0) * 0.3 + 0.18 - 0.05 * (i % 3)
		var z := fposmod(sin(i * 12.99) * 43.7, 1.0) * 0.4 + 0.02
		var size := 0.03 + 0.022 * fposmod(i * 0.71, 1.0)
		var at := tilt * Vector3(x, 0.055, z)
		cast.add_ball(at, Vector3(size, size * 0.9, size), _hatch, BARNACLE)


func _build_leg(cast: SkinnedBlockout, index: int) -> void:
	var leg := data.legs[index]
	var b := _first_bones[index]
	var hip := skeleton.get_bone_rest(b)
	var shin := skeleton.get_bone_rest(b + 1)
	var claw := skeleton.get_bone_rest(b + 2)
	var tip := claw * Vector3(0.0, leg.tip, 0.0)
	var centres := PackedVector3Array(
		[
			hip * Vector3(0.0, -0.08, 0.0),
			hip * Vector3(0.0, 0.05, 0.0),
			hip * Vector3(0.0, leg.upper * 0.45, 0.0),
			hip * Vector3(0.0, leg.upper * 0.88, 0.0),
			shin * Vector3(0.0, 0.04, 0.0),
			shin * Vector3(0.0, leg.middle * 0.3, 0.0),
			shin * Vector3(0.0, leg.middle * 0.72, 0.0),
			claw * Vector3(0.0, 0.0, 0.0),
			claw * Vector3(0.0, leg.tip * 0.25, 0.0),
			tip,
		]
	)
	var sizes := PackedVector2Array(
		[
			Vector2(0.075, 0.08),
			Vector2(0.075, 0.085),
			Vector2(0.075, 0.115),
			Vector2(0.06, 0.08),
			Vector2(0.06, 0.075),
			Vector2(0.06, 0.08),
			Vector2(0.05, 0.06),
			Vector2(0.036, 0.04),
			Vector2(0.042, 0.045),
			Vector2(0.006, 0.006),
		]
	)
	var bones := PackedInt32Array()
	for k: int in [0, 0, 0, 0, 0, 1, 1, 1, 2, 2]:
		bones.append(b + k)
		bones.append(b + mini(k + 1, 2))
	bones[1] = b
	var blends := PackedFloat32Array([0.0, 0.0, 0.0, 0.15, 0.8, 0.0, 0.0, 0.5, 0.0, 0.0])
	var joint := SHELL_PALE
	var colors := PackedColorArray(
		[SHELL, SHELL, SHELL, SHELL, joint, SHELL, SHELL, joint, TIP, SHELL_PALE]
	)
	cast.add_tube(centres, sizes, hip.basis.x, bones, blends, colors)


## The right claw is the crusher: a third bigger, and the one that slams.
func _build_claw(cast: SkinnedBlockout, side: int) -> void:
	var arm := data.arms[side]
	var big := 1.3 if side == 1 else 1.0
	var b := _arm_bones[side]
	var upper := skeleton.get_bone_rest(b)
	var fore := skeleton.get_bone_rest(b + 1)
	var palm := skeleton.get_bone_rest(b + 2)
	cast.add_rod(
		PackedVector3Array(
			[
				upper * Vector3(0.0, -0.06, 0.0),
				upper * Vector3(0.0, 0.12, 0.0),
				upper * Vector3(0.0, arm.upper, 0.0)
			]
		),
		PackedVector2Array([Vector2(0.09, 0.09), Vector2(0.1, 0.11), Vector2(0.085, 0.09)]),
		upper.basis.x,
		b,
		SHELL
	)
	cast.add_rod(
		PackedVector3Array(
			[
				fore * Vector3(0.0, -0.05, 0.0),
				fore * Vector3(0.0, arm.middle * 0.5, 0.0),
				fore * Vector3(0.0, arm.middle, 0.0)
			]
		),
		PackedVector2Array([Vector2(0.09, 0.09), Vector2(0.115, 0.12), Vector2(0.08, 0.08)]),
		fore.basis.x,
		b + 1,
		SHELL_PALE
	)
	# Palm with the fixed finger, then the moving finger on its own bone.
	var hand := PackedVector3Array()
	for y: float in [0.0, 0.08, 0.2, 0.3, 0.4, arm.tip]:
		hand.append(palm * Vector3(0.0, y, -0.03 - 0.12 * clampf(y - 0.2, 0.0, 0.3)))
	(
		cast
		. add_tube(
			hand,
			PackedVector2Array(
				[
					Vector2(0.06, 0.06) * big,
					Vector2(0.11, 0.14) * big,
					Vector2(0.125, 0.17) * big,
					Vector2(0.09, 0.11) * big,
					Vector2(0.055, 0.06) * big,
					Vector2(0.01, 0.012) * big,
				]
			),
			palm.basis.x,
			PackedInt32Array(
				[b + 2, b + 2, b + 2, b + 2, b + 2, b + 2, b + 2, b + 2, b + 2, b + 2, b + 2, b + 2]
			),
			PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
			PackedColorArray([SHELL_PALE, SHELL, SHELL, SHELL_PALE, TIP, TIP])
		)
	)
	cast.add_rod(
		PackedVector3Array(
			[
				palm * Vector3(0.0, 0.18, 0.08 * big),
				palm * Vector3(0.0, 0.3, 0.13 * big),
				palm * Vector3(0.0, 0.42, 0.11 * big),
				palm * Vector3(0.0, arm.tip - 0.01, 0.03 * big)
			]
		),
		PackedVector2Array(
			[
				Vector2(0.055, 0.05) * big,
				Vector2(0.05, 0.05) * big,
				Vector2(0.038, 0.035) * big,
				Vector2(0.008, 0.008) * big
			]
		),
		palm.basis.x,
		_fingers[side],
		TIP
	)


func _add_eyes() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = EYE
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cast := SkinnedBlockout.new()
	var stalks := SkinnedBlockout.new()
	var thin := PackedVector2Array([Vector2(0.04, 0.04), Vector2(0.03, 0.03)])
	for side in 2:
		var out := -1.0 if side == 0 else 1.0
		var ball := Vector3(out * 0.15, 0.66, -0.62)
		cast.add_ball(ball, Vector3(0.05, 0.055, 0.05), _eyes[side], EYE)
		var stalk := PackedVector3Array(
			[Vector3(out * 0.12, 0.52, -0.48), Vector3(out * 0.15, 0.64, -0.615)]
		)
		stalks.add_rod(stalk, thin, Vector3.RIGHT, _eyes[side], SHELL_PALE)
	var mesh := cast.build(glow)
	_glow = glow
	_dress_extra(mesh)
	_dress_extra(stalks.build(body_mesh.mesh.surface_get_material(0)))
