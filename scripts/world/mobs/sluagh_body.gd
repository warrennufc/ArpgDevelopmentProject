class_name SluaghBody
extends Node3D
## The Drowned Oarsman that an ordinary enemy looks like (spec 0007, "How it must read"):
## walks, chases, circles, winds up and strikes with the clips of its oar, and lies dead.
## Only the picture: every rule stays in [MeleeChaser] and [ChaserBrain].
##
## The chaser tells it about each tick ([method tick]); it poses once for every drawn
## frame, at the place between two ticks where the body is drawn. So its feet match the
## drawn ground at any frame rate, and a pack costs no more at 120 ticks than at 60.
##
## Loops share one phase, which runs on with the metres the body really covered. Standing,
## its feet stay where they are in the world and step after the body one at a time.
## PLACEHOLDER (#12): the body itself, for Art to replace.

enum { LEFT, RIGHT }

## Share of its length a leg stretches to: walking, and in a step of its own, where a
## knee that comes from nearly straight would snap.
const LONGEST_STRIDE := 0.995
const LONGEST_STEP := 0.975
## Metres its middle lies above the ground.
const OAR_LIES := 0.03
const SIDES: Array[int] = [LEFT, RIGHT]
## The model looks along +Z, a mob along -Z.
const ROUND := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3(0, 0, -1))
## Golden ratio: each new mob starts as far as can be from the phases of those before it.
const APART := 0.618034
## Farther than this in one frame it did not walk there, in metres.
const JUMP := 1.0
## Metres outside the picture at which one is no longer posed. Its shadow may still show.
const OUT_OF_SIGHT := 3.0
## Which way the limbs of a dead one lie, in the frame of the model standing up.
const LIMP: Dictionary = {
	"LeftUpperArm": Vector3(0.3, -1, -0.05),
	"LeftLowerArm": Vector3(0.05, -1, 0.15),
	"RightUpperArm": Vector3(-0.6, -0.8, -0.05),
	"RightLowerArm": Vector3(0.15, -1, 0.1),
	"LeftUpperLeg": Vector3(0.5, -1, 0.15),
	"LeftLowerLeg": Vector3(-0.45, -1, -0.15),
	"LeftFoot": Vector3(0.25, -0.5, 0.7),
	"RightUpperLeg": Vector3(-0.15, -1, 0.1),
	"RightLowerLeg": Vector3(0.1, -1, -0.15),
	"RightFoot": Vector3(-0.4, -0.5, 0.6),
}
const LIMP_HEAD := Vector3(0.2, 0.5, 0.25)
## How far its hands fall open once it is dead.
const DEAD_HANDS_OPEN := 0.55
## Metres its back lies higher than a flattened capsule's.
const BACK := 0.03
## How the bend of a hit is shared out, from the hips up. The head is left behind.
const ROCKS: Dictionary = {"Hips": 0.1, "Spine": 0.3, "Chest": 0.32, "UpperChest": 0.3}

static var _shared: SluaghKit
static var _count := 0
## The edges of the picture, asked for once a frame.
static var _edges: Array[Plane] = []
static var _edges_from := -1
## How many were posed in this frame and in the last one.
static var _posed := 0
static var _posed_before := 0

@export_group("Blends")
## Seconds after which half of the old pose has melted away, as a wind-up begins, as it
## walks out of a blow, and when a hit breaks off what it did.
@export var into_strike: float = 0.05
@export var out_of_strike: float = 0.1
@export var broken_off: float = 0.11
## The same for the shares of the loops.
@export var loops_halflife: float = 0.05
## Metres a second from which it walks with a whole stride.
@export var full_stride_from: float = 0.8

@export_group("Feet")
## Standing, a foot steps after the body once it is this many metres or degrees off.
@export var step_after: float = 0.14
@export var step_after_degrees: float = 28.0
## It doesn't wait for the other foot once it is this much farther off.
@export var late: float = 2.6
@export var step_seconds: float = 0.2
## Metres the foot is lifted.
@export var step_height: float = 0.08

