class_name HeroBody
extends RefCounted
## Puts one pose together out of its parts: the blended clip pose, the twist to
## the aim, the lean, and legs that reach for where the feet are. Works in the
## frame of the hips: origin on the ground under the capsule, +Z along hips_yaw.

const SIDES: Array[int] = [HeroRig.LEFT, HeroRig.RIGHT]
## Spine, Chest and UpperChest: the bones between pelvis and shoulders.
const TRUNK := 3

var rig: HeroRig
var feet: Array[HeroFoot]
var settings: LocomotionSettings
## The finished pose.
var out: HeroRig.Pose
## Breathing on top of every pose.
var breathing: BreathLayer
## Extra sink of the hips asked for from outside, in metres.
var dip := 0.0
## How far each foot was out of the leg's reach (negative is within it).
var stretch: Array[float] = [0.0, 0.0]
## Planted feet the leg could not reach on this tick, and where it did reach.
var overstretched: Array[bool] = [false, false]
var reached: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

## Fastest the hips may come down in metres a second, all causes together.
var fall_speed := INF

## Radians the trunk bows forward on top of its clip, for a dodge.
var _bow := 0.0
var _hips_drop := 0.0
var _last_height := 0.0
var _drop_speed := 0.0
var _heel_up: Array[float] = [0.0, 0.0]
var _balls: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turns: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _trunk_rest := Quaternion.IDENTITY


func _init(of: HeroRig, with_feet: Array[HeroFoot], tuning: LocomotionSettings) -> void:
	rig = of
	feet = with_feet
	settings = tuning
	out = rig.new_pose()
	for i in TRUNK:
		_trunk_rest = _trunk_rest * rig.rests[rig.spine[i]]


func reset() -> void:
	dip = 0.0
	_bow = 0.0
	_hips_drop = 0.0
	_drop_speed = 0.0
	for side in SIDES:
		stretch[side] = 0.0
		overstretched[side] = false
		_heel_up[side] = 0.0


## Takes over what a dodge lays over its clip; null for none, and what is left fades.
func follow_dodge(dodge: HeroDodge, delta: float, falls_at_most: float) -> void:
	if dodge == null:
		dip = 0.0
		fall_speed = INF
		_bow = LocomotionMath.damp(_bow, 0.0, settings.rise_halflife, delta)
		return
	dip = DodgeAccent.dip(dodge)
	fall_speed = falls_at_most
	_bow = DodgeAccent.bow(dodge)


## Builds the pose for one tick. lean and carry are ground vectors in the world.
func pose(
	delta: float,
	shown: HeroRig.Pose,
	root: Vector3,
	hips_yaw: float,
	twist: float,
	lean: Vector3,
	carry: Vector3
) -> void:
	out.copy_from(shown)
	var to_hips := Quaternion(Vector3.UP, -hips_yaw)
	var tip := to_hips * lean
	var pitch := to_hips * LocomotionMath.flat(carry) * settings.carry_pitch
	out.hips += tip * settings.lean_shift + to_hips * carry
	_bend_trunk(shown, twist, tip, pitch + Vector3.BACK * _bow)
	if breathing != null:
		breathing.apply(out)
	_plant_legs(delta, root, hips_yaw)


## Turns the whole pose from the frame of the hips to the frame of the model.
func face(turn_by: float) -> void:
	var turn := Quaternion(Vector3.UP, turn_by)
	out.hips = turn * out.hips
	out.rotations[rig.hips] = turn * out.rotations[rig.hips]


## Yaw of the shoulders against the pelvis in a pose, in radians.
func chest_yaw(of: HeroRig.Pose) -> float:
	var hips := of.rotations[rig.hips]
	var chest := hips
	for i in TRUNK:
		chest = chest * of.rotations[rig.spine[i]]
	var rest := rig.rests[rig.hips]
	var ahead := hips * rest.inverse() * Vector3.BACK
	var turned := chest * (rest * _trunk_rest).inverse() * Vector3.BACK
	return wrapf(LocomotionMath.yaw_of(turned) - LocomotionMath.yaw_of(ahead), -PI, PI)


func _bend_trunk(shown: HeroRig.Pose, twist: float, tip: Vector3, pitch: Vector3) -> void:
	var swing := chest_yaw(shown)
	# The more the spine is wound up already, the less the stride may swing it.
	var room := 1.0 - settings.twist_calm * minf(absf(twist) / settings.twist_limit, 1.0)
	var wanted := LocomotionMath.soft_limit(twist + swing * room, settings.widest_twist)
	var extra := wanted - swing
	var old := shown.rotations[rig.hips]
	var bent := LocomotionMath.tilt(tip * settings.lean_shares[0] + pitch * 0.3) * old
	out.rotations[rig.hips] = bent
	for i in rig.spine.size():
		var bone := rig.spine[i]
		var share := settings.lean_shares[i + 1]
		old = old * shown.rotations[bone]
		var turned := (
			LocomotionMath.tilt((tip + pitch) * share)
			* Quaternion(Vector3.UP, extra * settings.twist_shares[i])
			* old
		)
		out.rotations[bone] = (bent.inverse() * turned).normalized()
		bent = turned


