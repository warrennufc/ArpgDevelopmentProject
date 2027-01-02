class_name HeroFeet
extends RefCounted
## Both feet of the hero together: where they stand, when they step, and how they keep
## to the clip while he runs. HeroFoot moves each of them.
##
## A stop, the stance and a run are planned here. A dodge or a swing plans its own feet
## (HeroSkill.plan_foot) and may use follow_window() for it.

## A foot came down: side is 0 for left, 1 for right.
signal planted(side: int, at: Vector3)

const SIDES: Array[int] = [HeroRig.LEFT, HeroRig.RIGHT]
const PLANTED := HeroFoot.Mode.PLANTED


## What the feet must know of one tick; HeroAnimator fills it in before advance().
class Tick:
	## He walks or runs, in the loops of the mixer.
	var runs := false
	## The dodge or the swing he is in, if any. Without either he stands.
	var skill: HeroSkill
	## The clips' pose on this tick. When another clip took over on it (switched), also
	## that clip's pose one tick ago, and where the hips were then.
	var pose: HeroRig.Pose
	var old_pose: HeroRig.Pose
	var old_root := Vector3.ZERO
	var old_yaw := 0.0
	var switched := false
	## His body is somewhere else all at once: nothing may fade.
	var cut := false
	## Phase of the clips and how far it goes in this tick.
	var phase := 0.0
	var phase_step := 0.0
	var velocity := Vector3.ZERO
	var wish := Vector3.ZERO
	## Speed the choice of loops is at.
	var loop_speed := 0.0
	## How far each foot was out of the leg's reach (see HeroBody).
	var stretch: Array[float] = [0.0, 0.0]


var settings: LocomotionSettings
var hips: HeroHips
var feet: Array[HeroFoot] = []
var tick := Tick.new()

## Heading of the stance, and how long he has stood in it.
var stance_yaw := 0.0
var standing_time := 10.0
## How hard the braking foot took the load of a stop, and how long the knees still give.
var brake_load := 0.0
var brake_left := 0.0

var _rig: HeroRig
var _mixer: LoopMixer
var _clip_foot := HeroRig.FootPose.new()
## Where the balls of the feet are in the idle.
var _idle_balls: Array[Vector3] = []
## How far ahead of the hips each foot in the air points, for the turn that is
## still to come once it stands.
var _foot_lead: Array[float] = [0.0, 0.0]
var _foot_lead_speed: Array[float] = [0.0, 0.0]
var _turning := false
## Standing with the other foot in front than the idle has.
var _mirrored := false
var _brace: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Which way round a foot steps: 1 to the left, -1 to the right.
var _step_way: Array[float] = [0.0, 0.0]
## Foot that takes the load of a stop when it lands (-1: none).
var _brake_side := -1
## Where a braking capsule will come to rest, from where it is.
var _coast := Vector3.ZERO
var _skip_contact: Array[bool] = [false, false]


## idle is the pose he stands in.
func _init(rig: HeroRig, on: HeroHips, mixer: LoopMixer, idle: HeroRig.Pose) -> void:
	_rig = rig
	hips = on
	_mixer = mixer
	settings = on.settings
	feet = [HeroFoot.new(rig.legs[0], settings), HeroFoot.new(rig.legs[1], settings)]
	for side in SIDES:
		_idle_balls.append(LocomotionMath.flat(rig.foot_pose(idle, side, _clip_foot).ball))


## Puts both feet down under the hips, in the clips' own pose.
func reset(pose: HeroRig.Pose) -> void:
	stance_yaw = hips.look
	_foot_lead = [0.0, 0.0]
	_foot_lead_speed = [0.0, 0.0]
	standing_time = 10.0
	_turning = false
	_mirrored = false
	_brace = [Vector3.ZERO, Vector3.ZERO]
	drop_brake()
	_coast = Vector3.ZERO
	forgive_contacts()
	for side in SIDES:
		var clip := _rig.foot_pose(pose, side, _clip_foot)
		feet[side].reset(_home(side, hips.look), hips.look, clip)


