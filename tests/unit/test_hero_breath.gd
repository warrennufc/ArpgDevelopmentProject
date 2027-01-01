extends "res://tests/test_case.gd"
## The hero's breath is seen, in cold air and in his chest, and never heard
## (M, 2027-01-01; #58, #98).

const LEAP := preload("res://data/dodges/warrior_leap.tres")

var stage: CombatStage
var cycle: BreathCycle


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open() -> Player:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	stage.player.dodge_data = LEAP
	stage.aim_at(Vector3(8, 0, 0))
	await stage.settle()
	cycle = (stage.player.get_node(^"BreathEmitter") as BreathEmitter).cycle
	return stage.player


## Nothing but a cry may come out of his mouth, however spent he is.
func test_a_spent_hero_makes_no_breathing_sound() -> void:
	var player := await _open()
	var mouth := player.model.bridge.voice_audio
	for i in 120:
		cycle.exertion = 0.9
		await tree.process_frame
		for voice: AudioStreamPlayer3D in mouth.find_children(
			"*", "AudioStreamPlayer3D", false, false
		):
			assert_false(voice.playing, "%s plays" % voice.name)
	for key in CombatSfx.new().keys():
		assert_false(key.contains("breath"), "%s is still in the game" % key)


func test_a_cry_is_the_out_breath() -> void:
	var player := await _open()
	cycle.phase = 0.1
	assert_false(cycle.is_exhaling(), "he is still drawing breath")
	player.model.voice.cry(&"stagger")
	assert_true(cycle.is_exhaling(), "the cloud leaves with the cry")


func test_the_dead_do_not_breathe_and_stand_up_rested() -> void:
	var player := await _open()
	cycle.exertion = 0.9
	cycle.breathe_out()
	player.vitals.take_hit(1e6, player.global_position + Vector3(2, 0, 0), true)
	for i in 4:
		await tree.process_frame
	var phase := cycle.phase
	await stage.seconds(1.0)
	assert_eq(cycle.phase, phase, "the clock stands still")
	assert_eq(cycle.exhale_flow(), 0.0, "and no cloud leaves him")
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
	assert_true(cycle.exertion < 0.75, "with room left for running and dodging")
