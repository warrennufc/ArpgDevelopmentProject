extends "res://tests/test_case.gd"
## His steps are soft while he runs by himself and barely there near an enemy
## (M, 2027-01-01).

const STEPS := AnimationSoundBridge.STEPS
const MOB := "res://scenes/world/mobs/melee_chaser.tscn"
const POST := "res://scenes/world/mobs/training_dummy.tscn"

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open() -> AnimationSoundBridge:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	stage.aim_at(Vector3(3, 0, 0))
	await stage.settle()
	return stage.player.model.bridge


func test_an_enemy_near_takes_the_steps_down_and_its_death_brings_them_back() -> void:
	var bridge := await _open()
	assert_almost_eq(bridge.steps_db, STEPS.alone_db)
	var far := stage.spawn(MOB, Vector3(STEPS.company_range + 3.0, 0, 0))
	await stage.seconds(1.0)
	assert_almost_eq(bridge.steps_db, STEPS.alone_db, 0.01, "one far off changes nothing")
	far.position.x = STEPS.company_range - 1.0
	await stage.seconds(0.25 + STEPS.quieten_seconds)
	assert_almost_eq(bridge.steps_db, STEPS.company_db, 0.01, "near")
	(far.get_node(^"Health") as Health).take_damage(1e9)
	await stage.seconds(STEPS.return_seconds * 0.5)
	assert_true(bridge.steps_db < STEPS.alone_db - 2.0, "no jump between two kills")
	await stage.seconds(STEPS.return_seconds * 0.5 + 0.3)
	assert_almost_eq(bridge.steps_db, STEPS.alone_db, 0.01, "by himself again")


func test_it_turns_down_the_whole_step_and_nothing_else() -> void:
	var bridge := await _open()
	bridge.armour = &"plate"
	stage.spawn(MOB, Vector3(5, 0, 0))
	await stage.seconds(1.0)
	var levels := {}
	var hear := func(key: StringName, _event: StringName) -> void:
		for pool: HitAudio in [bridge.combat_audio, bridge.world_audio]:
			if pool._pools.has(key) and not levels.has(key):
				levels[key] = (pool._pools[key][-1] as AudioStreamPlayer3D).volume_db
	bridge.sound_started.connect(hear)
	# A stumble has every part: the foot, the cloth, the grit and the armour.
	bridge.on_foot_planted(0, Vector3.ZERO, true)
	assert_true(levels.size() >= 4, str(levels))
	for key: StringName in levels:
		assert_true(levels[key] <= STEPS.company_db + STEPS.brake_db, "%s: %s" % [key, levels])
	levels.clear()
	bridge.on_body_fell(Vector3.ZERO)
	assert_almost_eq(levels[&"body_fall"], 0.0, 0.01, "his fall is no step")


func test_a_practice_post_is_no_company() -> void:
	var bridge := await _open()
	stage.spawn(POST, Vector3(3, 0, 0))
	await stage.seconds(1.0)
	assert_almost_eq(bridge.steps_db, STEPS.alone_db, 0.01)


## A dodge's own steps are steps; its landing answers the player's key and stays.
func test_steps_in_a_clip_go_down_too_but_a_landing_does_not() -> void:
	var bridge := await _open()
	stage.spawn(MOB, Vector3(5, 0, 0))
	await stage.seconds(1.0)
	var levels := {}
	var hear := func(key: StringName, event: StringName) -> void:
		for pool: HitAudio in [bridge.combat_audio, bridge.world_audio]:
			if pool._pools.has(key) and not levels.has(event):
				levels[event] = (pool._pools[key][-1] as AudioStreamPlayer3D).volume_db
	bridge.sound_started.connect(hear)
	var track := AnimationSoundBridge.Track.new()
	track.events = [&"foot:l", &"land"] as Array[StringName]
	track.marked = PackedFloat64Array([0.0, 0.1])
	track.covered = [false, false] as Array[bool]
	track.times = PackedFloat64Array([0.0, 0.1])
	bridge._fire(track, 0, &"warrior_leap", 0.0)
	bridge._fire(track, 1, &"warrior_leap", 0.0)
	assert_almost_eq(levels[&"foot:l"], STEPS.company_db, 0.01, str(levels))
	assert_almost_eq(levels[&"land"], 0.0, 0.01, str(levels))


## Wood, snow and shingle answer differently underfoot, but none of them is a loud one,
## walking or running: each gait has takes of its own.
func test_every_ground_is_as_quiet_as_the_next() -> void:
	var bridge := await _open()
	var ground := OneGround.new()
	bridge.add_child(ground)
	bridge.probe = ground
	var levels := {}
	var hear := func(key: StringName, _event: StringName) -> void:
		if String(key).begins_with("foot_"):
			levels[key] = (bridge.world_audio._pools[key][-1] as AudioStreamPlayer3D).volume_db
	bridge.sound_started.connect(hear)
	var at := Vector3.ZERO
	for gait: String in ["walk", "run"]:
		levels.clear()
		var wanted := {}
		for surface: StringName in SurfaceProbe.SOUND_FOR:
			wanted[StringName("foot_%s_%s" % [SurfaceProbe.SOUND_FOR[surface], gait])] = true
			ground.surface = surface
			at.x += 1.5  # a stride on, or it is a shuffle on the spot
			# The stage keeps him still, so the steps are told how fast he goes.
			bridge.step_weight.running = gait == "run"
			bridge.step_weight.speed = 6.0 if gait == "run" else 1.5
			bridge.on_foot_planted(int(at.x / 1.5) % 2, at)
			await stage.seconds(0.4)
		var loudness := {}
		for key: StringName in wanted:
			assert_true(levels.has(key), "%s is not heard" % key)
			if not levels.has(key):
				continue
			assert_almost_eq(levels[key], levels.values()[0], 0.01, str(levels))
			assert_true(levels[key] <= STEPS.alone_db, "%s: %s" % [key, levels[key]])
			loudness[bridge.sfx.rows[key]["lufs"]] = key
		assert_eq(levels.size(), wanted.size(), "only the %s: %s" % [gait, levels])
		assert_eq(loudness.size(), 1, "%s recorded at one loudness: %s" % [gait, loudness])


class OneGround:
	extends SurfaceProbe
	var surface: StringName

	func surface_at(_at: Vector3) -> StringName:
		return surface