## Sets the goals of the hips while he stands: between his feet, a little to the aim.
func aim_hips() -> void:
	var left := feet[0].yaw
	var mean := left + wrapf(feet[1].yaw - left, -PI, PI) * 0.5 - _splay()
	var left_over := wrapf(hips.look - mean, -PI, PI)
	hips.goal = mean + clampf(left_over * 0.3, -0.35, 0.35)
	hips.halflife = settings.hips_turn_halflife * 1.3
	hips.twist_goal = wrapf(hips.look - hips.yaw, -PI, PI)


## Moves both feet on by one tick; tick must be filled in.
func advance(delta: float) -> void:
	for side in SIDES:
		var foot := feet[side]
		_lead_foot(side, delta)
		var path_yaw := hips.path_yaw(tick.runs) + _foot_lead[side]
		var old_foot := Quaternion.IDENTITY
		var old_toes := Quaternion.IDENTITY
		if tick.switched:
			var old := _follow_clip(foot, side, tick.old_pose, tick.old_root, tick.old_yaw)
			old_foot = old.foot
			old_toes = old.toes
			foot.change_clip()
		var before := foot.clip_position
		var clip := _follow_clip(foot, side, tick.pose, hips.root, hips.yaw)
		var after := foot.clip_position
		foot.clip_velocity = (after - before) / delta
		if tick.switched:
			foot.clip_position = before
			foot.rebase(old_foot, old_toes, clip, delta)
			foot.clip_position = after
		if tick.runs:
			_plan_moving_foot(side, delta, path_yaw)
		elif tick.skill != null:
			tick.skill.plan_foot(side, self, path_yaw, delta)
		if tick.cut:
			foot.reset(foot.clip_position, hips.yaw, clip)
		if foot.mode == HeroFoot.Mode.STEP and foot.step_progress < 0.6:
			_aim_step(side, 1.0 - exp(-LocomotionMath.LN2 * delta / 0.02))
		# A foot that reappears after a blink comes down there, new to the ground.
		var was_planted := foot.mode == PLANTED and not tick.cut
		foot.advance(delta, path_yaw, clip, hips.root.y)
		if foot.mode == HeroFoot.Mode.FREE and foot.until_landing <= 0.0 and foot.height < 0.003:
			if tick.stretch[side] < 0.02:
				foot.plant()
			else:
				_skip_contact[side] = true
		if foot.mode == PLANTED and not was_planted:
			_land_brake(side)
			planted.emit(side, foot.position)
	if not tick.runs and tick.skill == null:
		_plan_standing_feet(delta)


## He comes to rest in the stance itself: no braking step to take.
func rest() -> void:
	standing_time = settings.settle_delay
	_turning = false
	_mirrored = false
	stance_yaw = hips.yaw
	_brace = [Vector3.ZERO, Vector3.ZERO]


## He is off to something else before the braking foot came down.
func drop_brake() -> void:
	_brake_side = -1
	brake_left = 0.0


## Every foot may come down again, also one that was in the air when it should not be.
func forgive_contacts() -> void:
	_skip_contact = [false, false]


## The leg is at full stretch: the foot lets go from where it really reaches.
func let_go(side: int, reached: Vector3, stands: bool, runs: bool) -> void:
	feet[side].position = Vector3(reached.x, feet[side].position.y, reached.z)
	if stands:
		_step(side, settings.catch_times.y * 1.5, settings.step_height * 0.6)
	else:
		feet[side].release(hips.path_yaw(runs) + _foot_lead[side])
		_skip_contact[side] = true


## True when a foot he stands on trails too far behind a push. The slide at the
## end of a run is over before that counts.
func is_left_behind(planar: Vector3) -> bool:
	if standing_time < settings.settle_delay:
		return false
	var ahead := planar.normalized()
	return SIDES.any(
		func(side: int) -> bool:
			var gap := (hips.root - feet[side].position).dot(ahead)
			return feet[side].mode == PLANTED and gap > settings.shove_reach
	)


