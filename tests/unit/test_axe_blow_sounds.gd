extends "res://tests/test_case.gd"
## The two-handed axe's blow (docs/animation/heavy-blow-timing.md): the air runs into the
## hit, the foot he steps in with carries his weight, and his fist slides down the haft.

const FREE_CLOCK := true
const SETTINGS := AnimationSoundBridge.STEPS
const KEYS: Array[StringName] = [&"whoosh_sparth", &"impact_sparth", &"grip_sparth"]
## Length of the strike itself, in seconds before the contact.
const STRIKE := 0.11

var stage: CombatStage
## [seconds into the swing, key]
var heard: Array[Array] = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_every_swing_swells_inside_the_strike() -> void:
	# Chance plays a take up to 5 % slower.
	for path in CombatSfx.new().variant_paths(&"whoosh_sparth"):
		var before_hit := PlayerAttack.WHOOSH_LEAD - WavMeter.peak_time(path) * 1.05
		assert_true(before_hit >= 0.01, "%s peaks %.3f s before the hit" % [path, before_hit])
		assert_true(before_hit <= STRIKE, "%s peaks in the wind-up" % path)


func test_takes_differ_in_length() -> void:
	var sfx := CombatSfx.new()
	for key in KEYS:
		var lengths: Array[float] = []
		for path in sfx.variant_paths(key):
			var length: float = WavMeter.read(path)["length"]
			for other in lengths:
				assert_true(absf(other - length) >= 0.012, "%s: %.3f s twice" % [key, length])
			lengths.append(length)
		assert_true(lengths.size() >= 4, "%s has %d takes" % [key, lengths.size()])


func test_one_swing_slides_the_haft_then_plants_the_foot_then_lands() -> void:
	for hz: int in [60, 120]:
		heard.clear()
		stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
		stage.aim_at(Vector3(3, 0, 0))
		await stage.settle()
		var attack := stage.player.attack
		stage.player.model.bridge.sound_started.connect(
			func(key: StringName, _event: StringName) -> void:
				heard.append([attack.swing.elapsed, key])
		)
		Input.action_press(&"attack_primary")
		await stage.seconds(0.1)
		Input.action_release(&"attack_primary")
		await stage.seconds(1.2)
		var at := _at(&"grip_sparth")
		assert_eq(at.size(), 1, "%d Hz: one slide: %s" % [hz, heard])
		assert_true(at.size() == 1 and at[0] < 0.03, "%d Hz: as the wind-up starts" % hz)
		at = _at(&"land_stone")
		assert_eq(at.size(), 1, "%d Hz: one planted foot: %s" % [hz, heard])
		if at.size() == 1:
			var early: float = attack.data.windup - at[0]
			assert_true(early > 0.0 and early < 0.05, "%d Hz: %.3f s before" % [hz, early])
		assert_true(_at(&"foot_stone_walk").size() > 0, "%d Hz: he steps back softly" % hz)
		await CombatStage.close(stage)
		stage = null


func _at(key: StringName) -> Array:
	return (
		heard
		. filter(func(row: Array) -> bool: return row[1] == key)
		. map(func(row: Array) -> float: return row[0])
	)


## Runs a swing by hand to a moment before its contact and lets the left foot come down.
func _plant(before_contact: float) -> AnimationSoundBridge:
	var root := Node3D.new()
	tree.root.add_child(root)
	var bridge := AnimationSoundBridge.new()
	var source := PosedClipSource.new()
	bridge.source = source
	root.add_child(bridge)
	bridge.set_physics_process(false)
	bridge.weapon = &"sparth"
	bridge.steps_db = SETTINGS.company_db
	heard.clear()
	bridge.sound_started.connect(
		func(key: StringName, _e: StringName) -> void: heard.append([0.0, key])
	)
	var clip := Animation.new()
	clip.length = 0.85
	clip.add_marker(&"contact", 0.25)
	source.show_clip(AnimationSoundBridge.SWING_CLIP, clip, 0.25 - before_contact)
	bridge.tick(1.0 / 60.0)
	bridge.on_foot_planted(0, Vector3.ZERO)
	return bridge


func test_only_the_foot_at_the_contact_is_heavy() -> void:
	var bridge := _plant(0.03)
	var landing: AudioStreamPlayer3D = bridge.world_audio._pools[&"land_stone"][-1]
	assert_almost_eq(landing.volume_db, SETTINGS.blow_land_db, 0.01, "company leaves it alone")
	heard.clear()
	bridge.on_foot_planted(1, Vector3.ZERO)
	assert_eq(_at(&"land_stone").size(), 0, "one foot carries a blow")
	bridge.get_parent().free()
	for before: float in [0.2, 0.06, -0.06, -0.3]:
		bridge = _plant(before)
		assert_eq(_at(&"land_stone").size(), 0, "%.2f s before" % before)
		var step: AudioStreamPlayer3D = bridge.world_audio._pools[&"foot_stone_walk"][-1]
		assert_true(step.volume_db <= SETTINGS.company_db, "still quiet: %.1f" % step.volume_db)
		bridge.get_parent().free()
