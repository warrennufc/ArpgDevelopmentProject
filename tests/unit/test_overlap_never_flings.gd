extends "res://tests/test_case.gd"
## A body that stands inside the hero for one tick must never fling him (#123):
## pack spawns, pushes and gap-closers all overlap bodies sooner or later.

const FREE_CLOCK := true
const RATES: Array[int] = [60, 120]
const MOBS: Array[String] = [
	"res://scenes/world/mobs/training_dummy.tscn",
	"res://scenes/world/mobs/melee_chaser.tscn",
	"res://scenes/world/mobs/shellback_crab_mob.tscn",
]
## Where the mob belongs, once its one tick inside him is over.
const SPAWN := Vector3(4.0, 0.0, -4.0)

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_mob_inside_the_hero_for_one_tick_does_not_throw_him() -> void:
	for hz in RATES:
		for path in MOBS:
			stage = await _stage(hz)
			var hero := stage.player
			var from := hero.global_position
			var mob := stage.spawn(path, from)
			await stage.ticks(1)
			mob.global_position = SPAWN
			var fastest := 0.0
			for i in hz:
				await stage.ticks(1)
				fastest = maxf(fastest, Vector2(hero.velocity.x, hero.velocity.z).length())
			var label := "%d Hz, %s" % [hz, path.get_file()]
			var moved := hero.global_position.distance_to(from)
			assert_true(moved < 1.0, "%s: he was thrown %.2f m" % [label, moved])
			var limit := hero.get_effective_move_speed() + 0.01
			assert_true(fastest <= limit, "%s: he reached %.1f m/s" % [label, fastest])
			await CombatStage.close(stage)
			stage = null


func test_a_mob_that_stays_inside_him_does_not_throw_him_either() -> void:
	for hz in RATES:
		stage = await _stage(hz)
		var hero := stage.player
		var from := hero.global_position
		for path in MOBS:
			stage.spawn(path, from)
		var fastest := 0.0
		for i in hz:
			await stage.ticks(1)
			fastest = maxf(fastest, Vector2(hero.velocity.x, hero.velocity.z).length())
		var moved := hero.global_position.distance_to(from)
		assert_true(moved < 3.0, "%d Hz: he was thrown %.2f m" % [hz, moved])
		var limit := hero.get_effective_move_speed() + 0.01
		assert_true(fastest <= limit, "%d Hz: he reached %.1f m/s" % [hz, fastest])
		assert_true(absf(hero.global_position.y - from.y) < 0.5, "%d Hz: he left the floor" % hz)
		await CombatStage.close(stage)
		stage = null


func _stage(hz: int) -> CombatStage:
	var made := CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await made.settle()
	made.player.health.base_life = 1000000.0
	made.player.health.stamina = 0
	made.player.health.restore_full()
	return made
