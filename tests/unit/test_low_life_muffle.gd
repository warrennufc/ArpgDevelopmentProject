extends "res://tests/test_case.gd"
## The hero's life reaches the filter on the sound effects (#25): dull when it is
## low, open again when it comes back, and never left dull behind a hero who is gone.

## Longer than the sound needs to close from wide open.
const CLOSED := 0.6

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _is_dull() -> bool:
	var bus := AudioServer.get_bus_index(AudioMix.COMBAT)
	return AudioServer.is_bus_effect_enabled(bus, AudioMix.MUFFLE_EFFECT_INDEX)


func _cutoff() -> float:
	var bus := AudioServer.get_bus_index(AudioMix.COMBAT)
	var filter := AudioServer.get_bus_effect(bus, AudioMix.MUFFLE_EFFECT_INDEX)
	return (filter as AudioEffectLowPassFilter).cutoff_hz


func test_the_sound_follows_the_heros_life() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	var health := stage.player.health
	assert_false(_is_dull(), "a whole hero hears everything")
	health.take_damage(health.max_life * 0.5)
	assert_false(_is_dull(), "half life is still clear")
	health.take_damage(health.max_life * 0.35)
	await stage.seconds(CLOSED)
	assert_true(_is_dull(), "at 15% it is dull")
	var at_15 := _cutoff()
	health.take_damage(health.max_life * 0.1)
	await stage.seconds(CLOSED)
	assert_true(_cutoff() < at_15, "and duller at 5%")
	health.heal(health.max_life * 0.5)
	assert_false(_is_dull(), "healed, it is clear again")
	health.take_damage(health.max_life)
	await stage.seconds(CLOSED)
	assert_true(_is_dull(), "dead is the dullest")
	assert_almost_eq(_cutoff(), 900.0, 0.5)
	stage.player.vitals.respawn()
	assert_false(_is_dull(), "and standing up again clears it")


func test_a_hero_who_is_gone_leaves_the_sound_clear() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	stage.player.health.take_damage(stage.player.health.max_life * 0.9)
	await stage.seconds(CLOSED)
	assert_true(_is_dull())
	await CombatStage.close(stage)
	stage = null
	assert_false(_is_dull())


## Low-passes that are switched on between a voice and the speakers.
func _filters_after(player: AudioStreamPlayer3D) -> int:
	var on := 0
	var bus := AudioServer.get_bus_index(player.bus)
	while bus >= 0:
		for n in AudioServer.get_bus_effect_count(bus):
			var effect := AudioServer.get_bus_effect(bus, n)
			if effect is AudioEffectFilter and AudioServer.is_bus_effect_enabled(bus, n):
				on += 1
		bus = AudioServer.get_bus_index(AudioServer.get_bus_send(bus)) if bus > 0 else -1
	return on


## The filter closes on the tick he dies, so it took 4 dB off his death cry (#103).
func test_the_dying_hero_is_heard_while_the_world_goes_dull() -> void:
	for who: StringName in [&"man", &"woman"]:
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
		await stage.settle()
		var player := stage.player
		var bridge := player.model.bridge
		player.model.voice.voice = who
		player.model.breath.cycle.exertion = 0.9
		var breaths: Array[int] = []
		player.model.breath.breathed.connect(
			func(_key: StringName) -> void:
				breaths.append(_filters_after(player.model.breath._player))
		)
		player.health.take_damage(player.health.max_life * 0.95)
		await stage.seconds(1.5)
		assert_true(_is_dull())
		assert_true(breaths.size() > 0 and breaths.max() == 0, "%s breathes: %s" % [who, breaths])
		player.vitals.take_hit(1e9, player.global_position + Vector3(2, 0, 0), true)
		await tree.process_frame
		await tree.process_frame
		assert_eq(player.model.voice._now, &"death", who)
		assert_true(_is_dull(), "the world is dull under it")
		assert_true(player.model.voice.is_sounding(), who)
		assert_eq(_filters_after(player.model.voice._player), 0, "%s's cry is clear" % who)
		var blow := bridge.combat_audio.play(&"impact_axe", Vector3.ZERO)
		var step := bridge.world_audio.play(&"foot_stone_run", Vector3.ZERO)
		assert_eq(_filters_after(blow), 1, "a blow is dulled, once")
		assert_eq(_filters_after(step), 1, "a step is dulled, once")
		await CombatStage.close(stage)
		stage = null


func test_a_death_cry_is_never_softer_than_a_stagger() -> void:
	var sfx := CombatSfx.new()
	for who: String in ["man", "woman"]:
		var death: float = sfx.rows[StringName("hero_%s_death" % who)]["lufs"]
		assert_true(death >= float(sfx.rows[StringName("hero_%s_stagger" % who)]["lufs"]), who)


## Life falls on the tick a blow lands. The filter shut on that tick too, so the blow
## that kills was the dullest of them all.
func test_a_blow_is_not_dulled_by_the_life_it_takes() -> void:
	for hz: int in [60, 120]:
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
		await stage.settle()
		var health := stage.player.health
		health.take_damage(health.max_life)
		await stage.seconds(0.1)
		assert_false(_is_dull(), "the killing blow is clear at %d Hz" % hz)
		await stage.seconds(0.15)
		assert_true(_is_dull(), "and then it closes")
		assert_true(_cutoff() > 1000.0, "not in one jump")
		await stage.seconds(0.35)
		assert_almost_eq(_cutoff(), 900.0, 0.5)
		await CombatStage.close(stage)
		stage = null


func test_a_rain_of_hits_or_slow_healing_does_not_hold_the_sound_open() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	var health := stage.player.health
	health.take_damage(health.max_life * 0.9)
	for i in 30:
		health.take_damage(health.max_life * 0.002)
		health.heal(health.max_life * 0.001)
		await stage.ticks(1)
	var due := AudioMix.muffle_cutoff_hz(health.life / health.max_life)
	assert_true(_cutoff() < due * 1.1, "%.0f Hz, due %.0f" % [_cutoff(), due])
