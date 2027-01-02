class_name HeroHips
extends RefCounted
## Where the hero's hips are and how they turn, and the chest over them.
##
## Every tick begin() clears what was asked for, whatever he is doing sets its own
## goals (goal, most, fastest, halflife, twist_goal), and advance() turns him toward
## them. A planted foot holds the hips back; the chest keeps to the aim meanwhile.

const SIDES: Array[int] = [HeroRig.LEFT, HeroRig.RIGHT]
const PLANTED := HeroFoot.Mode.PLANTED

var settings: LocomotionSettings
## The feet he stands on, left then right.
var feet: Array[HeroFoot] = []
## His place on the ground, the way he looks and the way his hips face.
var root := Vector3.ZERO
var look := 0.0
var yaw := 0.0
## How fast they turn, in radians a second.
var velocity := 0.0
## Yaw between chest and hips.
var twist := 0.0
## Way he goes, and whether he goes there backward.
var travel_yaw := 0.0
var backward := false
## Turn of the feet along a bent path.
var path_turn := 0.0
## How long he still turns slowly, as he comes out of a dodge.
var dodge_turn_left := 0.0

## Where the hips are turning to, and how quickly.
var goal := 0.0
var halflife := 0.1
var fastest := INF
## How far from under a planted foot they may turn.
var most := INF
## Where the chest turns to, against the hips.
var twist_goal := 0.0
## Half a turn takes a little longer than a glance aside, so the feet keep up.
var eases_far_turns := true


## Nothing of the last turn is left: he stands and looks this way.
func reset(at: Vector3, facing: float) -> void:
	backward = false
	root = at
	look = facing
	yaw = facing
	travel_yaw = facing
	velocity = 0.0
	dodge_turn_left = 0.0
	fastest = INF
	goal = facing
	twist = 0.0
	path_turn = 0.0


## Starts a tick with the goals of someone who stays as he is.
func begin(delta: float) -> void:
	goal = yaw
	most = INF
	fastest = _exit_turn_speed(delta)
	halflife = settings.hips_turn_halflife
	twist_goal = 0.0
	eases_far_turns = true


## The goals of a run along travel_yaw at this speed. With aims the chest keeps to the
## aim and the hips share the way to the travel; without, all of him follows it.
func follow_travel(aims: bool, speed: float) -> void:
	goal = travel_yaw
	most = settings.stance_turn_limit
	if aims:
		var travel := wrapf(travel_yaw - look, -PI, PI)
		backward = LocomotionMath.is_backward(
			travel, backward, settings.backward_enter, settings.backward_leave
		)
		var share := lerpf(
			settings.walk_hips_share, settings.run_hips_share, smoothstep(1.8, 4.0, speed)
		)
		goal = look + LocomotionMath.hips_offset(travel, backward, share, settings.twist_limit)
		twist_goal = wrapf(look - yaw, -PI, PI)
	else:
		backward = false
		# The hips may have to wait for a foot; the chest and head do not.
		lead_with_chest()


## The chest goes ahead of the hips to where they are turning.
func lead_with_chest() -> void:
	twist_goal = clampf(wrapf(goal - yaw, -PI, PI), -settings.chest_lead, settings.chest_lead)


## Turns him the whole way at once, chest and all.
func snap_to_goal() -> void:
	yaw = goal
	velocity = 0.0
	twist_goal = 0.0
	twist = 0.0


## Turns hips and chest on by one tick. runs is as in path_yaw().
func advance(delta: float, runs: bool) -> void:
	var toward := goal
	if is_finite(most):
		toward = _within_reach_of_feet(path_yaw(runs))
	var gap := wrapf(yaw - toward, -PI, PI)
	if absf(gap) > 2.8 and gap * velocity > 0.0:
		# Nearly opposite: keep turning the way the hips already go.
		gap -= signf(gap) * TAU
	if eases_far_turns:
		halflife *= 1.0 + 0.5 * smoothstep(1.2, 2.6, absf(gap))
	# Pulled toward a point only so far ahead, the spring never gets past fastest.
	var pull := fastest * halflife / LocomotionMath.LN2
	gap = clampf(gap, -pull, pull)
	var s := LocomotionMath.spring_decay(gap, velocity, halflife, delta)
	yaw = wrapf(yaw + float(s[0]) - gap, -PI, PI)
	velocity = s[1]
	twist_goal = clampf(twist_goal, -settings.twist_limit, settings.twist_limit)
	# The turn of the chest over the ground is the hips' and the spine's together.
	var turned := float(s[0]) - gap
	var chest := turned + LocomotionMath.damp(twist, twist_goal, 0.03, delta) - twist
	var most_chest := fastest * settings.dodge_chest_share * delta
	twist += clampf(chest, -most_chest, most_chest) - turned


## Heading the clip's feet are laid on: in a run they point some of the way along a
## path that was turned.
func path_yaw(runs: bool) -> float:
	return yaw + (path_turn if runs else 0.0)


func to_world(local: Vector3) -> Vector3:
	return root + Quaternion(Vector3.UP, yaw) * local


func to_local(world: Vector3) -> Vector3:
	return Quaternion(Vector3.UP, -yaw) * (world - root)


## The heading nearest to goal that wrings no planted foot under the hips. A dodge
## pushes off from feet that stay where they are, so the hips cannot come all the way
## round before he leaves the ground.
func _within_reach_of_feet(along: float) -> float:
	var turn := wrapf(goal - yaw, -PI, PI)
	for side in SIDES:
		if feet[side].mode == PLANTED:
			turn = feet[side].limit_hips_turn(along, turn, most)
	return yaw + turn


## Fastest the hips may turn right after a dodge. The limit loosens toward the end
## instead of dropping all at once in the middle of a turn.
func _exit_turn_speed(delta: float) -> float:
	dodge_turn_left = maxf(dodge_turn_left - delta, 0.0)
	var held := smoothstep(0.0, 0.3, dodge_turn_left / settings.dodge_exit_seconds)
	return settings.dodge_exit_turn_speed / held if held > 0.0 else INF