## With more of them in the picture the clip alone moves their feet while they walk. They
## then slide a little in a turn, but nobody can look at so many feet.
@export var feet_held_up_to: int = 24

@export_group("Hits")
## Degrees a hit bends its trunk, and in a wind-up, which it doesn't break.
@export var rock_degrees: float = 30.0
@export var rock_degrees_in_windup: float = 19.0
## Share of it in the first drawn frame, and seconds to the whole.
@export var rock_at_once: float = 0.75
@export var rock_rise: float = 0.035
@export var rock_settle: float = 0.32

@export_group("Death")
## Seconds in which the limbs go limp.
@export var limp_seconds: float = 0.4
@export var dead_color := Color(0.1, 0.09, 0.11)


## Where one foot stands and how far that is from where the clip has it.
class Foot:
	var at := Vector3.ZERO
	var yaw := 0.0
	var off := Vector3.ZERO
	var off_yaw := 0.0
	## Share of the step it is taking; negative while it stands.
	var step := -1.0
	## It still stands where it stood before the body walked on.
	var held := false
	var from := Vector3.ZERO
	var from_yaw := 0.0
	var lift := 0.0


var _kit: SluaghKit
var _rig: MobRig
var _skeleton: Skeleton3D
var _oar := MeshInstance3D.new()
var _chaser: MeleeChaser

## Told by the ticks.
var _state := ChaserBrain.State.IDLE
var _striking := false
var _lands := false
var _strike_was := 0.0
var _strike_at := 0.0
## Seconds the new pose takes to halve the old one; 0 when nothing new began.
var _melt := 0.0

## Told by the drawn frames.
var _at := Transform3D.IDENTITY
var _fresh := true
var _phase := 0.0
var _idle_phase := 0.0
var _pace := 0.0
var _moving := 0.0
var _weights := PackedFloat32Array([0.0, 1.0, 0.0, 0.0])
var _feet: Array[Foot] = [Foot.new(), Foot.new()]
var _stood := true
## The feet were put in their places in the last frame; else the clip has them.
var _placed := false
## The loop it shows the most of.
var _most := 1
var _clip_pose: HeroRig.Pose
var _idle_pose: HeroRig.Pose
var _shown: HeroRig.Pose
var _blend: PoseBlend
var _blend_left := 0.0
var _home := HeroRig.FootPose.new()
var _here := HeroRig.FootPose.new()

var _rock_way := Vector3.ZERO
var _rock_degrees := 0.0
var _rock_age := INF

var _flipped := false
var _dead_for := -1.0
var _oar_from := Transform3D.IDENTITY
var _oar_to := Transform3D.IDENTITY


func _ready() -> void:
	_chaser = get_parent().get_parent() as MeleeChaser
	_skeleton = find_children("*", "Skeleton3D", true, false)[0]
	if _shared == null:
		_shared = SluaghKit.new(_skeleton)
		_shared.dark.albedo_color = dead_color
	_kit = _shared
	_rig = _kit.rig
	_clip_pose = _rig.new_pose()
	_idle_pose = _rig.new_pose()
	_shown = _rig.new_pose()
	_blend = PoseBlend.new(_rig)
	_count += 1
	_flipped = _count % 2 == 1
	_phase = fposmod(_count * APART, 1.0)
	_idle_phase = fposmod(_count * APART * APART, 1.0)
	_hold_oar()
	_close_hands(1.0)