## Works out how far a braking capsule still slides, so feet land where it stops.
func foresee_stop(planar: Vector3, accel: Vector3) -> void:
	var speed := planar.length()
	_coast = Vector3.ZERO
	if speed > 0.05:
		var braking := -accel.dot(planar) / speed
		if braking > 5.0:
			_coast = (planar * speed / (2.0 * braking)).limit_length(0.35)


## Comes to a halt: a foot in the air reaches ahead and takes the load, and the
## other follows into the stance.
func stop(momentum: Vector3) -> void:
	standing_time = 0.0
	_turning = false
	_mirrored = false
	stance_yaw = hips.yaw
	if absf(wrapf(hips.look - hips.yaw, -PI, PI)) > settings.step_angle:
		stance_yaw = hips.look
	_brace = [Vector3.ZERO, Vector3.ZERO]
	var speed := momentum.length()
	var ahead := momentum / speed if speed > 0.01 else Vector3.ZERO
	var first := _brake_foot(ahead)
	_brake_side = first
	brake_load = clampf(speed / 6.0, 0.0, 1.0)
	_mirror_for(first, ahead)
	_brace[first] = ahead * settings.brake_reach * brake_load
	if feet[first].mode == PLANTED:
		_land_brake(first)
	var wait := 0.0
	for side: int in [first, 1 - first]:
		if feet[side].mode != PLANTED:
			var gap := LocomotionMath.flat(_home(side, stance_yaw) - feet[side].position).length()
			var times := settings.catch_times
			var seconds := clampf(gap / 6.0, times.x, times.y) + wait
			_step(side, seconds, settings.catch_height.x + minf(gap, 1.0) * settings.catch_height.y)
			wait = 0.09


## The foot to brake with: one that already stands in front, or else the one in
## the air that is further ahead.
func _brake_foot(ahead: Vector3) -> int:
	var reach: Array[float] = [0.0, 0.0]
	for side in SIDES:
		reach[side] = (feet[side].position - hips.root).dot(ahead)
		if feet[side].mode != PLANTED:
			reach[side] += clampf(feet[side].velocity.dot(ahead) * 0.05, 0.0, 0.5)
	return HeroRig.LEFT if reach[0] >= reach[1] else HeroRig.RIGHT


## Swaps the places of the stance if the braking foot is not the one the idle has
## on that side; a step puts it right once the hero has settled.
func _mirror_for(first: int, ahead: Vector3) -> void:
	var along := LocomotionMath.direction_of(stance_yaw).dot(ahead)
	if absf(along) > 0.6:
		var front := HeroRig.LEFT if _idle_balls[0].z > _idle_balls[1].z else HeroRig.RIGHT
		_mirrored = (first == front) != (along > 0.0)


func _land_brake(side: int) -> void:
	if side == _brake_side:
		_brake_side = -1
		brake_left = settings.brake_time


