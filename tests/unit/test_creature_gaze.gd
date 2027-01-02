extends "res://tests/test_case.gd"
## Where creatures look, and when they are at rest.

const Course := preload("res://tests/support/creature_course.gd")
const CRAB := "res://scenes/world/mobs/shellback_crab.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce.tscn"


func _course(scene: String) -> Course:
	var course := Course.new()
	course.setup(tree, scene)
	return course


func test_it_turns_toward_what_it_sees_and_no_further_than_its_neck() -> void:
	var most := Vector2(50, 25)
	assert_almost_eq(CreatureGaze.aim(Vector3(0, 0, -3), most), Vector2.ZERO, 0.01)
	assert_almost_eq(CreatureGaze.aim(Vector3(-1, 0, -1), most), Vector2(45, 0), 0.01, "left")
	assert_almost_eq(CreatureGaze.aim(Vector3(1, 0, -1), most), Vector2(-45, 0), 0.01, "right")
	assert_almost_eq(CreatureGaze.aim(Vector3(2, 9, -1), most), Vector2(-50, 25), 0.01, "most")
	assert_almost_eq(CreatureGaze.aim(Vector3(0.01, 0, 3), most), Vector2.ZERO, 0.01, "behind")


func test_a_standing_creature_looks_at_the_hero_and_else_about() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		var creature := course.creature
		creature.look_point = Vector3(-3, 1, -3)
		course.run(1.5, Vector3.ZERO, 0.0, 60)
		var wanted := minf(45.0, creature.data.most_look.x)
		assert_almost_eq(creature.gaze.turn.x, wanted, 6.0, "at the hero, " + scene.get_file())
		creature.look_point = Vector3.INF
		var left := 0.0
		var right := 0.0
		for i in 20:
			course.run(1.0, Vector3.ZERO, 0.0, 60)
			left = maxf(left, creature.gaze.turn.x)
			right = minf(right, creature.gaze.turn.x)
		assert_true(left > 4.0 and right < -4.0, "looks both ways")
		course.free_creature()


func test_the_look_never_jumps_and_is_the_same_at_every_rate() -> void:
	var ends: Array[Vector2] = []
	for rate: int in [60, 240]:
		var course := _course(HORSE)
		var last := course.creature.gaze.turn
		var worst := 0.0
		for part in 3:
			course.creature.look_point = Vector3(4, 1, -2) if part == 1 else Vector3.INF
			for i in 3 * rate:
				course.run(1.0 / rate, Vector3.ZERO, 0.0, rate)
				var now := course.creature.gaze.turn
				worst = maxf(worst, now.distance_to(last) * rate)
				last = now
		assert_true(worst < 500.0, "%d degrees a second at the most" % worst)
		ends.append(last)
		course.free_creature()
	assert_almost_eq(ends[0], ends[1], 0.5, "60 and 240 Hz")


func test_it_is_at_rest_only_while_it_stands_with_nothing_to_do() -> void:
	var course := _course(HORSE)
	course.run(1.2, Vector3.ZERO, 0.0, 60)
	assert_almost_eq(course.creature.gaze.calm, 1.0, 0.01, "stands")
	course.run(0.5, Vector3(0, 0, -2), 0.0, 60)
	assert_almost_eq(course.creature.gaze.calm, 0.0, 0.01, "walks")
	course.run(2.0, Vector3.ZERO, 0.0, 60)
	course.creature.attack()
	course.run(0.3, Vector3.ZERO, 0.0, 60)
	assert_almost_eq(course.creature.gaze.calm, 0.0, 0.01, "strikes")
	course.creature.die()
	course.run(1.0, Vector3.ZERO, 0.0, 60)
	assert_almost_eq(course.creature.gaze.turn, Vector2.ZERO, 3.0, "the dead look at nothing")
	course.free_creature()