## One tick of the chaser it belongs to. share runs from 0 to 1 through a wind-up.
func tick(delta: float, share: float) -> void:
	var state := _chaser.brain.state
	_strike_was = _strike_at
	if _lands:
		_lands = false
		_strike_at = _kit.contact
		if not _striking:
			_strike_was = _strike_at
			_switch(true, into_strike)
	elif state == ChaserBrain.State.WINDUP:
		_strike_at = share * _kit.contact
		if _state != ChaserBrain.State.WINDUP:
			_strike_was = _strike_at
			_switch(true, into_strike)
	elif _striking:
		_strike_at += delta
		if state == ChaserBrain.State.FLINCH and _state == ChaserBrain.State.WINDUP:
			_switch(false, broken_off)
		elif state == ChaserBrain.State.IDLE:
			_switch(false, out_of_strike)
		elif _strike_at >= _kit.strike[0].length or _chaser.walking() != Vector3.ZERO:
			# A hit in the recovery only bends it: the oar is on its way down anyway.
			_switch(false, out_of_strike)
	_state = state


## The blow comes down on this tick.
func land_blow() -> void:
	_lands = true


## Bends the trunk the way a blow pushes, from the next drawn frame on.
func rock(way: Vector3) -> void:
	if way == Vector3.ZERO:
		return
	_rock_way = way
	_rock_age = 0.0
	var firm := _chaser.brain.state == ChaserBrain.State.WINDUP
	_rock_degrees = rock_degrees_in_windup if firm else rock_degrees


func _switch(striking: bool, halflife: float) -> void:
	_striking = striking
	_melt = halflife


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	if _dead_for >= 0.0:
		_go_limp(delta)
		return
	var at := _chaser.global_transform
	if _chaser.is_physics_interpolated_and_enabled():
		at = _chaser.get_global_transform_interpolated()
	if not _in_picture(at.origin):
		_fresh = true
		return
	_posed += 1
	show_at(at, delta, Engine.get_physics_interpolation_fraction())


## Nobody sees the ones outside it, and a big fight has many.
func _in_picture(at: Vector3) -> bool:
	if _edges_from != Engine.get_process_frames():
		_edges_from = Engine.get_process_frames()
		_posed_before = _posed
		_posed = 0
		var camera := get_viewport().get_camera_3d()
		_edges = camera.get_frustum() if camera != null else ([] as Array[Plane])
	for edge in _edges:
		if edge.distance_to(at) > OUT_OF_SIGHT:
			return false
	return true


## Poses it for one drawn frame. at is where the chaser is drawn, fraction how far that
## is from the last tick but one to the last.
func show_at(at: Transform3D, delta: float, fraction: float) -> void:
	var went := LocomotionMath.flat(at.origin - _at.origin)
	var jumped := _fresh or went.length() > JUMP
	var standing := _striking or _chaser.walking() == Vector3.ZERO
	if standing and not _stood and not jumped:
		# What was last drawn is where they stand.
		_take_feet(_shown, _at)
	_walk(at, Vector3.ZERO if jumped else went, delta)
	_sample(lerpf(_strike_was, _strike_at, fraction))
	if jumped:
		_blend.reset(_clip_pose)
		_melt = 0.0
	elif _melt > 0.0:
		_blend.halflife = _melt
		_blend.hips_halflife = _melt
		_blend_left = _melt * 12.0
		_melt = 0.0
		_blend.start(_clip_pose, _clip_pose, delta)
	_blend.advance(_clip_pose, delta)
	_blend_left -= delta
	_shown.copy_from(_blend.pose)
	if _rock_age < rock_settle:
		_bend_trunk(at.basis * ROUND)
		_rock_age += delta
	if jumped:
		_take_feet(_clip_pose, at)
	elif (
		standing
		or _stood
		or _blend_left > 0.0
		or _rock_age < rock_settle
		or _is_off()
		or not _loop_fits(at)
	):
		if not standing and not _placed:
			_take_steps()
		_place_feet(at, delta, standing)
		_placed = true
	else:
		_placed = false
	_stood = standing
	_write(_shown)
	_at = at
	_fresh = false


## Goes limp from the pose it is in, lets go of the oar, and its eyes go out.
func die() -> void:
	if _dead_for >= 0.0:
		return
	_dead_for = 0.0
	for eye: MeshInstance3D in _skeleton.find_children("*Eye*", "MeshInstance3D", true, false):
		eye.material_override = _kit.dark
	_clip_pose.copy_from(_shown)
	_limp(_idle_pose)
	_drop_oar()


