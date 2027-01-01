extends "res://tests/test_case.gd"
## The hero's steps in play weigh what his feet do: the one that stops him or
## turns him back digs in, whatever the control scheme and tick rate (#58).

const FREE_CLOCK := true
const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const CLICK := Player.ControlScheme.CLICK_TO_MOVE

var stage: CombatStage
## Keys of the steps and the grit under them, in order.
var steps: Array[StringName] = []


func after_each() -> void:
	Engine.max_fps = 0
	await CombatStage.close(stage)
	stage = null


func _open(scheme: Player.ControlScheme, hz: int) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	stage.aim_at(Vector3(3, 0, 0))
	await stage.settle()
	stage.player.model.bridge.sound_started.connect(
		func(key: StringName, _event: StringName) -> void:
			if key.begins_with("foot_") or key.begins_with("scuff_"):
				steps.append(key)
	)


func _grit() -> int:
	return steps.count(&"scuff_stone")


## The drawn body only moves once a frame. With two ticks to a frame it stood still in
## every other tick, and a run was heard as a walk.
func test_a_run_sounds_like_a_run_at_two_ticks_a_frame() -> void:
	await _open(WASD, 120)
	Engine.max_fps = 60
	Input.action_press(&"move_right")
	await stage.seconds(0.6)
	steps.clear()
	await stage.seconds(1.5)
	assert_true(steps.size() >= 4, str(steps))
	assert_eq(steps.count(&"foot_stone_run"), steps.size(), str(steps))


func test_every_full_stop_digs_in() -> void:
	for hz: int in [60, 120]:
		# Stops at different moments of the stride.
		for run: float in [0.7, 0.8, 0.9]:
			await _open(WASD, hz)
			Input.action_press(&"move_right")
			await stage.seconds(run)
			assert_eq(_grit(), 0, "none while he runs on")
			steps.clear()
			Input.action_release(&"move_right")
			await stage.seconds(0.6)
			var told := "%d Hz, %.1f s: %s" % [hz, run, steps]
			assert_eq(steps.slice(0, 2), [&"foot_stone_run", &"scuff_stone"], told)
			assert_true(_grit() in [1, 2], told)
			steps.clear()


func test_a_stop_at_the_clicked_spot_digs_in() -> void:
	await _open(CLICK, 60)
	await stage.tap(&"move_to_cursor")
	await stage.seconds(1.5)
	assert_true(_grit() in [1, 2], str(steps))


func test_turning_back_digs_in_and_running_straight_does_not() -> void:
	await _open(WASD, 60)
	Input.action_press(&"move_right")
	await stage.seconds(1.0)
	assert_eq(_grit(), 0)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	await stage.seconds(0.6)
	assert_true(_grit() in [1, 2], "one or two feet turn him: %s" % [steps])


func test_a_dodge_brings_its_own_feet() -> void:
	for data: DodgeData in [
		preload("res://data/dodges/warrior_leap.tres"),
		preload("res://data/dodges/ranger_dash.tres"),
		preload("res://data/dodges/mage_blink.tres")
	]:
		await _open(WASD, 60)
		stage.player.dodge_data = data
		Input.action_press(&"move_right")
		await stage.seconds(0.6)
		steps.clear()
		await stage.tap(&"dodge")
		await stage.seconds(1.4)
		Input.action_release(&"move_right")
		# The dash scrapes as part of its clip: a drag of one foot, then its brake.
		var own := 2 if data.kind == &"dash" else 0
		assert_eq(_grit(), own, "%s: %s" % [data.kind, steps])


func test_a_stagger_catches_him_with_heavy_steps() -> void:
	await _open(WASD, 60)
	var player := stage.player
	player.vitals.take_hit(1.0, player.global_position + Vector3(2, 0, 0), true)
	await stage.seconds(0.9)
	assert_true(_grit() >= 2, str(steps))
	assert_false(&"foot_stone_walk" in steps.slice(0, 4), str(steps))
