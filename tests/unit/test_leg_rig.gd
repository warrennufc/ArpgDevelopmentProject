extends "res://tests/test_case.gd"
## Real creatures walked along real paths: feet, support, tick rate.

const Course := preload("res://tests/support/creature_course.gd")
const CRAB := "res://scenes/world/mobs/shellback_crab.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce.tscn"
## A planted foot may move this far, in metres. Spec 0003 allows 0.01 or more.
const SLIDE := 0.001


func _course(scene: String, ground := Callable()) -> Course:
	var course := Course.new()
	course.setup(tree, scene, ground)
	return course


func _bumpy(at: Vector3) -> float:
	return 0.2 * sin(at.x * 0.9) * cos(at.z * 0.8) + 0.08 * sin(at.x * 3.0)


## Standing, straight, curve, sideways, stop, turn on the spot.
func _walk_everything(course: Course, speed: float, rate: int) -> void:
	course.run(0.2, Vector3.ZERO, 0.0, rate)
	course.run_ahead(1.2, speed, 0.0, rate)
	course.run_ahead(1.2, speed, 1.2, rate)
	course.run(1.0, Vector3.RIGHT.rotated(Vector3.UP, course.yaw), 0.0, rate)
	course.run(0.7, Vector3.ZERO, 0.0, rate)
	course.run(1.2, Vector3.ZERO, 2.5, rate)
	course.run(0.8, Vector3.ZERO, 0.0, rate)


func test_planted_feet_do_not_slide() -> void:
	for scene: String in [CRAB, HORSE]:
		for speed: float in [1.3, 3.2, 6.5]:
			for rate: int in [60, 120]:
				if scene == CRAB and speed > 4.0:
					continue
				var course := _course(scene)
				_walk_everything(course, speed, rate)
				var label := "%s at %.1f m/s, %d Hz" % [scene.get_file(), speed, rate]
				assert_true(course.plants > 10, label + " steps")
				assert_true(
					course.worst_slide < SLIDE,
					"%s slid %.2f mm" % [label, course.worst_slide * 1000.0]
				)
				assert_true(course.worst_miss < SLIDE, label + " leg left its foot")
				assert_eq(course.bend_flips, 0, label + " knee flips")
				course.free_creature()


func test_feet_stand_on_uneven_ground() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene, _bumpy)
		_walk_everything(course, 1.8, 60)
		assert_true(course.worst_slide < SLIDE, "slid on bumps")
		assert_eq(course.bend_flips, 0)
		var rig := course.creature.rig
		for i in rig.feet.size():
			if rig.states[i] == LegRig.State.DOWN:
				assert_almost_eq(rig.feet[i].y, _bumpy(rig.feet[i]), 0.0001)
		course.free_creature()


func test_enough_feet_stay_down_at_steady_speed() -> void:
	for want: Array in [[CRAB, 1.3, 4], [CRAB, 3.0, 4], [HORSE, 1.5, 2]]:
		var course := _course(want[0])
		var way := Vector3.RIGHT if want[0] == CRAB else Vector3.FORWARD
		course.run(1.5, way * want[1], 0.0, 60)
		course.fewest_down = 99
		course.run(2.0, way * want[1], 0.0, 60)
		assert_true(
			course.fewest_down >= want[2],
			"%s at %.1f: %d down" % [want[0].get_file(), want[1], course.fewest_down]
		)
		course.free_creature()


func test_a_foot_lifts_on_the_first_moving_frame() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		course.run(0.3, Vector3.ZERO, 0.0, 60)
		var lifted := []
		course.creature.rig.foot_lifted.connect(
			func(leg: int, _at: Vector3) -> void: lifted.append(leg)
		)
		course.run(2.0 / 60.0, Vector3.FORWARD * 2.0, 0.0, 60)
		assert_true(lifted.size() > 0, scene.get_file())
		course.free_creature()


