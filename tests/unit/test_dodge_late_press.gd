extends "res://tests/test_case.gd"
## How late a hero may still get out of a blow: the table "Can you always get
## out?" of specs 0006 and 0007, for every mob, way and dodge at 60 and 120 ticks
## a second.

const FREE_CLOCK := true
const DODGES := {
	&"leap": preload("res://data/dodges/warrior_leap.tres"),
	&"dash": preload("res://data/dodges/ranger_dash.tres"),
	&"blink": preload("res://data/dodges/mage_blink.tres"),
}
const WAYS := {&"away": Vector3.BACK, &"sideways": Vector3.RIGHT, &"over": Vector3.FORWARD}
## The latest press that takes no damage, in ticks before the blow [at 60, at 120].
const LATEST := {
	"melee_chaser":
	{
		&"walk": {&"away": [17, 34], &"sideways": [18, 36]},
		&"leap": {&"away": [9, 17], &"sideways": [9, 18], &"over": [9, 19]},
	},
	"melee_chaser touching":
	{
		# The spec says 24 for the first: at 60 Hz the game is a tick kinder.
		&"walk": {&"away": [23, 47], &"sideways": [16, 32]},
		&"leap": {&"away": [13, 25], &"sideways": [8, 16], &"over": [5, 11]},
	},
	"each_uisce_mob":
	{
		&"walk": {&"away": [9, 18], &"sideways": [16, 31]},
		&"leap": {&"away": [4, 7], &"sideways": [8, 15], &"over": [16, 32]},
	},
	"shellback_crab_mob":
	{
		&"walk": {&"away": [15, 30], &"sideways": [17, 34]},
		&"leap": {&"away": [7, 14], &"sideways": [8, 16], &"over": [12, 23]},
	},
}
## Metres between the two middles when the attack begins.
const APART := {
	"melee_chaser": 1.5,
	"melee_chaser touching": 0.85,
	"each_uisce_mob": 2.0,
	"shellback_crab_mob": 1.9
}
const RATES: Array[int] = [60, 120]
## Leeway in ticks either side of the table.
const LEEWAY := 2

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_walk_or_leap_gets_out_as_late_as_the_table_says() -> void:
	for column in RATES.size():
		await _open(RATES[column])
		for mob: String in LATEST:
			for move: StringName in LATEST[mob]:
				for way: StringName in LATEST[mob][move]:
					var latest: int = LATEST[mob][move][way][column]
					var label := "%s, %s %s at %d Hz" % [mob, move, way, RATES[column]]
					var early := await _damage(mob, move, way, latest + LEEWAY)
					assert_eq(early, 0.0, label + ": in time")
					# Never after the blow itself: that is another attack.
					var late := await _damage(mob, move, way, maxi(latest - LEEWAY, 0))
					assert_true(late > 0.0, label + ": too late")


func test_dash_and_blink_save_him_on_the_very_tick_of_the_blow() -> void:
	for hz in RATES:
		await _open(hz)
		for mob: String in LATEST:
			for move: StringName in [&"dash", &"blink"]:
				for way: StringName in WAYS:
					var label := "%s, %s %s at %d Hz" % [mob, move, way, hz]
					assert_eq(await _damage(mob, move, way, 0), 0.0, label)


func _open(hz: int) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.CLICK_TO_MOVE, hz)
	await stage.settle()
	stage.player.health.life_regen_per_second = 0.0
	stage.hurry(16)


## What one attack costs a hero who presses this many ticks before its blow.
func _damage(kind: String, move: StringName, way: StringName, ticks_before: int) -> float:
	var player := stage.player
	player.vitals.respawn()
	stage.aim_at(WAYS[way] * 9.0)
	var place := Vector3(0, 0, -APART[kind])
	var mob := stage.spawn("res://scenes/world/mobs/%s.tscn" % kind.get_slice(" ", 0), place)
	mob.rotation.y = PI
	while mob.brain.state != ChaserBrain.State.WINDUP:
		await stage.ticks(1)
	var warning := PlayerDodge.tick_of(mob.brain.windup_time, stage.hz)
	await stage.ticks(warning - ticks_before - 1)
	if move == &"walk":
		player.set_move_target(WAYS[way] * 9.0)
	else:
		player.dodge_data = DODGES[move]
		Input.action_press(&"dodge")
	await stage.ticks(1)
	Input.action_release(&"dodge")
	await stage.ticks(ticks_before + 3)
	var cost := player.health.max_life - player.health.life
	mob.free()
	return cost
