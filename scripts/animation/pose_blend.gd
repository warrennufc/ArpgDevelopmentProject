class_name PoseBlend
extends RefCounted
## Blends into a new clip by inertialisation: the body switches to the new clip
## at once and the difference to where it was, with the speed it had, dies away
## like a damped spring. No cross-fade, so the reply to an input never waits.

## The blended pose: what the hero shows before leaning and foot planting.
var pose: HeroRig.Pose
var halflife := 0.1
## The same for the height and place of the hips.
var hips_halflife := 0.1
## Fastest the hips may come down, in metres a second.
var fall_speed := INF
## Extra speed toward the new pose, as a share of the difference per second.
var kick := 0.0

var _last: HeroRig.Pose
var _offsets := PackedVector3Array()
var _speeds := PackedVector3Array()
var _hips_offset := Vector3.ZERO
var _hips_speed := Vector3.ZERO
var _seconds_left := 0.0
## Seconds between the last two poses. A drawn frame can be far shorter than the one
## before it, and the old speed over the new time threw the arms about.
var _last_delta := 0.0


func _init(rig: HeroRig) -> void:
	pose = rig.new_pose()
	_last = rig.new_pose()
	_offsets.resize(rig.bones.size())
	_speeds.resize(rig.bones.size())


## Shows a pose at once, with nothing left to fade.
func reset(to: HeroRig.Pose) -> void:
	pose.copy_from(to)
	_last.copy_from(to)
	stop()


func stop() -> void:
	_seconds_left = 0.0


## Starts a blend: from is the new clip at the time of the pose now shown, and to
## is the new clip one tick later.
func start(from: HeroRig.Pose, to: HeroRig.Pose, delta: float) -> void:
	_seconds_left = maxf(halflife, hips_halflife) * 12.0
	var before := _last_delta if _last_delta > 0.0 else delta
	for i in _offsets.size():
		var shown := pose.rotations[i]
		var clip := from.rotations[i].inverse()
		var offset := LocomotionMath.rotation_vector(shown * clip)
		var old_turn := LocomotionMath.rotation_vector(shown * _last.rotations[i].inverse())
		var new_turn := LocomotionMath.rotation_vector(to.rotations[i] * clip)
		_offsets[i] = offset
		_speeds[i] = old_turn / before - new_turn / delta - offset * kick
	_hips_offset = pose.hips - from.hips
	_hips_speed = (pose.hips - _last.hips) / before - (to.hips - from.hips) / delta


## Moves on by one tick to the clip's new pose plus what is left of the offsets.
func advance(clip: HeroRig.Pose, delta: float) -> void:
	var swap := _last
	_last = pose
	_last_delta = delta
	pose = swap
	pose.copy_from(clip)
	if _seconds_left <= 0.0:
		return
	_seconds_left -= delta
	# The exact critically damped spring of LocomotionMath.spring_decay().
	var y := 2.0 * LocomotionMath.LN2 / halflife
	var e := exp(-y * delta)
	var j: Vector3
	for i in _offsets.size():
		j = _speeds[i] + _offsets[i] * y
		_offsets[i] = (_offsets[i] + j * delta) * e
		_speeds[i] = (_speeds[i] - j * (y * delta)) * e
		pose.rotations[i] = LocomotionMath.from_rotation_vector(_offsets[i]) * clip.rotations[i]
	y = 2.0 * LocomotionMath.LN2 / hips_halflife
	e = exp(-y * delta)
	j = _hips_speed + _hips_offset * y
	_hips_offset = (_hips_offset + j * delta) * e
	_hips_speed = (_hips_speed - j * (y * delta)) * e
	pose.hips += _hips_offset
	var too_low := _last.hips.y - fall_speed * delta - pose.hips.y
	if too_low > 0.0:
		pose.hips.y += too_low
		_hips_offset.y += too_low
