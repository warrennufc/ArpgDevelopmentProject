extends "res://tests/test_case.gd"
## A skill that lands on a whole pack is a little louder than on one enemy, not as loud
## as its hits added up (#425). Measured before, a slam on five enemies was 11 dB louder
## than an axe swing through the same five, and burning bodies hid a crab's warning.

const ENEMIES := 7
const SHOWCASE := "res://scenes/dev/skill_showcase.tscn"

var root: Node3D


func before_each() -> void:
	root = Node3D.new()
	tree.root.add_child(root)


func after_each() -> void:
	root.free()
	SfxBank.clear_cache()
	await tree.create_timer(0.1).timeout


## Level of every voice that started, as the skill reports its enemies one by one.
func _land(sound: StringName, enemies: int) -> Array[float]:
	var levels: Array[float] = []
	for i in enemies:
		var voice := SfxBank.play_at(root, sound, Vector3(i, 0, 0))
		if voice != null:
			levels.append(voice.volume_db)
	return levels


func _louder_than_one(levels: Array[float]) -> float:
	var power := 0.0
	for level in levels:
		power += db_to_linear(level) ** 2
	return 10.0 * log(power) / log(10.0)


func test_a_skill_on_a_pack_keeps_its_first_hit_and_softens_the_rest() -> void:
	for sound: StringName in [&"slam", &"blast_burst", &"fire_impact", &"stagger", &"ash_death"]:
		var levels := _land(sound, ENEMIES)
		var pool := SfxBank.voices(tree)
		assert_eq(levels.size(), pool.voice_limit(sound), "%s: voices" % sound)
		assert_eq(pool.voice_count(sound), levels.size(), "%s: nobody's voice taken" % sound)
		assert_almost_eq(levels[0], 0.0, 0.001, "%s: the first is whole" % sound)
		var louder := _louder_than_one(levels)
		assert_true(louder > 0.5 and louder < 3.0, "%s is %.1f dB louder" % [sound, louder])


func test_a_blast_that_takes_some_ticks_to_cross_a_pack_is_one_crowd() -> void:
	var levels: Array[float] = []
	for i in ENEMIES:
		levels.append_array(_land(&"slam", 1))
		await tree.physics_frame
	assert_eq(levels.size(), SfxBank.voices(tree).voice_limit(&"slam"), "voices over some ticks")
	assert_true(_louder_than_one(levels) < 3.0, "as loud as if it came in one tick")
	for i in ceili(SfxBank.CROWD_SECONDS * Engine.physics_ticks_per_second):
		await tree.physics_frame
	assert_almost_eq(_land(&"slam", 1)[0], 0.0, 0.001, "the next slam starts whole again")


## A chaser winds up while the hero's skill lands on five others. How much of the warning
## is then heard is measured on recordings: docs/audio/sfx-loudness.md.
func test_a_skill_on_five_enemies_stays_small_beside_a_warning() -> void:
	var mobs := MobVoices.shared(tree)
	await tree.physics_frame
	var tell := mobs.play(&"mob_oarsman_tell", Vector3.ZERO)
	var playback := tell.get_stream_playback()
	for sound: StringName in [&"slam", &"stagger", &"blast_burst", &"bleed", &"fire_impact"]:
		var louder := _louder_than_one(_land(sound, 5))
		assert_true(louder < 3.0, "%s on five is %.1f dB louder than on one" % [sound, louder])
	assert_true(tell.playing, "the warning plays on")
	assert_eq(tell.get_stream_playback(), playback, "in its own voice")
	assert_almost_eq(tell.volume_db, 0.0, 0.001, "at its own level")
	tell.stop()


func test_only_a_few_bodies_are_heard_burning_and_out_of_step() -> void:
	var fires: Array[AudioStreamPlayer3D] = []
	for i in ENEMIES:
		var fire := SfxBank.play_at(root, &"fire_loop", Vector3.ZERO, -8.0)
		if fire != null:
			fires.append(fire)
	assert_eq(fires.size(), SfxBank.MAX_LOOPS)
	for i in 5:
		await tree.physics_frame
	# In step, two copies of one loop add up to 6 dB instead of 3.
	var apart := fires[0].get_playback_position() - fires[1].get_playback_position()
	assert_true(absf(apart) > 0.001, "the fires burn in step")
	fires[0].stop()
	assert_true(SfxBank.play_at(root, &"fire_loop", Vector3.ZERO) != null, "one went out")
	assert_true(SfxBank.play_at(root, &"fire_loop", Vector3.ZERO) == null, "full again")
	var flight := SfxBank.play_at(root, &"fire_loop", Vector3.ZERO, -6.0, &"flight")
	assert_true(flight != null, "a fireball in the air is heard over burning bodies")


func test_a_burning_pack_is_heard_until_its_last_body_goes_out() -> void:
	var stage: Node = load(SHOWCASE).instantiate()
	stage.sequence = &"none"
	tree.root.add_child(stage)
	await tree.process_frame
	var fires: Array[StatusFx] = []
	for i in SfxBank.MAX_LOOPS + 1:
		var body: FxActor = stage._spawn(stage.ENEMY, Vector3(i, 0, 0))
		# The ones heard first go out first.
		fires.append(StatusFx.apply(body, &"ignite", 0.2 if i < SfxBank.MAX_LOOPS else 5.0))
	var last := fires[-1]
	assert_true(last._loop_audio == null, "the last body has no voice yet")
	await tree.create_timer(0.4).timeout
	assert_true(last._loop_audio != null and last._loop_audio.playing, "it took one over")
	last._loop_audio.stop()
	stage.queue_free()
	await tree.create_timer(0.2).timeout