## Its part of lying dead. [BodyFall] flattens a capsule so that it looks like a body; this
## is one already, and is only flattened as it crumbles, or in a heap with no room to lie.
func lie(crumbled: float) -> void:
	var squashed := (get_parent() as Node3D).global_basis
	var turn := Basis(squashed.get_rotation_quaternion())
	if turn.y.y > 0.7 and squashed.y.length() < 0.9:
		basis = Basis.IDENTITY
		return
	var gone := 0.9 * crumbled
	var share := gone / (1.0 - BodyFall.FLAT * (1.0 - gone))
	var flat := squashed * turn.inverse()
	for i in 3:
		flat[i] = Basis.IDENTITY[i].lerp(flat[i], share)
	basis = squashed.inverse() * flat * turn
	position = squashed.inverse() * (Vector3.UP * BACK * clampf(1.0 - turn.y.y, 0.0, 1.0))


func _go_limp(delta: float) -> void:
	if _dead_for >= limp_seconds:
		set_process(false)
		return
	_dead_for += delta
	var share := clampf(_dead_for / limp_seconds, 0.0, 1.0)
	share *= share
	# Its legs and back give way no sooner than it topples, or it would stand up first.
	var late_share := share * share
	for i in _rig.bones.size():
		var arm := "Arm" in _rig.names[i] or "Hand" in _rig.names[i]
		_shown.rotations[i] = _clip_pose.rotations[i].slerp(
			_idle_pose.rotations[i], share if arm else late_share
		)
	_shown.hips = _clip_pose.hips.lerp(_idle_pose.hips, late_share)
	_write(_shown)
	_close_hands(1.0 - DEAD_HANDS_OPEN * share)
	_oar.global_transform = _oar_from.interpolate_with(_oar_to, share)


## How much of each loop to show for the way it walks, and how far along they are.
func _walk(at: Transform3D, went: Vector3, delta: float) -> void:
	var walking := _chaser.walking()
	var speed := walking.length()
	var along := 0.0
	if speed > 0.0:
		along = clampf(went.dot(walking / speed), 0.0, speed * delta * 1.5)
		_share_out(
			at.basis.inverse() * walking, speed, exp(-LocomotionMath.LN2 * delta / loops_halflife)
		)
	_pace = along / delta
	_moving = LocomotionMath.damp(
		_moving, clampf(speed / full_stride_from, 0.0, 1.0), loops_halflife, delta
	)
	var stride := Vector2.ZERO
	for i in _weights.size():
		stride += _kit.strides[i] * _weights[i]
	_phase = fposmod(_phase + along / maxf(stride.length() * _moving, 0.4), 1.0)
	_idle_phase = fposmod(_idle_phase + delta / _kit.idle[0].length, 1.0)


## Moves the shares of the loops toward what a velocity in its own frame asks for. Behind
## it there is no loop: it never walks that way for more than a moment.
func _share_out(walking: Vector3, speed: float, keep: float) -> void:
	var aside := clampf(atan2(walking.x, -walking.z) / (PI / 2.0), -1.0, 1.0)
	var walk := _kit.loops[0].native_speed
	var fast := clampf(inverse_lerp(walk, _kit.loops[1].native_speed, speed), 0.0, 1.0)
	var ahead := 1.0 - absf(aside)
	var goal := PackedFloat32Array(
		[ahead * (1.0 - fast), ahead * fast, maxf(aside, 0.0), maxf(-aside, 0.0)]
	)
	for i in goal.size():
		_weights[i] = lerpf(goal[i], _weights[i], keep)
		if _weights[i] > _weights[_most]:
			_most = i


