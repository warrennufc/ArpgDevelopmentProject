extends "res://tests/test_case.gd"
## The creatures' sounds: right key, right moment, never a leftover (#58).

const BODIES := {
	&"crab": "res://scenes/world/mobs/shellback_crab.tscn",
	&"uisce": "res://scenes/world/mobs/each_uisce.tscn",
}
const DT := 1.0 / 60.0

var ground: StaticBody3D
var creature: ProceduralCreature
var sounds: CreatureSounds
## [key, seconds since the last _open], in order.
var heard: Array[Array] = []
var clock := 0.0


func after_each() -> void:
	_close()
	# Every creature shares these voices: left stopped, the next test file's chasers go mute.
	MobVoices.shared(tree).set_process(true)


func _close() -> void:
	for node: Node in [creature, ground]:
		if is_instance_valid(node):
			node.free()


## A creature on a floor. The test steps it by hand, so times are exact.
func _open(voice: StringName, surface := &"stone") -> void:
	_close()
	ground = StaticBody3D.new()
	ground.set_meta(SurfaceProbe.META, surface)
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	tree.root.add_child(ground)
	creature = (load(BODIES[voice]) as PackedScene).instantiate()
	tree.root.add_child(creature)
	creature.set_process(false)
	creature.max_life = 100.0
	sounds = creature.get_node(^"Sounds")
	sounds.set_process(false)
	sounds.sound_started.connect(func(key: StringName) -> void: heard.append([key, clock]))
	# The shared voices enter the tree, and the ground its physics space.
	await tree.physics_frame
	await tree.physics_frame
	sounds._voices.set_process(false)
	heard.clear()
	clock = 0.0


func _run(seconds: float, velocity := Vector3.ZERO) -> void:
	for i in roundi(seconds / DT):
		clock += DT
		sounds._process(DT)
		sounds._voices._process(DT)
		creature.advance(DT, creature.rig.origin + velocity * DT, creature.rig.yaw)


func _times(key: StringName) -> Array[float]:
	var times: Array[float] = []
	for entry in heard:
		if entry[0] == key:
			times.append(entry[1])
	return times


func test_every_event_a_creature_sends_has_a_recording() -> void:
	var sfx := CombatSfx.new()
	var events: Array[StringName] = [&"step_hard", &"step_soft", &"gear", &"tell", &"blow"]
	events.append_array([&"hurt", &"death", &"fall"])
	var own := {&"crab": [&"flinch"], &"uisce": [&"stagger", &"burst"]}
	for voice: StringName in BODIES:
		for event: StringName in events + own[voice]:
			var key := StringName("mob_%s_%s" % [voice, event])
			assert_true(sfx.variants(key) >= 3, "%s has 3 takes" % key)


func test_attack_sounds_start_with_the_wind_up_and_land_with_the_blow() -> void:
	for voice: StringName in BODIES:
		await _open(voice)
		creature.attack()
		var tell := StringName("mob_%s_tell" % voice)
		var blow := StringName("mob_%s_blow" % voice)
		assert_eq(_times(tell), [0.0] as Array[float], "%s warns at once" % voice)
		_run(1.4)
		var landed := _times(blow)
		assert_eq(landed.size(), 1, "%s: one blow" % voice)
		var late := landed[0] - creature.contact_time()
		assert_true(late > -0.0001 and late < DT + 0.0001, "%s blow %f s late" % [voice, late])
		for step: float in _times(StringName("mob_%s_step_hard" % voice)):
			assert_true(absf(step - landed[0]) > 0.05, "%s: the blow has the feet" % voice)


## The warning must rise to the blow and be out of its way when it lands.
func test_tells_end_before_the_blow_and_peak_in_the_second_half() -> void:
	var sfx := CombatSfx.new()
	for voice: StringName in BODIES:
		await _open(voice)
		var blow := creature.contact_time()
		for path in sfx.variant_paths(StringName("mob_%s_tell" % voice)):
			var peak := WavMeter.peak_time(path)
			assert_true(peak > blow * 0.5 and peak < blow, "%s peaks at %f" % [path, peak])
			# The random pitch of a take can stretch it by 5%.
			assert_true(WavMeter.read(path)["length"] * 1.05 < blow + 0.05, "%s is too long" % path)


## All takes of a warning must be heard as soon as the wind-up starts. One began
## with 40 ms of faint creak, too quiet for the -30 dB onset check to notice.
func test_every_take_of_a_warning_starts_at_once() -> void:
	const HEARD_LEVEL := 0.126  # 18 dB under the take's peak
	var sfx := CombatSfx.new()
	for voice: StringName in BODIES:
		for path in sfx.variant_paths(StringName("mob_%s_tell" % voice)):
			var peak: float = WavMeter.read(path)["peak"]
			var onset: float = WavMeter.read(path, HEARD_LEVEL * peak)["onset"]
			assert_true(onset <= 0.01, "%s is heard after %f s" % [path, onset])


