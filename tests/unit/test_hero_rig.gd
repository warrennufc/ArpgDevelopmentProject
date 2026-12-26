extends "res://tests/test_case.gd"
## Leg bending and clip reading, on the committed clip library's own skeleton.

const CLIPS := "res://assets/animation/hero_locomotion.glb"

var _scene: Node
var _rig: HeroRig


func before_each() -> void:
	_scene = ClipLibrary.load_scene(CLIPS)
	_rig = HeroRig.new(_scene.find_children("*", "Skeleton3D", true, false)[0])


func after_each() -> void:
	_scene.free()


func test_leg_reaches_the_ankle_target() -> void:
	for side in 2:
		var pose := _rig.new_pose()
		var foot := _rig.foot_pose(pose, side)
		var leg := _rig.legs[side]
		var rest_ankle := foot.ball - foot.foot * leg.ball
		for move: Vector3 in [Vector3(0, 0.3, 0.2), Vector3(0.1, 0.1, -0.3), Vector3(0, 0.02, 0)]:
			var ankle := rest_ankle + move
			_rig.solve_leg(pose, side, ankle, foot.foot, foot.toes, 0.999, 0.0)
			var now := _rig.foot_pose(pose, side)
			assert_almost_eq(now.ball - now.foot * leg.ball, ankle, 0.001, "ankle")
			assert_true(_rig.knee_bend(pose, side) > 0.0, "knee bends the right way")
			assert_almost_eq(now.foot.angle_to(foot.foot), 0.0, 0.001, "foot keeps its angle")


func test_out_of_reach_never_straightens_past_the_limit() -> void:
	var pose := _rig.new_pose()
	var foot := _rig.foot_pose(pose, HeroRig.LEFT)
	_rig.solve_leg(pose, HeroRig.LEFT, Vector3(0, -3, 0), foot.foot, foot.toes, 0.99, 0.0)
	assert_true(_rig.knee_bend(pose, HeroRig.LEFT) > deg_to_rad(5.0))


func test_library_reads_what_the_glb_import_drops() -> void:
	var library := ClipLibrary.open(CLIPS)
	var loops := library.loops()
	for i in loops.size():
		assert_eq(loops[i].animation.loop_mode, Animation.LOOP_LINEAR)
		assert_eq(loops[i].style, &"", "%s is styled" % loops[i].name)
		for foot in 2:
			assert_true(loops[i].window(foot).y > 0.0, "%s has a stance" % loops[i].name)
		if i > 0:
			assert_true(loops[i].native_speed >= loops[i - 1].native_speed, "sorted")
	assert_true(loops[-1].native_speed >= 5.0, "a real run")


func test_mixer_covers_every_direction_and_speed() -> void:
	var mixer := LoopMixer.new(ClipLibrary.open(CLIPS), _rig)
	for degrees in range(-180, 181, 15):
		for speed: float in [0.5, 1.8, 3.0, 4.5, 6.0, 9.0]:
			var clockwise := deg_to_rad(degrees)
			mixer.choose(speed, clockwise, 0.0)
			var total := 0.0
			for weight in mixer.weights:
				total += weight
			assert_almost_eq(total, 1.0, 0.001, "shares at %d degrees" % degrees)
			var travel := LocomotionMath.direction_of(-clockwise)
			var off := mixer.stride.angle_to(travel)
			# There is no sideways loop between the walk and the fast run.
			assert_true(off < deg_to_rad(76.0), "%d degrees, %.1f m/s" % [degrees, speed])


func test_mixer_bends_the_path_to_the_travel() -> void:
	var mixer := LoopMixer.new(ClipLibrary.open(CLIPS), _rig)
	mixer.choose(6.0, deg_to_rad(20.0), 0.0)
	var travel := LocomotionMath.direction_of(deg_to_rad(-30.0)) * mixer.stride.length() * 0.8
	mixer.fit(travel, 1.6, deg_to_rad(50.0), 0.0)
	var from := mixer.bend(Vector3.ZERO, 0)
	var moved := mixer.bend(mixer.stride, 0) - from
	assert_almost_eq(moved, travel, 0.01, "a whole cycle covers the ground")
