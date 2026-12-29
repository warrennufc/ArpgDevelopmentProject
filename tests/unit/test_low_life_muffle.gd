extends "res://tests/test_case.gd"
## The hero's life reaches the filter on the sound effects (#25): dull when it is
## low, open again when it comes back, and never left dull behind a hero who is gone.

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _is_dull() -> bool:
	var bus := AudioServer.get_bus_index(AudioMix.SFX)
	return AudioServer.is_bus_effect_enabled(bus, AudioMix.MUFFLE_EFFECT_INDEX)


func _cutoff() -> float:
	var bus := AudioServer.get_bus_index(AudioMix.SFX)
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
	assert_true(_is_dull(), "at 15% it is dull")
	var at_15 := _cutoff()
	health.take_damage(health.max_life * 0.1)
	assert_true(_cutoff() < at_15, "and duller at 5%")
	health.heal(health.max_life * 0.5)
	assert_false(_is_dull(), "healed, it is clear again")
	health.take_damage(health.max_life)
	assert_true(_is_dull(), "dead is the dullest")
	assert_almost_eq(_cutoff(), 900.0, 0.5)
	stage.player.vitals.respawn()
	assert_false(_is_dull(), "and standing up again clears it")


func test_a_hero_who_is_gone_leaves_the_sound_clear() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	stage.player.health.take_damage(stage.player.health.max_life * 0.9)
	assert_true(_is_dull())
	await CombatStage.close(stage)
	stage = null
	assert_false(_is_dull())