## Seven is the largest pack in the balance targets (#149). The first crab to wind
## up strikes first, so its warning is the last one that may be lost.
func test_a_pack_never_cuts_its_own_warnings() -> void:
	const PACK := 7
	for voice: StringName in BODIES:
		await _open(voice)
		var pack: Array[ProceduralCreature] = [creature]
		for i in PACK - 1:
			pack.append((load(BODIES[voice]) as PackedScene).instantiate())
			tree.root.add_child(pack[-1])
			pack[-1].set_process(false)
		var players: Array[AudioStreamPlayer3D] = []
		var playbacks: Array[AudioStreamPlayback] = []
		for body in pack:
			body.attack()
			await tree.physics_frame
			var own: CreatureSounds = body.get_node(^"Sounds")
			players.append(own._tell)
			playbacks.append(own._tell_playback)
		for i in PACK:
			var kept := players[i].playing and players[i].get_stream_playback() == playbacks[i]
			assert_true(kept, "%s %d still warns" % [voice, i])
		for body: ProceduralCreature in pack.slice(1):
			body.free()


func test_every_warning_has_a_voice_for_each_of_a_pack() -> void:
	var sfx := CombatSfx.new()
	for key in sfx.keys():
		if key.begins_with("mob_") and "_tell" in key:
			assert_eq(sfx.max_voices(key), 8, "%s voices" % key)


func test_a_move_with_its_own_warning_uses_it() -> void:
	await _open(&"crab")
	var sfx := sounds._voices.sfx
	assert_eq(sounds._tell_event(&"attack"), &"tell", "falls back to the shared one")
	sfx._streams[&"mob_crab_tell_slam"] = sfx.stream(&"mob_crab_tell")
	assert_eq(sounds._tell_event(&"slam"), &"tell_slam")
	sfx._streams.erase(&"mob_crab_tell_slam")


func test_a_stagger_silences_the_warning() -> void:
	await _open(&"uisce")
	creature.attack()
	await tree.physics_frame
	var voice := sounds._tell
	assert_true(voice.playing, "the warning sounds")
	creature.take_hit(30.0, true, Vector3.ZERO)
	assert_eq(heard[-1][0], &"mob_uisce_stagger")
	for i in ceili((HitAudio.CUT_FADE + 0.05) * Engine.physics_ticks_per_second):
		await tree.physics_frame
	assert_false(voice.playing, "and is gone 0.1 s later")


func test_hits_sound_by_how_the_body_answers() -> void:
	await _open(&"crab")
	creature.take_hit(5.0, false, Vector3.ZERO)
	creature.take_hit(5.0, true, Vector3.ZERO)
	assert_eq(heard, [[&"mob_crab_hurt", 0.0], [&"mob_crab_flinch", 0.0]] as Array[Array])
	await _open(&"uisce")
	creature.take_hit(5.0, false, Vector3.ZERO)
	assert_eq(heard, [[&"mob_uisce_hurt", 0.0]] as Array[Array], "it shows nothing, but is heard")


func test_steps_follow_the_feet_and_the_ground() -> void:
	for voice: StringName in BODIES:
		for surface: StringName in [&"stone", &"grass"]:
			await _open(voice, surface)
			var planted: Array[float] = []
			creature.foot.connect(func(_l: int, _p: Vector3) -> void: planted.append(clock))
			_run(3.0, Vector3(0.0, 0.0, -2.4))
			var kind := "hard" if surface == &"stone" else "soft"
			var steps := _times(StringName("mob_%s_step_%s" % [voice, kind]))
			var other := "soft" if kind == "hard" else "hard"
			var label := "%s on %s" % [voice, surface]
			assert_true(steps.size() >= 8, "%s: %d steps" % [label, steps.size()])
			assert_true(_times(StringName("mob_%s_step_%s" % [voice, other])).is_empty(), label)
			for time in steps:
				assert_true(time in planted, label + ": only when a foot lands")
			assert_true(_times(StringName("mob_%s_gear" % voice)).size() >= 3, label + ": gear")


func test_a_pack_is_thinned_out_not_piled_up() -> void:
	await _open(&"crab")
	var voices := sounds._voices
	var started := 0
	for i in 60:
		voices._process(1.0 / 120.0)
		for crab in 6:
			if voices.play(&"mob_crab_step_hard", Vector3.ZERO, CreatureSounds.STEP_GAP) != null:
				started += 1
	assert_true(started >= 12 and started <= 17, "%d steps in half a second" % started)


func test_death_cries_falls_and_then_stays_quiet() -> void:
	await _open(&"uisce")
	creature.attack()
	_run(0.3)
	heard.clear()
	clock = 0.0
	creature.die()
	_run(4.0)
	var keys := heard.map(func(entry: Array) -> StringName: return entry[0])
	assert_eq(keys, [&"mob_uisce_death", &"mob_uisce_fall", &"mob_uisce_burst"])
	assert_almost_eq(heard[1][1], 0.88, DT + 0.001, "lands with the body")
	assert_almost_eq(heard[2][1], 1.15, 2.0 * DT + 0.001, "bursts with the water")