## Idle: feet stay put while the chest turns, then step round one at a time.
func _plan_standing_feet(delta: float) -> void:
	standing_time += delta
	var off_aim := absf(wrapf(hips.look - stance_yaw, -PI, PI))
	if off_aim > (settings.step_angle * 0.4 if _turning else settings.turn_angle):
		_turning = true
		stance_yaw = hips.look
	if feet[0].is_stepping() or feet[1].is_stepping():
		return
	# Only between steps: a foot in the air must not find its place moved.
	if _mirrored and standing_time > settings.unmirror_delay:
		_mirrored = false
	if standing_time < settings.settle_delay:
		return
	var tight := 0.45 if _turning else 1.0
	var worst := -1
	var worst_error := 1.0
	for side in SIDES:
		var gap := LocomotionMath.flat(feet[side].position - _home(side, stance_yaw)).length()
		var turn := wrapf(stance_yaw + _splay() - feet[side].yaw, -PI, PI)
		var error := maxf(
			gap / (settings.step_distance * tight), absf(turn) / (settings.step_angle * tight)
		)
		# Turning opens with the foot on the side of the turn.
		if _turning and (turn > 0.0) == (side == HeroRig.LEFT):
			error *= 1.5 if error > 1.0 else 1.0
		if error > worst_error:
			worst = side
			worst_error = error
	if worst < 0:
		_turning = false
		return
	_brace[worst] = Vector3.ZERO
	var heading := _step_heading(worst)
	var reach := LocomotionMath.flat(feet[worst].position - _home(worst, heading)).length()
	var height := settings.step_height * clampf(0.5 + reach * 2.0, 0.6, 1.3)
	# A hero far off the aim hurries round.
	var hurry := remap(clampf(off_aim, 1.0, 2.5), 1.0, 2.5, 1.0, 0.65)
	_step(worst, settings.step_time * hurry, height)


func _step(side: int, seconds: float, height: float) -> void:
	_aim_step(side)
	feet[side].step_to(seconds, height, feet[1 - side].yaw)


## Points a step at its place in the stance; share eases it over from the last aim.
func _aim_step(side: int, share := 1.0) -> void:
	var heading := _step_heading(side)
	var foot := feet[side]
	foot.step_yaw += wrapf(heading + _splay() - foot.step_yaw, -PI, PI) * share
	foot.step_target = foot.step_target.lerp(_home(side, heading) + _brace[side] + _coast, share)


## Heading of the stance for a stepping foot, but never twisted too far from the
## other foot or from the hips, so a big turn takes several steps. Both feet go the
## way round that is shorter for the hips; each by itself could pick another one.
func _step_heading(side: int) -> float:
	var turn := wrapf(stance_yaw - hips.yaw, -PI, PI)
	if not feet[side].is_stepping() or absf(turn) < PI * 0.5:
		_step_way[side] = signf(turn)
	elif turn * _step_way[side] < 0.0:
		# Nearly opposite: finish the step the way round it was started.
		turn += _step_way[side] * TAU
	var other := wrapf(feet[1 - side].yaw - _splay() - hips.yaw, -PI, PI)
	turn = clampf(turn, other - settings.widest_step_turn, other + settings.widest_step_turn)
	# A leg turns much further outward than inward.
	var outward := settings.step_off_hips
	var inward := settings.step_inward
	if side == HeroRig.LEFT:
		return hips.yaw + clampf(turn, -inward, outward)
	return hips.yaw + clampf(turn, -outward, inward)


## Where a standing foot belongs: its place in the idle, under the capsule. The
## mirrored stance is the same the other way round and less deep.
func _home(side: int, heading: float) -> Vector3:
	var ball := _idle_balls[side]
	if _mirrored:
		ball = _idle_balls[1 - side] * Vector3(-1.0, 0.0, 0.6)
	return hips.root + Quaternion(Vector3.UP, heading) * ball


## Turn of both feet in the mirrored stance: the front foot points ahead there
## and the rear one out, each with the other's angle.
func _splay() -> float:
	return 0.7 if _mirrored else 0.0


