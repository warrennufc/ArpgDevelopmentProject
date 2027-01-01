class_name HeroFoot
extends RefCounted
## One foot of the hero in the world. It is either planted (the ball of the foot
## does not move over the ground), free (it follows the clip, and whatever
## offset it had when it let go fades out), or stepping (it walks itself to a
## chosen spot). Every change of mode starts from where the foot is.
##
## Height is kept for the sole, not the ball: a planted sole rests on the floor
## whatever the angle of the foot, and one that travels stays clear of it.

enum Mode { PLANTED, FREE, STEP }

const ZERO := Vector3.ZERO

var settings: LocomotionSettings
var mode := Mode.PLANTED
## Ball of the foot in the world, and how fast it moves.
var position := ZERO
var velocity := ZERO
## Lowest point of the sole above the floor, in metres.
var height := 0.0
## Heading of the foot. Its roll, heel lift and toes are relative to this.
var yaw := 0.0
var foot := Quaternion.IDENTITY
var toes := Quaternion.IDENTITY
## Where the clip alone would put the ball and the sole, and the ball's velocity.
var clip_position := ZERO
var clip_velocity := ZERO
var clip_height := 0.0
## Seconds until a free foot has to be down: 0 lands it now, INF never.
var until_landing := INF
## False while the body flies too fast for a foot to stop dead, as in a dash.
var lands_still := true

## Extra heel lift the body gave the foot on the last tick, in radians.
var heel_raised := 0.0

var step_target := ZERO
var step_yaw := 0.0
var step_progress := 1.0
var step_duration := 0.3

var _leg: HeroRig.Leg
## Height the sole keeps while it travels, whatever the clip does.
var _clear := 0.0
var _offset := ZERO
var _offset_velocity := ZERO
var _yaw_offset := 0.0
var _yaw_velocity := 0.0
var _roll_offset := ZERO
var _roll_velocity := ZERO
var _toe_offset := ZERO
var _toe_velocity := ZERO
var _held_turn := 0.0
## Turn over the ground that a fading pose still gives a planted foot.
var _fading_turn := 0.0
## Where the foot itself points, on top of yaw.
var _own_turn := 0.0
## Where the clip had the foot a tick ago.
var _last_clip := ZERO
var _last_clip_height := 0.0
## How fast foot and toes turn, and the sole rises, on the last tick.
var _foot_speed := ZERO
var _toe_speed := ZERO
var _rise_speed := 0.0
var _step_from := ZERO
var _step_velocity := ZERO
var _step_from_rise := 0.0
var _step_from_yaw := 0.0
var _step_turn := 0.0
var _step_from_height := 0.0
var _step_height := 0.0
var _step_clear := 0.0


func _init(leg: HeroRig.Leg, tuning: LocomotionSettings) -> void:
	_leg = leg
	settings = tuning


## Puts the foot down at a spot in the clip's own pose, with nothing to fade.
func reset(at: Vector3, body_yaw: float, clip: HeroRig.FootPose) -> void:
	position = at
	clip_position = at
	_last_clip = at
	_last_clip_height = 0.0
	velocity = ZERO
	clip_velocity = ZERO
	height = 0.0
	yaw = body_yaw
	foot = clip.foot
	toes = clip.toes
	until_landing = INF
	step_progress = 1.0
	_yaw_offset = 0.0
	_yaw_velocity = 0.0
	_foot_speed = ZERO
	_toe_speed = ZERO
	_rise_speed = 0.0
	rebase(clip.foot, clip.toes, clip, 0.0)
	plant()


## Call when another clip takes over, while clip_position and clip_height still say
## where that clip had the foot a tick ago. A foot that a dodge lets go of on this
## very tick then sets off from where it stands.
func change_clip() -> void:
	_last_clip = clip_position
	_last_clip_height = clip_height


## Call when the clip under the foot changes suddenly: keeps the foot where it
## was, with the speed it had, and lets the difference fade. old_foot and old_toes
## are the new clip one tick ago.
func rebase(
	old_foot: Quaternion, old_toes: Quaternion, clip: HeroRig.FootPose, delta: float
) -> void:
	_roll_offset = LocomotionMath.rotation_vector(foot * old_foot.inverse())
	_toe_offset = LocomotionMath.rotation_vector(toes * old_toes.inverse())
	_roll_velocity = ZERO
	_toe_velocity = ZERO
	if delta > 0.0:
		_roll_velocity = _foot_speed - _turn_rate(old_foot, clip.foot, delta)
		_toe_velocity = _toe_speed - _turn_rate(old_toes, clip.toes, delta)
	_take_offset()