func _sample(strike_at: float) -> void:
	if _striking:
		_rig.sample(_clip_pose, _kit.strike, [1.0], minf(strike_at / _kit.strike[0].length, 1.0))
		return
	if _moving > 0.01:
		_rig.sample(_clip_pose, _kit.loops, _weights, _phase)
	if _moving >= 0.99:
		return
	_rig.sample(_idle_pose, _kit.idle, [1.0], _idle_phase)
	if _moving <= 0.01:
		_clip_pose.copy_from(_idle_pose)
		return
	for i in _rig.bones.size():
		_clip_pose.rotations[i] = _idle_pose.rotations[i].slerp(_clip_pose.rotations[i], _moving)
	_clip_pose.hips = _idle_pose.hips.lerp(_clip_pose.hips, _moving)


## Leans the spine away from a blow, more the higher up. The feet stay.
func _bend_trunk(body: Basis) -> void:
	var share := lerpf(rock_at_once, 1.0, minf(_rock_age / rock_rise, 1.0))
	if _rock_age > rock_rise:
		share = pow(1.0 - (_rock_age - rock_rise) / (rock_settle - rock_rise), 2.0)
	var trunk := Quaternion.IDENTITY
	for bone: String in ROCKS:
		trunk *= _shown.rotations[_rig.names.find(bone)]
	# Bent low over its oar it still goes the whole way, and not just round itself.
	var axis := (trunk * Vector3.UP).cross(body.inverse() * _rock_way)
	if axis.length() < 0.2:
		axis = body.inverse() * Vector3.UP.cross(_rock_way)
	axis = axis.normalized()
	var turn := Quaternion.IDENTITY
	for bone: String in ROCKS:
		var i := _rig.names.find(bone)
		var bend := Quaternion(axis, deg_to_rad(_rock_degrees * ROCKS[bone] * share))
		# The turn is about an axis of the body, the bone's own is inside its parent's.
		var was := turn
		turn = turn * _shown.rotations[i]
		_shown.rotations[i] = was.inverse() * bend * turn
		turn = bend * turn


## Keeps a standing foot where it stands in the world, and steps it after the body.
func _place_feet(at: Transform3D, delta: float, standing: bool) -> void:
	var body := Transform3D(at.basis * ROUND, at.origin)
	for side in SIDES:
		var foot := _feet[side]
		_rig.foot_pose(_clip_pose, side, _home)
		var home := LocomotionMath.flat(body * _home.ball)
		var yaw := _sole_yaw(body.basis, _home, side)
		if standing:
			_stand_or_step(side, home, yaw, delta)
		else:
			_walk_on(side, home, yaw, delta)
		if foot.step >= 0.0:
			foot.lift = step_height * sin(PI * foot.step)
		else:
			foot.lift = LocomotionMath.damp(foot.lift, 0.0, 0.03, delta)
		_reach(side, body)


## One loop alone, the way it was made to go, leaves every foot where it lands. Anything in
## between, as in a turn from chasing to circling, would let them slide.
func _loop_fits(at: Transform3D) -> bool:
	if _posed_before > feet_held_up_to:
		return true
	if _weights[_most] < 0.97 or _moving < 0.95:
		return false
	var way := at.basis.inverse() * _chaser.walking()
	var loop := _kit.strides[_most]
	var off := Vector2(way.x, -way.z).angle_to(loop)
	return absf(off) < 0.05 and at.basis.z.dot(_at.basis.z) > 0.99998


func _is_off() -> bool:
	for foot in _feet:
		if foot.off.length_squared() > 0.00001 or absf(foot.off_yaw) > 0.02 or foot.lift > 0.002:
			return true
	return false


## The places of the feet in a drawn pose become where they stand.
func _take_feet(pose: HeroRig.Pose, at: Transform3D) -> void:
	var body := Transform3D(at.basis * ROUND, at.origin)
	for side in SIDES:
		var foot := _feet[side]
		_rig.foot_pose(pose, side, _here)
		foot.at = LocomotionMath.flat(body * _here.ball)
		foot.yaw = _sole_yaw(body.basis, _here, side)
		foot.step = -1.0
		foot.held = true
		if _here.ball.y > _rig.legs[side].ball_height + 0.04:
			# Caught in the air, it goes on to where it belongs.
			_begin_step(foot)