## Points a foot in the air the way it will have to point in the middle of its next
## stance, as a runner does who puts his foot down already turned. It then has
## little left to pivot while he stands on it.
func _lead_foot(side: int, delta: float) -> void:
	var foot := feet[side]
	if not tick.runs or foot.mode == PLANTED:
		_foot_lead[side] = 0.0
		_foot_lead_speed[side] = 0.0
		return
	var seconds := foot.until_landing if is_finite(foot.until_landing) else 0.0
	seconds += _mixer.window(side).y * 0.5 * delta / maxf(tick.phase_step, 0.0001)
	var gap := wrapf(hips.yaw - hips.goal, -PI, PI)
	var left: float = LocomotionMath.spring_decay(gap, hips.velocity, hips.halflife, seconds)[0]
	var turn := clampf(left - gap, -hips.fastest * seconds, hips.fastest * seconds)
	# The legs come round against the hips in about the same time.
	var speed := maxf(tick.wish.length(), tick.loop_speed)
	var legs := _mixer.heading_to_come(side, speed, hips.goal - hips.travel_yaw)
	turn += legs * (1.0 - exp(-LocomotionMath.LN2 * seconds / hips.halflife))
	var now := _mixer.heading(side)
	var most := maxf(settings.foot_twist_limit, absf(now))
	var lead := clampf(now + turn, -most, most) - now
	lead = clampf(lead, -settings.most_foot_lead, settings.most_foot_lead)
	# Hardly while the sole is close to the floor: turning there scrapes the heel.
	var time := delta * smoothstep(0.0, settings.fast_clearance, foot.height)
	var s := LocomotionMath.spring_decay(
		_foot_lead[side] - lead, _foot_lead_speed[side], settings.foot_lead_halflife, time
	)
	_foot_lead[side] = lead + float(s[0])
	_foot_lead_speed[side] = s[1]


## Tells a foot where a clip pose has it, for a place and heading of the hips.
func _follow_clip(
	foot: HeroFoot, side: int, pose: HeroRig.Pose, root: Vector3, yaw: float
) -> HeroRig.FootPose:
	var clip := _rig.foot_pose(pose, side, _clip_foot)
	foot.clip_height = clip.ball.y - _rig.legs[side].ball_over_floor(clip.foot, clip.toes)
	var ball := _mixer.bend(clip.ball, side) if tick.runs else clip.ball
	foot.clip_position = root + Quaternion(Vector3.UP, yaw) * ball
	return clip


## Planted window of a foot in the blended loops, as (start, length). When the
## ground goes by faster than the leg can sweep, the stance shortens round its
## middle and the hero spends longer in the air, as a real sprinter does.
func _window(side: int, delta: float) -> Vector2:
	var window := _mixer.window(side)
	var sweep := tick.velocity.length() * window.y * delta / maxf(tick.phase_step, 0.0001)
	if sweep > settings.max_sweep:
		var kept := window.y * settings.max_sweep / sweep
		return Vector2(fposmod(window.x + (window.y - kept) * 0.5, 1.0), kept)
	return window


func _plan_moving_foot(side: int, delta: float, path_yaw: float) -> void:
	var window := _window(side, delta)
	var since := fposmod(tick.phase - window.x, 1.0)
	var until := (1.0 - since) * delta / maxf(tick.phase_step, 0.0001)
	follow_window(side, since < window.y, since / maxf(window.y, 0.001), until, path_yaw)


## Plants and releases a foot as the clip does, unless it had to let go early or
## comes too late. until is the time in seconds to the clip's next landing.
## dodge is the dodge the clip belongs to, if it is one.
func follow_window(
	side: int, down: bool, progress: float, until: float, path_yaw: float, dodge: HeroDodge = null
) -> void:
	var foot := feet[side]
	# A blink gathers on the spot: its feet stop dead like any others, and stand
	# wherever they come down until it vanishes.
	var stays := dodge != null and dodge.teleports()
	foot.lands_still = stays or dodge == null
	if not down or stays:
		_skip_contact[side] = false
	elif dodge != null and foot.mode != PLANTED and dodge.is_turning_in_flight(hips):
		_skip_contact[side] = true
	if foot.mode == PLANTED:
		var error := LocomotionMath.flat(foot.position - foot.clip_position).length()
		var wrung := foot.turned_from(hips.yaw) > settings.foot_let_go
		if not down or (not stays and (wrung or error > settings.max_lock_error)):
			_skip_contact[side] = down
			foot.release(path_yaw)
	elif foot.mode == HeroFoot.Mode.STEP:
		foot.release(path_yaw)
	var lands := down and not _skip_contact[side] and progress < settings.latest_landing
	foot.until_landing = 0.0 if lands else until
