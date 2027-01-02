extends "res://tests/unit/click_way_case.gd"
## A click given while a dodge still runs (spec 0001, "Click to move finds its
## way"): the metres of the dodge are no steps of his walk.

const LEAP := preload("res://data/dodges/warrior_leap.tres")
const BLINK := preload("res://data/dodges/mage_blink.tres")


## Dodges toward a point, clicks another on the next tick and waits for the end
## of the dodge.
func _dodge_then_click(toward: Vector3, goal: Vector3) -> void:
	stage.aim_at(toward)
	await stage.tap(&"dodge")
	assert_true(stage.player.dodge.is_running(), "the test needs a running dodge")
	await click(goal)
	assert_true(stage.player.dodge.is_running(), "and the click inside it")
	while stage.player.dodge.is_running():
		await stage.ticks(1)


func test_a_click_behind_him_outlives_the_dodge() -> void:
	var goal := Vector3(0, 0, 9)
	for hz in TICK_RATES:
		for data: DodgeData in [LEAP, BLINK]:
			var player: Player = await open_field(hz, [])
			player.dodge_data = data
			await _dodge_then_click(Vector3(0, 0, -5), goal)
			var label := "%d Hz, %s: " % [hz, data.display_name]
			assert_true(player.global_position.z < -4.0, label + "dodges away from it")
			await stage.seconds(4.0)
			assert_true(gap(goal) < 0.25, label + "stops %.1f m short" % gap(goal))


func test_after_a_dodge_he_never_runs_back_to_an_old_corner() -> void:
	# From where he dodges the way bends round the wall's end, from where he lands
	# it is straight.
	var goal := Vector3(5, 0, -5)
	for hz in TICK_RATES:
		var player: Player = await open_field(hz, [box(1, -6, 1.5, -1.5)])
		var label := "%d Hz: " % hz
		await _dodge_then_click(Vector3(5, 0, 0), goal)
		var from := player.global_position
		assert_true(gap(Vector3(5, 0, 0)) < 0.3, label + "lands at %s" % from)
		var back := 0.0
		for i in 2 * hz:
			await stage.ticks(1)
			back = maxf(back, from.x - player.global_position.x)
		assert_true(back < 0.05, label + "runs %.2f m back" % back)
		assert_true(gap(goal) < 0.25, label + "ends %.2f m off" % gap(goal))
