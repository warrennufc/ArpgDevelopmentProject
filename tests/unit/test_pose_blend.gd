extends "res://tests/test_case.gd"
## QA: every change of move on the hero (run, stop, turn, dodge) goes through
## [PoseBlend]. It has to start from exactly what the hero shows, at the speed he
## shows it, then land on the new clip. Anything else is a pop or a late reply.

const CLIPS := "res://assets/animation/hero_locomotion.glb"
const SETTINGS := "res://data/animation/hero_locomotion.tres"

const TICK := 1.0 / 120.0
const HALFLIFE := 0.08
## How fast the blend's damped spring pulls, as in LocomotionMath.
const PULL := 2.0 * LocomotionMath.LN2 / HALFLIFE

var _body: Node3D
var _rig: HeroRig
var _blend: PoseBlend


func before_each() -> void:
	_body = ClipLibrary.load_scene(CLIPS)
	_rig = HeroRig.new(_body.find_children("*", "Skeleton3D", true, false)[0])
	_blend = PoseBlend.new(_rig)
	_blend.halflife = HALFLIFE
	_blend.hips_halflife = HALFLIFE


func after_each() -> void:
	_body.free()


func test_a_blend_starts_from_what_is_shown_and_does_not_pop() -> void:
	# Standing still in one pose, then another clip begins. A spring that starts at
	# rest covers about 1% of the way in its first tick; a cut covers all of it.
	var from := _turned(0.0)
	var to := _turned(1.0)
	_blend.reset(from)
	_blend.start(to, to, TICK)
	_blend.advance(to, TICK)
	for i in _rig.bones.size():
		var moved := _angle(_blend.pose, from, i)
		var way := _angle(to, from, i)
		assert_true(moved > 0.0 and moved < way * 0.02, "%s: %.4f" % [_rig.names[i], moved / way])
	assert_true((_blend.pose.hips - from.hips).length() < (to.hips - from.hips).length() * 0.02)


func test_a_moving_body_keeps_its_speed_into_the_new_clip() -> void:
	# Every joint is turning when the clip changes to one that holds still right
	# here. It must coast to a halt, not stop dead.
	var speed := 4.0
	for tick in 4:
		_show(_turned(speed * TICK * tick))
	var held := _turned(speed * TICK * 3)
	var hips_step := (_blend.pose.hips - _blend._last.hips).length()
	_blend.start(held, held, TICK)
	_blend.advance(held, TICK)
	var kept := exp(-PULL * TICK)
	for i in _rig.bones.size():
		var step := _angle(_blend.pose, held, i)
		assert_almost_eq(step, speed * TICK * _share(i) * kept, 0.0005, _rig.names[i])
	assert_almost_eq((_blend.pose.hips - held.hips).length(), hips_step * kept, 0.0005, "hips")


func test_a_clip_moving_just_like_the_body_takes_over_unseen() -> void:
	# The new clip carries on the turn he is already in. Nothing is left to blend,
	# so he must follow the clip, not run ahead of it at twice the speed.
	var step := 4.0 * TICK
	for tick in 4:
		_show(_turned(step * tick))
	_blend.start(_turned(step * 3), _turned(step * 4), TICK)
	for tick in range(4, 12):
		var clip := _turned(step * tick)
		_blend.advance(clip, TICK)
		for i in _rig.bones.size():
			assert_true(_angle(_blend.pose, clip, i) < 0.0005, _rig.names[i] + " leaves the clip")
		assert_true((_blend.pose.hips - clip.hips).length() < 0.0001, "the hips leave the clip")


func test_the_way_it_fades_does_not_depend_on_the_tick_rate() -> void:
	# Both against the damped spring written out: x(t) = x0 (1 + y t) e^(-y t).
	for rate: int in [30, 60, 120, 240]:
		var from := _turned(0.0)
		var to := _turned(1.0)
		_blend.reset(from)
		_blend.start(to, to, 1.0 / rate)
		for tick in rate / 10:
			_blend.advance(to, 1.0 / rate)
		var left := (1.0 + PULL * 0.1) * exp(-PULL * 0.1)
		for i in _rig.bones.size():
			var share := _angle(_blend.pose, to, i) / _angle(from, to, i)
			assert_almost_eq(share, left, 0.002, "%d Hz, %s" % [rate, _rig.names[i]])
		var hips_left := (_blend.pose.hips - to.hips).length() / (from.hips - to.hips).length()
		assert_almost_eq(hips_left, left, 0.002, "%d Hz, hips" % rate)


func test_a_blend_broken_off_half_way_does_not_jump() -> void:
	# A dodge pressed during a start, a stop during that dodge, and so on. The
	# joints may only change speed as fast as the spring can pull them.
	var ends: Array[HeroRig.Pose] = [_turned(0.0), _turned(1.0)]
	_blend.reset(ends[0])
	var last := _signed_angles(_blend.pose)
	var last_speed := PackedFloat32Array()
	last_speed.resize(last.size())
	for tick in 90:
		var to := ends[1 - (tick / 7) % 2]
		if tick % 7 == 0:
			_blend.start(to, to, TICK)
		_blend.advance(to, TICK)
		var now := _signed_angles(_blend.pose)
		var goal := _signed_angles(to)
		for i in now.size():
			var speed := (now[i] - last[i]) / TICK
			var pull := PULL * PULL * absf(last[i] - goal[i]) + 2.0 * PULL * absf(last_speed[i])
			var most := pull * TICK * 1.1 + 0.05
			var change := absf(speed - last_speed[i])
			assert_true(change <= most, "tick %d, %s: %.2f" % [tick, _rig.names[i], change])
			last_speed[i] = speed
		last = now


