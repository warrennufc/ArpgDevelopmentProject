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
	for quarter in 4:
		var loops := library.loops(quarter)
		assert_true(loops.size() > 0, "a loop for direction %d" % quarter)
		for i in loops.size():
			assert_eq(loops[i].animation.loop_mode, Animation.LOOP_LINEAR)
			for foot in 2:
				assert_true(loops[i].window(foot).y > 0.0, "%s has a stance" % loops[i].name)
			if i > 0:
				assert_true(loops[i].native_speed >= loops[i - 1].native_speed, "sorted")
	assert_true(library.loops(0)[-1].native_speed >= 5.0, "a real run")