func test_step_rate_is_speed_over_stride() -> void:
	var course := _course(HORSE)
	course.run(1.0, Vector3.FORWARD * 1.5, 0.0, 120)
	course.plants = 0
	course.run(8.0, Vector3.FORWARD * 1.5, 0.0, 120)
	var expected := 4.0 * 8.0 * 1.5 / course.creature.rig.stride
	assert_almost_eq(float(course.plants), expected, 1.5)
	course.free_creature()


func test_turning_on_the_spot_steps() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		course.run(1.5, Vector3.ZERO, 2.0, 60)
		assert_true(course.plants >= 6, "%s: %d" % [scene.get_file(), course.plants])
		assert_true(course.worst_slide < SLIDE)
		course.free_creature()


func test_standing_still_takes_no_steps() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		course.run_ahead(1.0, 2.0, 0.5, 60)
		course.run(2.5, Vector3.ZERO, 0.0, 60)
		course.plants = 0
		course.run(2.0, Vector3.ZERO, 0.0, 60)
		assert_eq(course.plants, 0, scene.get_file())
		assert_eq(course.creature.rig.feet_down(), course.creature.data.legs.size())
		course.free_creature()


func test_60_and_120_hz_walk_alike() -> void:
	for scene: String in [CRAB, HORSE]:
		var results := []
		for rate: int in [60, 120]:
			var course := _course(scene)
			course.run_ahead(3.0, 2.0, 0.6, rate)
			var trunk := course.creature.frame * course.creature.trunk
			results.append([course.plants, trunk])
			course.free_creature()
		assert_true(absi(results[0][0] - results[1][0]) <= 1, "steps %s" % str(results))
		assert_almost_eq(results[0][1].origin, results[1][1].origin, 0.02, "trunk place")
		var tilt: Vector3 = results[0][1].basis.y - results[1][1].basis.y
		assert_true(tilt.length() < 0.03, "trunk tilt %.3f" % tilt.length())


func test_no_bone_snaps_between_frames() -> void:
	# Change of turn from one frame to the next, at 120 Hz. A snap shows as a
	# spike; the quickest real one, a hoof folding at a gallop, stays below.
	for want: Array in [[CRAB, 1.5], [CRAB, 3.0], [HORSE, 1.5], [HORSE, 4.0], [HORSE, 7.5]]:
		var course := _course(want[0])
		var way := Vector3.RIGHT if want[0] == CRAB else Vector3.FORWARD
		course.run(1.5, way * want[1], 0.0, 120)
		var skeleton := course.creature.skeleton
		var count := course.creature.data.legs.size() * course.creature.data.legs[0].bone_count()
		var last := PackedVector3Array()
		var turn := PackedVector3Array()
		last.resize(count)
		turn.resize(count)
		var worst := 0.0
		for frame in 240:
			course.run(1.0 / 120.0, way * want[1], 0.0, 120)
			for bone in count:
				var along := skeleton.get_bone_pose(bone).basis.y
				var change := along - last[bone]
				if frame > 1:
					worst = maxf(worst, rad_to_deg((change - turn[bone]).length()))
				last[bone] = along
				turn[bone] = change
		assert_true(worst < 16.0, "%s at %.1f: %.1f deg" % [want[0].get_file(), want[1], worst])
		course.free_creature()


func test_a_teleport_replaces_the_feet() -> void:
	var course := _course(CRAB)
	course.at = Vector3(30.0, 0.0, 0.0)
	course.creature.advance(1.0 / 60.0, course.at, 0.0)
	assert_eq(course.creature.rig.feet_down(), 8)
	for foot in course.creature.rig.feet:
		assert_true(foot.distance_to(course.at) < 2.0)
	course.free_creature()


func test_feet_find_physics_ground() -> void:
	# No height function: the default ray must find a box half a metre up.
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 1.0, 20.0)
	shape.shape = box
	floor_body.add_child(shape)
	tree.root.add_child(floor_body)
	var creature: ProceduralCreature = (load(CRAB) as PackedScene).instantiate()
	creature.position.y = 0.5
	tree.root.add_child(creature)
	await tree.physics_frame
	await tree.physics_frame
	creature.snap()
	for foot in creature.rig.feet:
		assert_almost_eq(foot.y, 0.5, 0.01)
	creature.free()
	floor_body.free()