static func _turn_rate(from: Quaternion, to: Quaternion, delta: float) -> Vector3:
	return LocomotionMath.rotation_vector(to * from.inverse()) / delta


func plant() -> void:
	mode = Mode.PLANTED
	_held_turn = INF
	_fading_turn = 0.0
	_own_turn = _heading_of(foot, 0.0)
	velocity = ZERO


func release(body_yaw: float) -> void:
	mode = Mode.FREE
	_clear = minf(height, settings.clearance)
	_take_offset()
	if not lands_still:
		# A dash leaves the ground behind faster than a leg can trail after it: the
		# foot goes with the clip from this very tick.
		_offset = LocomotionMath.flat(position - _last_clip)
		_offset.y = height - _last_clip_height
		_offset_velocity = ZERO
	_yaw_offset = wrapf(yaw - body_yaw, -PI, PI)
	_yaw_velocity = 0.0


func _take_offset() -> void:
	_offset = LocomotionMath.flat(position - clip_position)
	_offset.y = height - clip_height
	_offset_velocity = LocomotionMath.flat(velocity - clip_velocity)


## Starts a step; step_target and step_yaw say where to, and may change on the way.
## about is the heading of the other foot: this one turns past that, never the long
## way round behind it, which no hip can follow.
func step_to(duration: float, lift: float, about: float) -> void:
	mode = Mode.STEP
	step_duration = duration
	step_progress = 0.0
	_step_from = position
	_step_velocity = LocomotionMath.flat(velocity).limit_length(10.0)
	# A foot that was on its way down turns round above the floor instead of dragging
	# along it; one that has only just landed does not carry on down at all.
	_step_from_rise = maxf(_rise_speed, -3.0 * height / duration)
	_step_from_yaw = yaw
	_step_turn = wrapf(step_yaw - about, -PI, PI) - wrapf(yaw - about, -PI, PI)
	_step_from_height = height
	_step_clear = lift
	# A foot that is up already need not go higher.
	_step_height = maxf(lift - height, 0.0)


## Moves the foot by one tick. body_yaw is the heading of the hips and ground the
## height of the floor under the hero.
func advance(delta: float, body_yaw: float, clip: HeroRig.FootPose, ground: float) -> void:
	var before := position
	var old_foot := foot
	var old_toes := toes
	var old_height := height
	var old_yaw := yaw
	_decay(delta, settings.foot_release_halflife)
	var lift := 0.0
	match mode:
		Mode.PLANTED:
			height = LocomotionMath.damp(height, 0.0, 0.012, delta)
		Mode.FREE:
			_fly(delta)
			yaw = body_yaw + _yaw_offset
		Mode.STEP:
			step_progress = minf(step_progress + delta / step_duration, 1.0)
			lift = _advance_step()
	foot = LocomotionMath.from_rotation_vector(_roll_offset) * clip.foot
	toes = LocomotionMath.from_rotation_vector(_toe_offset) * clip.toes
	if lift != 0.0:
		# The heel leaves first and the toes trail.
		foot = Quaternion(Vector3.RIGHT, lift) * foot
		toes = Quaternion(Vector3.RIGHT, lift * 0.6) * toes
	if mode == Mode.PLANTED:
		_keep_heading(old_foot)
		_roll_over(old_foot, old_toes, old_yaw)
		_pivot(delta, body_yaw, clip.foot)
	position.y = ground + height + _leg.ball_over_floor(foot, toes)
	_last_clip = clip_position
	_last_clip_height = clip_height
	if delta > 0.0:
		velocity = (position - before) / delta
		_rise_speed = (height - old_height) / delta
		_foot_speed = _turn_rate(old_foot, foot, delta)
		_toe_speed = _turn_rate(old_toes, toes, delta)