func _plant_legs(delta: float, root: Vector3, yaw: float) -> void:
	var to_hips := Quaternion(Vector3.UP, -yaw)
	var needed := 0.0
	for side in SIDES:
		var foot := feet[side]
		var leg := rig.legs[side]
		_turns[side] = Quaternion(Vector3.UP, wrapf(foot.yaw - yaw, -PI, PI))
		_balls[side] = to_hips * (foot.position - root)
		if foot.mode != HeroFoot.Mode.FREE or foot.until_landing < 0.04:
			var hip := out.hips + out.rotations[rig.hips] * leg.hip_offset
			var ankle := _balls[side] - _turns[side] * foot.foot * leg.ball
			if foot.mode == HeroFoot.Mode.STEP:
				# The hips are on their way down before the foot is.
				ankle.y -= foot.height * foot.step_progress
			needed = maxf(needed, _overreach(hip, ankle, leg.length() * settings.max_reach))
	_sink(minf(needed + dip, settings.max_hips_drop), delta)
	for side in SIDES:
		_place_leg(side, delta, yaw)


## Lowers the hips smoothly: down fast to take a load, back up slower.
func _sink(goal: float, delta: float) -> void:
	var halflife := settings.hips_drop_halflife
	if goal < _hips_drop:
		halflife = settings.hips_rise_halflife
	var y := 2.0 * LocomotionMath.LN2 / halflife
	var gap := _hips_drop - goal
	var j := _drop_speed + gap * y
	var e := exp(-y * delta)
	_hips_drop = goal + (gap + j * delta) * e
	_drop_speed = (_drop_speed - j * (y * delta)) * e
	if is_finite(fall_speed):
		var most := maxf(out.hips.y - (_last_height - fall_speed * delta), 0.0)
		_hips_drop = minf(_hips_drop, most)
	out.hips.y -= _hips_drop
	_last_height = out.hips.y


func _place_leg(side: int, delta: float, yaw: float) -> void:
	var foot := feet[side]
	var leg := rig.legs[side]
	var ball := _balls[side]
	var turn := _turns[side]
	var hip := out.hips + out.rotations[rig.hips] * leg.hip_offset
	var lift := 0.0
	if foot.mode == HeroFoot.Mode.PLANTED:
		lift = _heel_lift(hip, ball, turn, foot.foot, leg)
	var eased := LocomotionMath.damp(_heel_up[side], lift, 0.03, delta)
	_heel_up[side] = maxf(eased, minf(lift, _heel_up[side] + settings.heel_rate * delta))
	foot.heel_raised = _heel_up[side]
	var heel_up := turn * Quaternion(Vector3.RIGHT, _heel_up[side]) * foot.foot
	var line := ball - heel_up * leg.ball - hip
	var short := line.length() - leg.length() * settings.max_reach
	stretch[side] = short
	overstretched[side] = short > 0.003 and foot.mode == HeroFoot.Mode.PLANTED
	reached[side] = ball - line.normalized() * maxf(short, 0.0)
	# The knee looks partly after its foot, but less and less as foot and hips point opposite
	# ways: there "left" becomes "right" in one tick, and a full share flipped the knee over.
	var apart := wrapf(foot.yaw - yaw, -PI, PI)
	var knee_turn := apart * 0.4 * (1.0 - smoothstep(1.6, 3.0, absf(apart)))
	var toes := turn * foot.toes
	var thigh := out.rotations[leg.thigh]
	var shin := out.rotations[leg.shin]
	rig.solve_leg(
		out, side, ball - heel_up * leg.ball, heel_up, toes, settings.max_reach, knee_turn
	)
	# A loaded ankle folds only so far; the heel comes off the floor for the rest.
	for _i in 4:
		var over := rig.ankle_bend(out, side) - settings.ankle_limit
		if over < 0.005:
			break
		heel_up = Quaternion(turn * Vector3.RIGHT, over) * heel_up
		out.rotations[leg.thigh] = thigh
		out.rotations[leg.shin] = shin
		rig.solve_leg(
			out, side, ball - heel_up * leg.ball, heel_up, toes, settings.max_reach, knee_turn
		)


## How far the hip must come down before the leg reaches the ankle.
static func _overreach(hip: Vector3, ankle: Vector3, reach: float) -> float:
	var flat := LocomotionMath.flat(hip - ankle).length()
	return maxf(hip.y - ankle.y - sqrt(maxf(reach * reach - flat * flat, 0.0)), 0.0)


## Extra heel lift (radians about the ball) that lets a leg stretched out behind
## reach its planted foot. Zero when lifting the heel would not bring it nearer.
func _heel_lift(
	hip: Vector3, ball: Vector3, turn: Quaternion, foot: Quaternion, leg: HeroRig.Leg
) -> float:
	var reach := leg.length() * settings.max_reach
	var step := 0.1
	var last := hip.distance_to(ball - turn * foot * leg.ball)
	if last <= reach:
		return 0.0
	for i in 9:
		var raised := Quaternion(Vector3.RIGHT, (i + 1) * step) * foot
		var gap := hip.distance_to(ball - turn * raised * leg.ball)
		if gap <= reach:
			return (i + (last - reach) / (last - gap)) * step
		if gap >= last:
			return 0.0
		last = gap
	return 0.0