## Takes the feet over from the clip in the middle of a walk.
func _take_steps() -> void:
	for side in SIDES:
		var foot := _feet[side]
		foot.held = false
		foot.off = Vector3.ZERO
		foot.off_yaw = 0.0


func _begin_step(foot: Foot) -> void:
	foot.step = 0.0
	foot.from = foot.at
	foot.from_yaw = foot.yaw


func _stand_or_step(side: int, home: Vector3, yaw: float, delta: float) -> void:
	var foot := _feet[side]
	if foot.step >= 0.0:
		foot.step = minf(foot.step + delta / step_seconds, 1.0)
		var share := smoothstep(0.0, 1.0, foot.step)
		foot.at = foot.from.lerp(home, share)
		foot.yaw = foot.from_yaw + angle_difference(foot.from_yaw, yaw) * share
		if foot.step >= 1.0:
			foot.step = -1.0
	elif _striking and not _kit.strike[0].is_planted(side, _strike_share()):
		# The clip takes this step itself, from where the foot stood.
		if foot.held:
			foot.off = foot.at - home
			foot.off_yaw = angle_difference(yaw, foot.yaw)
			foot.held = false
		_catch_up(foot, _kit.strike[0], side, _strike_share(), delta)
		foot.at = home + foot.off
		foot.yaw = yaw + foot.off_yaw
		return
	foot.held = true
	foot.off = foot.at - home
	foot.off_yaw = angle_difference(yaw, foot.yaw)
	if foot.step >= 0.0:
		return
	var off := maxf(
		foot.off.length() / step_after, absf(foot.off_yaw) / deg_to_rad(step_after_degrees)
	)
	if off > (1.0 if _feet[1 - side].step < 0.0 else late):
		_begin_step(foot)


## Walking, the clip moves the feet through the air, but one that stands on the ground
## stays there whatever the loops between them make of it. What it is off then is gone when
## it lands next.
func _walk_on(side: int, home: Vector3, yaw: float, delta: float) -> void:
	var foot := _feet[side]
	foot.step = -1.0
	var loop := _kit.loops[_most]
	if foot.held:
		foot.off = (foot.at - home).limit_length(step_after * late)
		foot.off_yaw = angle_difference(yaw, foot.yaw)
	foot.held = loop.is_planted(side, _phase)
	if not foot.held:
		_catch_up(foot, loop, side, _phase, delta)
	foot.at = home + foot.off
	foot.yaw = yaw + foot.off_yaw


## Loses a part of what a foot in the air is off, so that nothing is left when it lands.
func _catch_up(foot: Foot, clip: ClipLibrary.Clip, side: int, phase: float, delta: float) -> void:
	var left := clip.until_landing(side, phase)
	if left == INF:
		left = fposmod(clip.window(side).x - phase, 1.0)
	var keep := 1.0 - clampf(delta / maxf(left * clip.length, 0.001), 0.0, 1.0)
	foot.off *= keep
	foot.off_yaw *= keep


func _strike_share() -> float:
	return minf(_strike_at / _kit.strike[0].length, 1.0)


## Bends a leg so that its foot is where it should be.
func _reach(side: int, body: Transform3D) -> void:
	var foot := _feet[side]
	var here := _home
	if _blend_left > 0.0:
		# The clip's own foot is not yet where the melting pose has it.
		here = _here
		_rig.foot_pose(_blend.pose, side, _here)
	var shown := body * here.ball
	var wanted := Vector3(foot.at.x, shown.y + foot.lift, foot.at.z)
	var turn := angle_difference(_sole_yaw(body.basis, here, side), foot.yaw)
	var close := wanted.distance_squared_to(shown) < 0.000004 and absf(turn) < 0.01
	if close and _rock_age >= rock_settle:
		return
	var most := LONGEST_STRIDE if _chaser.walking() != Vector3.ZERO else LONGEST_STEP
	var round := Quaternion(Vector3.UP, turn)
	var sole := round * here.foot
	var ankle := body.affine_inverse() * wanted - sole * _rig.legs[side].ball
	_rig.solve_leg(_shown, side, ankle, sole, round * here.toes, most, 0.0)