## Turns a planted foot on the spot once the hips are far enough round from it.
func _pivot(delta: float, body_yaw: float, clip_foot: Quaternion) -> void:
	_own_turn = _heading_of(foot, _own_turn)
	_fading_turn = _turn_over_ground(clip_foot, foot, _fading_turn)
	var turned := _turned(body_yaw)
	# A foot that landed a little further round than the limit keeps its angle.
	_held_turn = clampf(
		minf(absf(turned), _held_turn), settings.foot_twist_limit, settings.foot_hold_limit
	)
	var excess := turned - clampf(turned, -_held_turn, _held_turn)
	var most := settings.foot_pivot_speed * delta
	var from := yaw
	yaw = wrapf(yaw - clampf(excess, -most, most), -PI, PI)
	# It turns on the ball, or on the toes or the heel while those carry it.
	var ball_height := _leg.ball_over_floor(foot, toes) - _leg.ball_height
	var on_toes := (toes * _leg.tip).y < (foot * (_leg.heel - _leg.ball)).y
	# The leg may hold the heel up a little; it still carries him while it is the lower end.
	var held := Quaternion(Vector3.RIGHT, heel_raised) * foot
	var on_heel := not on_toes and (held * (_leg.heel - _leg.ball)).y < -_leg.ball_height
	if (
		(on_toes and ball_height > settings.pivot_on_toes_height)
		or (on_heel and ball_height > settings.pivot_on_heel_height)
	):
		_roll_over(foot, toes, from)


## Takes back any turn over the ground that the clip gives a planted foot, as when
## loops with different headings blend into each other.
func _keep_heading(old_foot: Quaternion) -> void:
	yaw -= _turn_over_ground(old_foot, foot, 0.0)


## How far round one foot points from another, seen from above, or otherwise if
## one of them stands too steeply to tell.
func _turn_over_ground(from: Quaternion, to: Quaternion, otherwise: float) -> float:
	var was := _heading_of(from, INF)
	var now := _heading_of(to, INF)
	return wrapf(now - was, -PI, PI) if maxf(was, now) < INF else otherwise


## Where a foot points in the hero's frame, seen from above: 0 is straight ahead.
func _heading_of(turned: Quaternion, otherwise: float) -> float:
	# Heel to ball, not ankle to ball: that one points straight down as the heel
	# comes up to push off, and the foot would turn over the ground unseen.
	var sole := _leg.ball - _leg.heel
	var along := LocomotionMath.flat(turned * sole)
	return LocomotionMath.yaw_of(along) if along.length() > sole.length() * 0.4 else otherwise


## Keeps the part of the sole that is on the floor in place while the foot rolls
## or turns: the heel as it strikes, then the ball, then the toes.
func _roll_over(old_foot: Quaternion, old_toes: Quaternion, old_yaw: float) -> void:
	var heel := _leg.heel - _leg.ball
	var low := -_leg.ball_height + 0.004
	var before := ZERO
	var after := ZERO
	if (toes * _leg.tip).y < low and (toes * _leg.tip).y <= (foot * heel).y:
		before = old_toes * _leg.tip
		after = toes * _leg.tip
	elif (foot * heel).y < low:
		before = old_foot * heel
		after = foot * heel
	var moved := Quaternion(Vector3.UP, old_yaw) * before - Quaternion(Vector3.UP, yaw) * after
	position += LocomotionMath.flat(moved)


## How far the hips have turned away from the foot, in radians.
func turned_from(body_yaw: float) -> float:
	return absf(_turned(body_yaw))


## The part of a turn of the hips that leaves this planted foot no further than
## most from under them. A foot already past that may stay, but gets no worse.
func limit_hips_turn(body_yaw: float, turn: float, most: float) -> float:
	var now := _turned(body_yaw)
	var limit := maxf(most, absf(now))
	return now - clampf(now - turn, -limit, limit)


## yaw alone misleads while an old pose still fades out of the foot: what counts is
## where the foot points. It is only wrung if that is off both from straight under
## the hips and from where the clip would point it.
func _turned(body_yaw: float) -> float:
	var from_hips := wrapf(yaw + _own_turn - body_yaw, -PI, PI)
	var from_clip := wrapf(yaw + _fading_turn - body_yaw, -PI, PI)
	return from_hips if absf(from_hips) < absf(from_clip) else from_clip


func is_stepping() -> bool:
	return mode == Mode.STEP and step_progress < 1.0


