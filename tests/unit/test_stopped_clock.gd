extends "res://tests/test_case.gd"
## With the game's clock stopped (Engine.time_scale at 0) ticks still come, each
## zero seconds long. Nobody may move, and everything goes on when it runs again.

const FREE_CLOCK := true
const DODGES: Array[DodgeData] = [
	preload("res://data/dodges/warrior_leap.tres"),
	preload("res://data/dodges/ranger_dash.tres"),
	preload("res://data/dodges/mage_blink.tres")
]
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const CREATURES: Array[String] = [
	"res://scenes/world/mobs/shellback_crab_mob.tscn", "res://scenes/world/mobs/each_uisce_mob.tscn"
]

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_the_hero_stands_and_runs_on_after_a_stop() -> void:
	for hz: int in [60, 120]:
		for keys: Array in [[], [&"move_right"], [&"attack_primary"]]:
			var player := await _open(hz)
			var label := "%d Hz, holding %s" % [hz, keys]
			for key: StringName in keys:
				Input.action_press(key)
			await stage.seconds(0.1)
			await _stop_and_check(player, label)
			var at := player.global_position
			await stage.seconds(0.5)
			var gone := player.global_position.distance_to(at)
			assert_true(gone > 2.0 if &"move_right" in keys else gone < 0.01, label)


func test_a_dodge_stopped_halfway_still_goes_its_full_distance() -> void:
	for hz: int in [60, 120]:
		for data in DODGES:
			var label := "%s, %d Hz" % [data.kind, hz]
			var player := await _open(hz)
			player.dodge_data = data
			var from := player.global_position
			await stage.tap(&"dodge")
			await stage.seconds(0.1)
			assert_true(player.dodge.is_running(), label)
			await _stop_and_check(player, label)
			assert_true(player.dodge.is_running(), label + ": it waits too")
			await stage.seconds(1.0)
			var gone := player.global_position.distance_to(from)
			assert_almost_eq(gone, data.distance, 0.02, label + ": full distance")


func test_a_dodge_pressed_during_a_stop_does_no_harm() -> void:
	var player := await _open(60)
	Engine.time_scale = 0.0
	await stage.ticks(2)
	await stage.tap(&"dodge")
	await stage.ticks(2)
	Engine.time_scale = 1.0
	await stage.seconds(1.0)
	assert_true(player.global_position.is_finite(), "at %s" % player.global_position)
	await stage.tap(&"dodge")
	assert_true(player.dodge.is_running(), "the next press dodges")


func test_a_pushed_chaser_stops_and_then_slides_on() -> void:
	for hz: int in [60, 120]:
		await _open(hz)
		var chaser: MeleeChaser = stage.spawn(CHASER, Vector3(6, 0, 0))
		chaser.move_speed = 0.0
		await stage.ticks(4)
		var from := chaser.global_position
		chaser.push_away(Vector3.ZERO, 1.0)
		await stage.ticks(3)
		await _stop_and_check(chaser, "chaser, %d Hz" % hz)
		await stage.seconds(0.5)
		assert_almost_eq(chaser.global_position.x - from.x, 1.0, 0.02, "the whole push")


func test_creatures_stop_and_walk_on() -> void:
	for path in CREATURES:
		await _open(60)
		var mob := stage.spawn(path, Vector3(8, 0, 0))
		await stage.seconds(0.5)
		await _stop_and_check(mob, mob.name)
		var at := mob.global_position
		await stage.seconds(0.5)
		assert_true(mob.global_position.distance_to(at) > 0.3, "%s walks on" % mob.name)


func _open(hz: int) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	stage.aim_at(Vector3(10, 0, 0))
	return stage.player


## Stops the clock for some ticks and drawn frames: the body stays where it is,
## and every bone stays a real place.
func _stop_and_check(body: Node3D, label: String) -> void:
	Engine.time_scale = 0.0
	# A tick already begun may still be a full one.
	await stage.ticks(1)
	var at := body.global_position
	await stage.ticks(5)
	for i in 3:
		await tree.process_frame
	assert_true(body.global_position.is_equal_approx(at), "%s: went to %s" % [label, body.position])
	Engine.time_scale = 1.0
	await stage.ticks(2)
	assert_true(body.global_position.is_finite(), "%s: at %s" % [label, body.global_position])
	for skeleton: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		var lost := 0
		for bone in skeleton.get_bone_count():
			lost += int(not skeleton.get_bone_global_pose(bone).is_finite())
		assert_eq(lost, 0, label + ": bones lost")