func test_it_lands_on_the_clip_without_a_last_snap() -> void:
	var from := _turned(0.0)
	var to := _turned(2.0)
	_blend.reset(from)
	_blend.start(to, to, TICK)
	var last := HeroRig.Pose.new()
	var landed := false
	for tick in 240:
		last.copy_from(_blend.pose)
		_blend.advance(to, TICK)
		for i in _rig.bones.size():
			if tick > 0 and _blend._seconds_left <= 0.0:
				landed = true
				assert_true(_angle(_blend.pose, last, i) < 0.0005, _rig.names[i])
	assert_true(landed, "the blend never ended")
	for i in _rig.bones.size():
		assert_eq(_blend.pose.rotations[i], to.rotations[i])
	assert_eq(_blend.pose.hips, to.hips)


func test_joints_take_the_short_way_round() -> void:
	# A quaternion and its negative are the same turn: clips mix both.
	var from := _turned(0.5)
	var same := _turned(0.5)
	for i in same.rotations.size():
		same.rotations[i] = -same.rotations[i]
	_blend.reset(from)
	_blend.start(same, same, TICK)
	for tick in 12:
		_blend.advance(same, TICK)
		for i in _rig.bones.size():
			assert_true(_angle(_blend.pose, from, i) < 0.001, _rig.names[i] + " turned full circle")


func test_the_start_kick_answers_at_once_and_does_not_overshoot() -> void:
	# The numbers the game uses, for a start from standing and for a dodge.
	var settings: LocomotionSettings = load(SETTINGS)
	for halflife: float in [settings.blend_halflife, settings.dodge_halflife]:
		_blend.halflife = halflife
		_blend.kick = settings.start_kick
		var from := _turned(0.0)
		var to := _turned(1.0)
		_blend.reset(from)
		_blend.start(to, to, TICK)
		_blend.advance(to, TICK)
		var goal := _signed_angles(to)
		var first := _signed_angles(_blend.pose)
		var start := _signed_angles(from)
		for i in first.size():
			var share := (first[i] - start[i]) / (goal[i] - start[i])
			assert_true(
				share > 0.05 and share < 0.12, "%s: first tick %.3f" % [_rig.names[i], share]
			)
		for tick in 60:
			_blend.advance(to, TICK)
			var now := _signed_angles(_blend.pose)
			for i in now.size():
				assert_true(now[i] <= goal[i] + 0.0005, _rig.names[i] + " swings past the clip")


func test_hips_never_fall_faster_than_the_limit() -> void:
	# A Blink arrives in the air and drops him. A metre is far more than any clip.
	var settings: LocomotionSettings = load(SETTINGS)
	var from := _rig.new_pose()
	from.hips += Vector3.UP
	var to := _rig.new_pose()
	_blend.hips_halflife = settings.blink_hips_halflife
	_blend.fall_speed = settings.blink_fall_speed
	_blend.reset(from)
	_blend.start(to, to, TICK)
	var height := from.hips.y
	var fastest := 0.0
	var hardest_stop := 0.0
	var last_fall := 0.0
	for tick in 240:
		_blend.advance(to, TICK)
		var fall := (height - _blend.pose.hips.y) / TICK
		fastest = maxf(fastest, fall)
		hardest_stop = maxf(hardest_stop, last_fall - fall)
		last_fall = fall
		height = _blend.pose.hips.y
	assert_almost_eq(fastest, settings.blink_fall_speed, 0.01, "fastest fall")
	# He eases onto his feet: the fall fades over many ticks, not in one.
	assert_true(hardest_stop < fastest * 0.15, "%.2f m/s lost in one tick" % hardest_stop)
	assert_almost_eq(height, to.hips.y, 0.0001, "he does not reach the ground")


## The rest pose with every joint turned by its own share of an angle, and the
## hips moved along.
func _turned(angle: float) -> HeroRig.Pose:
	var pose := _rig.new_pose()
	for i in pose.rotations.size():
		pose.rotations[i] = Quaternion(_axis(i), angle * _share(i)) * pose.rotations[i]
	pose.hips += Vector3(0.1, -0.2, 0.3) * angle
	return pose


## Different for every joint, so a mix-up between two of them shows.
func _share(i: int) -> float:
	return 0.4 + 0.6 * float(i) / _rig.bones.size()


func _axis(i: int) -> Vector3:
	return Vector3(sin(i), 1.0, cos(i * 2.0)).normalized()


func _show(pose: HeroRig.Pose) -> void:
	_blend.advance(pose, TICK)


## How far each joint is turned about its own axis, against the rest pose.
func _signed_angles(pose: HeroRig.Pose) -> PackedFloat32Array:
	var angles := PackedFloat32Array()
	for i in pose.rotations.size():
		var turn := LocomotionMath.rotation_vector(pose.rotations[i] * _rig.rests[i].inverse())
		angles.append(turn.dot(_axis(i)))
	return angles


func _angle(a: HeroRig.Pose, b: HeroRig.Pose, i: int) -> float:
	return LocomotionMath.rotation_vector(a.rotations[i] * b.rotations[i].inverse()).length()
