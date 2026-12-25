class_name HeroFoot
extends RefCounted
## One foot of the hero in the world. It is either planted (the ball of the foot
## does not move over the ground), free (it follows the clip, and whatever
## offset it had when it let go fades out), or stepping (it walks itself to a
## chosen spot). Every change of mode starts from where the foot is.

enum Mode { PLANTED, FREE, STEP }

const ZERO := Vector3.ZERO

var mode := Mode.PLANTED
## Ball of the foot in the world, and how fast it moves.
var position := ZERO
var velocity := ZERO
## Heading of the foot. Its roll, heel lift and toes are relative to this.
var yaw := 0.0
var foot := Quaternion.IDENTITY
var toes := Quaternion.IDENTITY
## Where the clip alone would put the ball, and its velocity.
var clip_position := ZERO
var clip_velocity := ZERO

var step_target := ZERO
var step_yaw := 0.0
var step_progress := 1.0
var step_duration := 0.3

var _offset := ZERO
var _offset_velocity := ZERO
var _yaw_offset := 0.0
var _yaw_velocity := 0.0
var _roll_offset := ZERO
var _roll_velocity := ZERO
var _toe_offset := ZERO
var _toe_velocity := ZERO
var _held_turn := 0.0
var _step_from := ZERO
var _step_velocity := ZERO
var _step_from_yaw := 0.0
var _step_height := 0.0


## Call when the clip under the foot changes suddenly: keeps the foot where it
## was and lets the difference fade. clip_foot and clip_toes are the new clip's.
func rebase(clip_foot: Quaternion, clip_toes: Quaternion) -> void:
	_roll_offset = LocomotionMath.rotation_vector(foot * clip_foot.inverse())
	_toe_offset = LocomotionMath.rotation_vector(toes * clip_toes.inverse())
	_roll_velocity = ZERO
	_toe_velocity = ZERO
	_offset = position - clip_position
	_offset_velocity = velocity - clip_velocity


func plant() -> void:
	mode = Mode.PLANTED
	_held_turn = 0.0
	_offset = Vector3(0.0, position.y - clip_position.y, 0.0)
	_offset_velocity = Vector3(0.0, _offset_velocity.y, 0.0)


## Puts the foot exactly where the clip has it, planted, with nothing to fade.
func jump_to_clip(clip_foot: Quaternion, clip_toes: Quaternion, body_yaw: float) -> void:
	position = clip_position
	velocity = ZERO
	clip_velocity = ZERO
	yaw = body_yaw
	foot = clip_foot
	toes = clip_toes
	rebase(clip_foot, clip_toes)
	plant()


func release(body_yaw: float) -> void:
	mode = Mode.FREE
	_offset = position - clip_position
	_offset_velocity = velocity - clip_velocity
	_yaw_offset = wrapf(yaw - body_yaw, -PI, PI)
	_yaw_velocity = 0.0


## Starts a step; step_target and step_yaw say where to, and may change on the way.
func step_to(duration: float, height: float) -> void:
	mode = Mode.STEP
	step_duration = duration
	step_progress = 0.0
	_step_from = position
	_step_velocity = velocity.limit_length(3.0)
	_step_from_yaw = yaw
	_step_height = height


## Moves the foot by one tick. body_yaw is the heading of the hips.
func advance(
	delta: float,
	body_yaw: float,
	clip_foot: Quaternion,
	clip_toes: Quaternion,
	halflife: float,
	twist_limit: float
) -> void:
	var before := position
	var just_planted := mode == Mode.PLANTED and _held_turn == 0.0
	_decay(delta, halflife)
	var lift := 0.0
	match mode:
		Mode.PLANTED:
			position.y = clip_position.y + _offset.y
			var turned := wrapf(yaw - body_yaw, -PI, PI)
			# A foot that landed further round than the limit keeps its angle.
			_held_turn = clampf(absf(turned), twist_limit, maxf(_held_turn, twist_limit))
			if just_planted:
				_held_turn = maxf(absf(turned), twist_limit)
			yaw = body_yaw + clampf(turned, -_held_turn, _held_turn)
		Mode.FREE:
			position = clip_position + _offset
			yaw = body_yaw + _yaw_offset
		Mode.STEP:
			step_progress = minf(step_progress + delta / step_duration, 1.0)
			lift = _advance_step()
	foot = LocomotionMath.from_rotation_vector(_roll_offset) * clip_foot
	toes = LocomotionMath.from_rotation_vector(_toe_offset) * clip_toes
	if lift != 0.0:
		# The heel leaves first and the toes trail.
		foot = Quaternion(Vector3.RIGHT, lift) * foot
		toes = Quaternion(Vector3.RIGHT, lift * 0.6) * toes
	velocity = (position - before) / delta if delta > 0.0 else ZERO


func is_stepping() -> bool:
	return mode == Mode.STEP and step_progress < 1.0


func _advance_step() -> float:
	var t := step_progress
	position = LocomotionMath.hermite(_step_from, _step_velocity, step_target, t, step_duration)
	# Up fast, down soft.
	var arc := sin(PI * pow(t, 0.8))
	position.y += _step_height * arc * arc
	var turn := wrapf(step_yaw - _step_from_yaw, -PI, PI)
	yaw = _step_from_yaw + turn * smoothstep(0.0, 1.0, t)
	var rise := clampf(_step_height * 6.0, 0.0, 0.5)
	if t >= 1.0:
		plant()
	return rise * sin(PI * t) * (1.0 - t)


func _decay(delta: float, halflife: float) -> void:
	var s := LocomotionMath.spring_decay(_offset, _offset_velocity, halflife, delta)
	_offset = s[0]
	_offset_velocity = s[1]
	s = LocomotionMath.spring_decay(_roll_offset, _roll_velocity, halflife, delta)
	_roll_offset = s[0]
	_roll_velocity = s[1]
	s = LocomotionMath.spring_decay(_toe_offset, _toe_velocity, halflife, delta)
	_toe_offset = s[0]
	_toe_velocity = s[1]
	s = LocomotionMath.spring_decay(_yaw_offset, _yaw_velocity, halflife, delta)
	_yaw_offset = s[0]
	_yaw_velocity = s[1]
