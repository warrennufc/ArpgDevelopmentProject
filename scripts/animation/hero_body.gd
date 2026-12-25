class_name HeroBody
extends RefCounted
## Puts one pose together out of its parts: the blended clip pose, the twist to
## the aim, the lean, and legs that reach for where the feet are. Works in the
## frame of the hips: origin on the ground under the capsule, +Z along hips_yaw.

const SIDES: Array[int] = [HeroRig.LEFT, HeroRig.RIGHT]

var rig: HeroRig
var feet: Array[HeroFoot]
var settings: LocomotionSettings
## The finished pose.
var out: HeroRig.Pose
## Extra sink of the hips asked for from outside, in metres.
var dip := 0.0
## How far each foot was out of the leg's reach (negative is within it).
var stretch: Array[float] = [0.0, 0.0]
## Planted feet the leg could not reach on this tick, and where it did reach.
var overstretched: Array[bool] = [false, false]
var reached: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

var _hips_drop := 0.0
var _ground: Array[float] = [0.0, 0.0]
var _heel_up: Array[float] = [0.0, 0.0]


func _init(of: HeroRig, with_feet: Array[HeroFoot], tuning: LocomotionSettings) -> void:
	rig = of
	feet = with_feet
	settings = tuning
	out = rig.new_pose()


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
	_bend_trunk(shown, twist, tip, pitch)
	_plant_legs(delta, root, hips_yaw)


## Turns the whole pose from the frame of the hips to the frame of the model.
func face(turn_by: float) -> void:
	var turn := Quaternion(Vector3.UP, turn_by)
	out.hips = turn * out.hips
	out.rotations[rig.hips] = turn * out.rotations[rig.hips]


func _bend_trunk(shown: HeroRig.Pose, twist: float, tip: Vector3, pitch: Vector3) -> void:
	var old := shown.rotations[rig.hips]
	var bent := LocomotionMath.tilt(tip * settings.lean_shares[0] + pitch * 0.3) * old
	out.rotations[rig.hips] = bent
	for i in rig.spine.size():
		var bone := rig.spine[i]
		var share := settings.lean_shares[i + 1]
		old = old * shown.rotations[bone]
		var turned := (
			LocomotionMath.tilt((tip + pitch) * share)
			* Quaternion(Vector3.UP, twist * settings.twist_shares[i])
			* old
		)
		out.rotations[bone] = (bent.inverse() * turned).normalized()
		bent = turned


func _plant_legs(delta: float, root: Vector3, yaw: float) -> void:
	var to_hips := Quaternion(Vector3.UP, -yaw)
	var balls: Array[Vector3] = []
	var turns: Array[Quaternion] = []
	var needed := 0.0
	for side in SIDES:
		var foot := feet[side]
		var leg := rig.legs[side]
		var turn := Quaternion(Vector3.UP, wrapf(foot.yaw - yaw, -PI, PI))
		var ball := to_hips * (foot.position - root)
		ball.y += _floor_fix(side, root.y, delta)
		balls.append(ball)
		turns.append(turn)
		if foot.mode != HeroFoot.Mode.FREE:
			var hip := out.hips + out.rotations[rig.hips] * leg.hip_offset
			var ankle := ball - turn * foot.foot * leg.ball
			needed = maxf(needed, _overreach(hip, ankle, leg.length() * settings.max_reach))
	needed = minf(needed + dip, settings.max_hips_drop)
	_hips_drop = LocomotionMath.damp(_hips_drop, needed, settings.hips_drop_halflife, delta)
	out.hips.y -= _hips_drop
	for side in SIDES:
		var foot := feet[side]
		var leg := rig.legs[side]
		var hip := out.hips + out.rotations[rig.hips] * leg.hip_offset
		var lift := 0.0
		if foot.mode == HeroFoot.Mode.PLANTED:
			lift = _heel_lift(hip, balls[side], turns[side], foot.foot, leg)
		var eased := LocomotionMath.damp(_heel_up[side], lift, 0.03, delta)
		_heel_up[side] = maxf(eased, minf(lift, _heel_up[side] + settings.heel_rate * delta))
		var heel_up := turns[side] * Quaternion(Vector3.RIGHT, _heel_up[side]) * foot.foot
		var line := balls[side] - heel_up * leg.ball - hip
		var short := line.length() - leg.length() * settings.max_reach
		stretch[side] = short
		overstretched[side] = short > 0.003 and foot.mode == HeroFoot.Mode.PLANTED
		reached[side] = balls[side] - line.normalized() * maxf(short, 0.0)
		reached[side].y = foot.position.y - root.y
		var knee_turn := wrapf(foot.yaw - yaw, -PI, PI) * 0.4
		rig.solve_leg(
			out,
			side,
			balls[side] - heel_up * leg.ball,
			heel_up,
			turns[side] * foot.toes,
			settings.max_reach,
			knee_turn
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


## Height correction that keeps heel, ball and toes on or above the floor, and
## brings a planted foot that hovers in the clip down onto it.
func _floor_fix(side: int, ground: float, delta: float) -> float:
	var foot := feet[side]
	var leg := rig.legs[side]
	var ball := foot.position.y - ground
	var ankle := ball - (foot.foot * leg.ball).y
	var lowest := minf(ankle + (foot.foot * leg.heel).y, ball + (foot.toes * leg.tip).y)
	lowest = minf(lowest, ball - leg.ball_height)
	var hover := 0.0
	if foot.mode == HeroFoot.Mode.PLANTED:
		hover = clampf(lowest, 0.0, 0.05)
	_ground[side] = LocomotionMath.damp(_ground[side], hover, 0.035, delta)
	return maxf(-_ground[side], -lowest)
