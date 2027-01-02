extends "res://tests/test_case.gd"
## What a blow does to the hero and what is left of it when he stands up again (specs 0003
## and 0008). Falls are in test_fall_limit.gd, the screen's answer in test_hurt_edge.gd.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const FROM := Vector3(3, 0, 0)

var stage: CombatStage
var hero: Player
## Every signal of the vitals and every reaction of the body, in order.
var told: Array = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(hz := 120) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, WASD, hz)
	stage.aim_at(Vector3(8, 0, 0))
	await stage.settle()
	hero = stage.player
	hero.health.life_regen_per_second = 0.0
	told = []
	hero.vitals.hurt.connect(
		func(amount: float, from: Vector3) -> void: told.append([&"hurt", amount, from])
	)
	hero.vitals.struck.connect(
		func(kind: StringName, from: Vector3) -> void: told.append([kind, from])
	)
	hero.vitals.respawned.connect(func() -> void: told.append(&"respawned"))


## The kinds of reaction his body begins from now on.
func _reactions() -> Array:
	var shown := []
	hero.model.reactions.reaction_started.connect(
		func(_clip: StringName, kind: StringName) -> void: shown.append(kind)
	)
	return shown


func test_a_blow_tells_what_it_cost_and_where_it_came_from() -> void:
	await _open()
	await stage.tap(&"dodge")
	await stage.seconds(0.25)
	assert_true(hero.take_hit(20.0, FROM), "a Leap takes half")
	assert_eq(told, [[&"hurt", 10.0, FROM], [&"small", FROM]])


func test_a_blow_of_nothing_is_no_blow() -> void:
	await _open()
	for amount: float in [0.0, -5.0]:
		assert_false(hero.take_hit(amount, FROM, true), "%.0f damage" % amount)
	assert_eq(told, [])
	assert_eq(hero.health.life, hero.health.max_life)


func test_the_dead_are_not_hit_again() -> void:
	await _open()
	assert_true(hero.take_hit(hero.health.life, FROM), "exactly all his life")
	assert_eq(told[1], [&"killed", FROM])
	told.clear()
	assert_false(hero.take_hit(5.0, FROM, true))
	assert_eq(told, [])


func test_he_lies_dead_for_the_delay_and_no_longer() -> void:
	for hz in TICK_RATES:
		await _open(hz)
		hero.vitals.respawn_delay = 0.5
		hero.take_hit(INF, FROM)
		told.clear()
		await stage.ticks(hz / 2 - 1)
		assert_true(hero.vitals.is_down(), "%d Hz: a tick before" % hz)
		# Adding up ticks may round to one more.
		await stage.ticks(2)
		assert_false(hero.vitals.is_down(), "%d Hz: up" % hz)
		assert_eq(told, [&"respawned"])


## He falls away from the blow that killed him, not from the one before it.
func test_the_killing_blow_decides_how_he_falls() -> void:
	await _open()
	var clips := []
	hero.model.reactions.reaction_started.connect(
		func(clip: StringName, _kind: StringName) -> void: clips.append(clip)
	)
	var ahead := -hero.global_basis.z * 2.0
	hero.take_hit(1.0, hero.global_position + ahead)
	hero.take_hit(INF, hero.global_position - ahead)
	assert_eq(clips, [&"flinch_front_a", &"death_back"])


func test_death_ends_a_dodge_where_it_is() -> void:
	await _open()
	await stage.tap(&"dodge")
	await stage.seconds(0.15)
	assert_true(hero.dodge.is_running())
	var at := hero.global_position
	hero.take_hit(INF, FROM)
	assert_false(hero.dodge.is_running())
	await stage.seconds(0.3)
	assert_almost_eq(hero.global_position, at, 0.05)


func test_his_dodge_is_ready_when_he_stands_up() -> void:
	await _open()
	await stage.tap(&"dodge")
	await stage.seconds(0.6)
	assert_false(hero.dodge.is_ready(), "still cooling down")
	hero.vitals.respawn()
	assert_true(hero.dodge.is_ready())


func test_the_first_blow_after_standing_up_shows() -> void:
	await _open()
	var shown := _reactions()
	hero.take_hit(1.0, FROM)
	hero.vitals.respawn()
	hero.take_hit(1.0, FROM)
	assert_eq(shown, [&"flinch", &"flinch"])


## Spec 0008: the flinch's pause never holds back a stagger.
func test_a_stagger_does_not_wait_for_the_flinch_before_it() -> void:
	await _open()
	var shown := _reactions()
	hero.take_hit(1.0, FROM)
	await stage.seconds(0.1)
	hero.take_hit(1.0, FROM, true)
	assert_eq(shown, [&"flinch", &"stagger"])


func test_a_big_blow_on_a_busy_hero_is_a_flinch_with_a_flinchs_pause() -> void:
	await _open()
	Input.action_press(&"move_up")
	await stage.ticks(3)
	var shown := _reactions()
	for i in 3:
		hero.take_hit(1.0, FROM, true)
		await stage.seconds(0.2)
	assert_eq(shown, [&"flinch"])
