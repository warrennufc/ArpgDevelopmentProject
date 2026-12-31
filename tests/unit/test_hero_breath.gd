extends "res://tests/test_case.gd"
## The hero's breath by ear: on the visible breath's clock, louder when tired,
## never over a cry, and none from a dead man (#58, #98).

const LEVELS := HeroBreath.SETTINGS
const LEAP := preload("res://data/dodges/warrior_leap.tres")
const BLINK := preload("res://data/dodges/mage_blink.tres")
const KEYS: Array[StringName] = [&"out", &"in", &"nose_out", &"nose_in"]

var stage: CombatStage
var breath: HeroBreath
var cycle: BreathCycle
var heard: Array[StringName] = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(data: DodgeData = LEAP) -> Player:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	stage.player.dodge_data = data
	stage.aim_at(Vector3(8, 0, 0))
	await stage.settle()
	breath = stage.player.model.breath
	cycle = breath.cycle
	heard.clear()
	breath.breathed.connect(func(key: StringName) -> void: heard.append(key))
	return stage.player


## Puts the clock just before the next in- or out-breath and lets it start.
func _breathe(way: StringName, exertion: float) -> void:
	cycle.exertion = exertion
	cycle.through_mouth = exertion > cycle.mouth_above
	cycle.phase = 0.999 if way == &"in" else cycle.exhale_start() - 0.001
	cycle._was_exhaling = way == &"in"
	for i in 8:
		await tree.process_frame


func test_takes_exist_and_end_before_the_next_breath() -> void:
	var sfx := CombatSfx.new()
	var clock := BreathCycle.new()
	for i in KEYS.size() * 2:
		var way := KEYS[i % KEYS.size()]
		var who := "man" if i < KEYS.size() else "woman"
		var key := StringName("hero_%s_breath_%s" % [who, way])
		assert_true(sfx.variants(key) >= 5, "%s repeats all the time" % key)
		# The hardest fight for the mouth, the switch point for the nose.
		clock.exertion = clock.mouth_above if way.begins_with("nose") else LEVELS.loudest_from
		var share := clock.exhale_start() if way.ends_with("in") else 1.0 - clock.exhale_start()
		for path in sfx.variant_paths(key):
			var length: float = WavMeter.read(path)["length"]
			assert_true(length <= share * clock.period(), "%s lasts %.2f s" % [path, length])


func test_a_rested_hero_is_silent_and_a_spent_one_loudest() -> void:
	assert_eq(LEVELS.level_db(0.0), -INF)
	assert_eq(LEVELS.level_db(1.0), 0.0)
	assert_almost_eq(LEVELS.level_db(LEVELS.heard_from), LEVELS.quietest_db)
	assert_true(LEVELS.level_db(0.5) > LEVELS.level_db(0.3))
	await _open()
	await _breathe(&"out", 0.02)
	await _breathe(&"in", 0.02)
	assert_eq(heard, [] as Array[StringName])


func test_each_breath_uses_the_way_the_air_goes() -> void:
	await _open()
	for exertion: float in [0.3, 0.9]:
		await _breathe(&"in", exertion)
		await _breathe(&"out", exertion)
	assert_eq(
		heard,
		(
			[
				&"hero_man_breath_nose_in",
				&"hero_man_breath_nose_out",
				&"hero_man_breath_in",
				&"hero_man_breath_out"
			]
			as Array[StringName]
		)
	)
	assert_true(breath.is_sounding())
	# Half tired, so that a take left at its own level is caught.
	await _breathe(&"out", 0.3)
	var level := LEVELS.level_db(cycle.exertion)
	assert_true(level < -3.0, "%.1f dB" % level)
	assert_almost_eq(breath._player.volume_db, level, 0.2)


func test_the_out_breath_is_heard_on_the_frame_the_air_leaves() -> void:
	await _open()
	cycle.exertion = 0.9
	var flow_at_start: Array[float] = []
	breath.breathed.connect(
		func(key: StringName) -> void:
			if key.ends_with("out"):
				flow_at_start.append(cycle.phase - cycle.exhale_start())
	)
	for i in 400:
		cycle.step(1.0 / 60.0, 0.9)
	assert_true(flow_at_start.size() >= 3, "%d breaths" % flow_at_start.size())
	for late in flow_at_start:
		assert_true(late * cycle.period() <= 1.0 / 60.0 + 0.001, "%.4f of a breath late" % late)


func test_a_cry_takes_the_mouth_from_the_breath() -> void:
	var player := await _open()
	await _breathe(&"in", 0.9)
	assert_true(breath.is_sounding())
	assert_false(cycle.is_exhaling(), "he is still drawing breath")
	player.model.voice.cry(&"stagger")
	assert_false(breath.is_sounding())
	assert_true(cycle.is_exhaling(), "the cry is the out-breath")
	assert_true(cycle.phase < cycle.exhale_start() + 0.05, "and it has just begun")
	heard.clear()
	await _breathe(&"in", 0.9)
	assert_true(player.model.voice.is_sounding(), "still crying")
	assert_eq(heard, [] as Array[StringName], "no breath under it")


func test_the_dead_do_not_breathe_and_stand_up_rested() -> void:
	var player := await _open()
	await _breathe(&"out", 0.9)
	player.vitals.take_hit(1e6, player.global_position + Vector3(2, 0, 0), true)
	for i in 4:
		await tree.process_frame
	var phase := cycle.phase
	heard.clear()
	await stage.seconds(1.0)
	assert_eq(cycle.phase, phase, "the clock stands still")
	assert_eq(cycle.exhale_flow(), 0.0, "and no cloud leaves him")
	assert_false(breath.is_sounding())
	assert_eq(heard, [] as Array[StringName])
	player.vitals.respawn()
	await stage.ticks(3)
	assert_false(cycle.held)
	assert_true(cycle.exertion < 0.01, "rested, at %.2f" % cycle.exertion)


## #98: the numbers come from the attack's and the dodge's own data.
func test_swings_and_dodges_tire_the_hero_by_their_data() -> void:
	var player := await _open()
	stage.mouse(true)
	await stage.ticks(2)
	stage.mouse(false)
	assert_almost_eq(cycle.exertion, player.attack.data.exertion, 0.005, "one swing")
	await stage.seconds(1.0)
	var before := cycle.exertion
	await stage.tap(&"dodge")
	assert_almost_eq(cycle.exertion - before, LEAP.exertion, 0.01, "one leap")
	await stage.tap(&"dodge")
	await stage.ticks(2)
	assert_true(cycle.exertion - before < LEAP.exertion + 0.01, "a refused dodge costs nothing")


func test_a_long_fight_on_the_spot_brings_him_out_of_breath() -> void:
	await _open()
	stage.mouse(true)
	await stage.seconds(5.0)
	assert_false(cycle.through_mouth, "not after a few swings")
	assert_true(cycle.rate_bpm() > 18.0, "but faster already, %.0f a minute" % cycle.rate_bpm())
	await stage.seconds(15.0)
	stage.mouse(false)
	assert_true(cycle.through_mouth, "panting at exertion %.2f" % cycle.exertion)
	assert_true(&"hero_man_breath_out" in heard)
	assert_true(cycle.exertion < 0.75, "with room left for running and dodging")


func test_a_blink_leaves_no_breath_behind() -> void:
	await _open(BLINK)
	await _breathe(&"out", 0.9)
	await stage.tap(&"dodge")
	var gone := false
	for i in 30:
		await tree.process_frame
		if stage.player.model.animator.is_hidden():
			gone = true
			assert_false(breath.is_sounding())
	assert_true(gone, "the blink hides him")