## A free foot follows the clip, but its sole leaves the floor at once, travels
## clear of it, and comes down only in time to land. The faster the foot goes, the
## higher it is carried and the steeper it goes up and down, so it never skims.
func _fly(delta: float) -> void:
	var from := position
	position = clip_position + _offset
	var speed := LocomotionMath.flat(position - from).length() / delta
	var carried := smoothstep(settings.clear_speeds.x, settings.clear_speeds.y, speed)
	# A dodge's own clip lifts the feet; more would bend the knee in a jolt.
	var clearance := lerpf(
		settings.clearance, settings.fast_clearance, carried * float(lands_still)
	)
	var rise := lerpf(settings.lift_speed, settings.fast_lift_speed, carried)
	var sink := lerpf(settings.landing_speed, settings.fast_landing_speed, carried)
	if not lands_still and height > settings.fast_clearance:
		sink = settings.landing_speed
	var wanted := maxf(clip_height + _offset.y, 0.0)
	if until_landing <= 0.0:
		_clear = 0.0
		height = clampf(height - sink * delta, 0.0, wanted)
		_brake_over_floor(from, 0.0, delta)
		return
	var goal := minf(clearance, sink * until_landing)
	_clear = clampf(goal, _clear - sink * 2.0 * delta, _clear + rise * delta)
	var gap := wanted - _clear
	# The higher of the two, rounded off where they cross.
	height = (wanted + _clear + sqrt(gap * gap + _clear * _clear * 0.2)) * 0.5
	_brake_over_floor(from, until_landing, delta)


## A foot that is late does not skid in: it slows down over the last stretch and
## comes down nearly straight. In a dodge that holds only for a foot the clip has
## on the ground already, as when he dodges in the middle of a stride.
func _brake_over_floor(from: Vector3, seconds: float, delta: float) -> void:
	if seconds > (0.2 if lands_still else 0.0):
		return
	var most := LocomotionMath.landing_pace(seconds, height, settings.landing_brake)
	if not lands_still:
		most = 0.1 + height * settings.dodge_landing_slope
	var move := LocomotionMath.flat(position - from)
	var kept := move.limit_length(most * delta)
	position += kept - move
	_offset += kept - move


func _advance_step() -> float:
	var t := step_progress
	# Over the ground it starts late and arrives early, so the sole never drags.
	var wait := 0.06 if _step_from_height < 0.01 else 0.0
	var share := 0.86 - wait
	var along := clampf((t - wait) / share, 0.0, 1.0)
	position = LocomotionMath.hermite(
		_step_from, _step_velocity, step_target, along, step_duration * share
	)
	var carried := _step_from_rise * step_duration * t * (1.0 - t) * (1.0 - t)
	height = LocomotionMath.step_height(t, _step_from_height, _step_clear)
	height = maxf(height + carried, 0.0)
	# The target may move past half a turn on the way; the foot keeps going round the
	# way it set off instead of flipping to the other.
	_step_turn += wrapf(step_yaw - _step_from_yaw - _step_turn, -PI, PI)
	yaw = _step_from_yaw + _step_turn * smoothstep(0.0, 1.0, along)
	var rise := clampf(_step_height * 6.0, 0.0, 0.5)
	if t >= 1.0:
		plant()
	return rise * sin(PI * t) * (1.0 - t)


func _decay(delta: float, halflife: float) -> void:
	# The exact critically damped spring of LocomotionMath.spring_decay().
	var y := 2.0 * LocomotionMath.LN2 / halflife
	var e := exp(-y * delta)
	var j := _offset_velocity + _offset * y
	_offset = (_offset + j * delta) * e
	_offset_velocity = (_offset_velocity - j * (y * delta)) * e
	j = _roll_velocity + _roll_offset * y
	_roll_offset = (_roll_offset + j * delta) * e
	_roll_velocity = (_roll_velocity - j * (y * delta)) * e
	j = _toe_velocity + _toe_offset * y
	_toe_offset = (_toe_offset + j * delta) * e
	_toe_velocity = (_toe_velocity - j * (y * delta)) * e
	var i := _yaw_velocity + _yaw_offset * y
	_yaw_offset = (_yaw_offset + i * delta) * e
	_yaw_velocity = (_yaw_velocity - i * (y * delta)) * e
