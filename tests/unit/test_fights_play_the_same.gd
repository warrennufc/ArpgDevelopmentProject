extends "res://tests/test_case.gd"
## A fight plays the same way however many frames are drawn between its ticks
## (#333): a busy machine, a slow one and a test that hurries all get one course.
## Places and life are compared on every tick, so both the stagger's steps and
## life regeneration are held to the physics tick.

const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const LIFE := 1000.0

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_stagger_carries_the_hero_the_same_way_at_any_frame_rate() -> void:
	for hz: int in [60, 120]:
		var courses := []
		# Ticks for each drawn frame: about one, and many.
		for hurry: int in [1, 16]:
			stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
			await stage.settle()
			stage.hurry(hurry)
			var hero := stage.player
			var course := [hero.rotation.y]
			assert_true(hero.vitals.take_hit(1.0, Vector3(0.3, 0.0, -2.0), true), "the blow lands")
			for i in hz:
				await stage.ticks(1)
				course.append(hero.global_position)
			courses.append(course)
			await CombatStage.close(stage)
			stage = null
		var back := (courses[0][-1] as Vector3).length()
		assert_true(back > 0.3, "%d Hz: the stagger moved him only %.2f m" % [hz, back])
		for i in courses[0].size():
			if courses[0][i] != courses[1][i]:
				fail("%d Hz: the two plays part at tick %d" % [hz, i])
				break


func test_a_crab_fight_played_twice_is_the_same_fight() -> void:
	var courses := []
	for hurry: int in [4, 16]:
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
		await stage.settle()
		# Few enough that life coming back shows: Health drops changes too small to
		# tell apart from the life it has (#367).
		stage.player.health.base_life = LIFE
		stage.player.health.stamina = 0
		stage.player.health.restore_full()
		stage.player.health.life_regen_per_second = 3.0
		var crab := stage.spawn(CRAB, Vector3(0, 0, -2.6))
		stage.hurry(hurry)
		var course := []
		for i in 6 * 60:
			await stage.ticks(1)
			var life := stage.player.health.life
			course.append([stage.player.global_position, crab.global_position, life])
		courses.append(course)
		await CombatStage.close(stage)
		stage = null
	assert_true(courses[0][-1][2] < LIFE, "the crab struck him")
	var healed := false
	for i in range(1, courses[0].size()):
		healed = healed or courses[0][i][2] > courses[0][i - 1][2]
	assert_true(healed, "his life came back between the blows")
	for i in courses[0].size():
		if courses[0][i] != courses[1][i]:
			fail("the two plays part at tick %d" % i)
			break