## The way a foot points, seen from above. Told by the line across it, which stays level
## when its toes point down.
func _sole_yaw(body: Basis, foot: HeroRig.FootPose, side: int) -> float:
	return LocomotionMath.yaw_of((body * (foot.foot * _rig.across[side])).cross(Vector3.UP))


## Its fingers round the oar: 1 for its grip, 0 for the flat hand of the bare model.
func _close_hands(grip: float) -> void:
	for bone: String in _kit.fists:
		var i := _skeleton.find_bone(bone)
		var open := _skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(i, open.slerp(_kit.fists[bone], grip))


func _hold_oar() -> void:
	_oar.name = "Oar"
	_oar.mesh = _kit.oar
	_oar.transform = _kit.grip
	var hand := BoneAttachment3D.new()
	hand.bone_name = "RightHand"
	_skeleton.add_child(hand)
	hand.add_child(_oar)


## Out of its hand, to lie flat on the ground beneath.
func _drop_oar() -> void:
	_oar.top_level = true
	_oar.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_oar_from = _oar.global_transform
	var middle := _oar_from * _oar.mesh.get_aabb().get_center()
	var ground := Vector3(middle.x, _chaser.global_position.y, middle.z)
	var up := Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(
		ground + Vector3.UP, ground + Vector3.DOWN * BodyFall.DEEPEST, MeleeChaser.WALLS
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		ground = hit["position"]
		up = hit["normal"]
	# Its blade is flat: it comes to lie on it, the long way as it pointed.
	var along := _oar_from.basis.y.slide(up)
	if along.length() < 0.1:
		along = (-_chaser.global_basis.z).slide(up)
	along = along.normalized()
	_oar_to.basis = Basis(along.cross(up), along, up)
	_oar_to.origin = ground + up * OAR_LIES - _oar_to.basis * _oar.mesh.get_aabb().get_center()


## Everything hangs the way it lies on the ground. Every other one lies the other way round.
func _limp(pose: HeroRig.Pose) -> void:
	pose.rotations.assign(_rig.rests)
	pose.hips = _rig.new_pose().hips
	var turns: Dictionary = {}
	var sides := Vector3(-1, 1, 1) if _flipped else Vector3.ONE
	for i in _rig.bones.size():
		var bone := _rig.names[i]
		var parent := _skeleton.get_bone_name(_skeleton.get_bone_parent(_rig.bones[i]))
		var under: Quaternion = turns.get(parent, Quaternion.IDENTITY)
		var like := bone
		if _flipped:
			like = (
				bone.replace("Left", "Right") if "Left" in bone else bone.replace("Right", "Left")
			)
		if LIMP.has(like):
			var now := under * pose.rotations[i]
			var swing := Quaternion(
				now * Vector3.UP, ((LIMP[like] as Vector3) * sides).normalized()
			)
			pose.rotations[i] = under.inverse() * swing * now
		elif bone == "Head":
			pose.rotations[i] *= Quaternion.from_euler(
				LIMP_HEAD * (Vector3.ONE if not _flipped else Vector3(1, -1, -1))
			)
		turns[bone] = under * pose.rotations[i]


func _write(pose: HeroRig.Pose) -> void:
	for i in _rig.bones.size():
		_skeleton.set_bone_pose_rotation(_rig.bones[i], pose.rotations[i])
	_skeleton.set_bone_pose_position(_rig.bones[_rig.hips], pose.hips)
