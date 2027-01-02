extends "res://tests/test_case.gd"
## The chaser's sounds: right one, on the tick it happens, never a leftover (#74).

const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const EVENTS: Array[StringName] = [
	&"spot", &"tell", &"blow", &"miss", &"hurt", &"death", &"fall", &"crumble"
]
const WINDUP := 0.6

var stage: CombatStage
var chaser: MeleeChaser
var sounds: ChaserSounds
var tick := 0
## [event, tick], in order.
var heard: Array[Array] = []


## Something in reach that the blow goes past, as it does past a dodging hero.
class Dodger:
	extends Node3D

	func take_hit(_amount: float, _from: Vector3, _heavy: bool) -> bool:
		return false


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


## The hero stands at the middle, the chaser this many metres away.
func _open(distance: float, hz := 60) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	stage.aim_at(Vector3(-8, 0, 0))
	await stage.settle()
	tick = 0
	heard.clear()
	stage.ticked.connect(func() -> void: tick += 1)
	chaser = _add(distance)
	sounds = chaser.get_node(^"Sounds")


func _add(distance: float) -> MeleeChaser:
	var body := stage.spawn(CHASER, Vector3(distance, 0.0, 0.0)) as MeleeChaser
	var own: ChaserSounds = body.get_node(^"Sounds")
	own.sound_started.connect(
		func(key: StringName) -> void: heard.append([key.trim_prefix("mob_oarsman_"), tick])
	)
	return body


func _names() -> Array:
	return heard.map(func(entry: Array) -> StringName: return StringName(entry[0]))


func _tick_of(event: StringName) -> int:
	var at := _names().find(event)
	return heard[at][1] if at >= 0 else -1


func _until(event: StringName, limit := 3.0) -> void:
	for i in ceili(limit * stage.hz):
		if event in _names():
			return
		await stage.ticks(1)
	assert_true(false, "%s was never heard" % event)


func test_every_event_has_takes() -> void:
	var sfx := CombatSfx.new()
	for event in EVENTS:
		var key := StringName("mob_oarsman_%s" % event)
		assert_true(sfx.variants(key) >= 3, "%s has 3 takes" % key)


func test_warning_starts_with_the_wind_up_and_the_blow_with_the_damage() -> void:
	for hz: int in [60, 120]:
		await _open(1.3, hz)
		var hurt_at: Array[int] = []
		var on_hurt := func(_a: float, _f: Vector3) -> void: hurt_at.append(tick)
		stage.player.vitals.hurt.connect(on_hurt)
		await _until(&"blow")
		assert_eq(_names(), [&"spot", &"tell", &"blow"], "at %d Hz" % hz)
		assert_eq(hurt_at, [_tick_of(&"blow")] as Array[int], "same tick as the damage")
		var length := (_tick_of(&"blow") - _tick_of(&"tell")) / float(hz)
		assert_almost_eq(length, WINDUP, 1.5 / hz, "the warning is the whole wind-up")


func test_a_blow_that_hurts_nobody_sounds_like_a_miss() -> void:
	await _open(1.3)
	await _until(&"tell")
	stage.player.global_position.x -= 4.0
	await _until(&"miss")
	assert_false(&"blow" in _names(), "out of reach")
	await _open(1.3)
	var dodger := Dodger.new()
	stage.add_child(dodger)
	chaser.target = dodger
	await _until(&"miss")
	assert_false(&"blow" in _names(), "dodged in reach")


func test_a_plain_hit_leaves_the_warning_and_a_stagger_ends_it() -> void:
	await _open(1.3)
	await _until(&"tell")
	await stage.ticks(6)
	var voice := sounds._tell
	chaser.take_hit(1.0, Vector3.ZERO)
	await stage.seconds(0.1)
	assert_eq(_names(), [&"spot", &"tell", &"hurt"])
	assert_true(voice.playing, "its blow still comes, so its warning goes on")
	chaser.brain.stagger()
	await stage.seconds(HitAudio.CUT_FADE + 0.05)
	assert_false(voice.playing, "no blow comes, so the warning is gone")


func test_the_killing_blow_is_heard_as_one_death() -> void:
	await _open(1.3)
	chaser.corpse_time = 0.05
	await _until(&"tell")
	await stage.ticks(6)
	var voice := sounds._tell
	chaser.take_hit(1000.0, Vector3.ZERO)
	chaser.take_hit(1.0, Vector3.ZERO)
	assert_eq(_names(), [&"spot", &"tell", &"death"])
	await stage.seconds(0.3)
	assert_false(is_instance_valid(chaser), "the body is gone")
	assert_false(voice.playing, "with its warning")
	var death: Array = MobVoices.shared(tree)._pools[AudioMix.COMBAT]._pools[&"mob_oarsman_death"]
	var going := death.any(func(v: AudioStreamPlayer3D) -> bool: return v.playing)
	assert_true(going, "but the cry is heard out")


func test_the_body_is_heard_when_it_hits_the_ground_and_when_it_crumbles() -> void:
	for hz: int in [60, 120]:
		await _open(1.3, hz)
		var body: MeshInstance3D = chaser.get_node(^"Figure/Sluagh/Model/Skeleton/Skeleton3D/Body")
		chaser.take_hit(INF, Vector3.ZERO)
		var down := -1
		var faded := -1
		# A sound is noted before its tick is counted, the body looked at after.
		var last := chaser.figure.global_basis.y.angle_to(Vector3.UP)
		for i in ceili(3.0 * hz):
			await stage.ticks(1)
			if not is_instance_valid(chaser):
				break
			var tilt := chaser.figure.global_basis.y.angle_to(Vector3.UP)
			if tilt > last + 0.0001:
				down = tick
			last = tilt
			if faded < 0 and body.transparency > 0.0:
				faded = tick
		assert_eq(_names(), [&"death", &"fall", &"crumble"], "each once at %d Hz" % hz)
		assert_eq(_tick_of(&"fall") + 1, down, "%d Hz: heard as it comes down" % hz)
		assert_eq(_tick_of(&"crumble") + 1, faded, "%d Hz: heard as it starts to fade" % hz)


func test_a_body_thrown_off_an_edge_is_heard_at_the_bottom() -> void:
	await _open(1.3)
	var death := HitTable.death(&"physical")
	var way := Vector3.RIGHT
	var fall := BodyFall.new(chaser, chaser.figure, way, 1.0, chaser.hit_radius, death)
	assert_almost_eq(fall.hits_ground_at(), 0.45, 0.01, "on the flat")
	fall._drop = 4.0
	fall._drop_from = 0.2
	fall.age = fall.hits_ground_at()
	assert_true(fall.age > 1.0, "4 m down takes longer than tilting over")
	assert_almost_eq(fall.place().y, chaser.global_position.y - 4.0, 0.01, "down by then")


func test_a_pack_that_lands_together_is_not_as_loud_as_its_members() -> void:
	await _open(6.0)
	var pack: Array[MeleeChaser] = [chaser]
	for i in 7:
		pack.append(_add(6.5 + i * 0.5))
	for one in pack:
		one.take_hit(INF, Vector3.ZERO)
	await stage.seconds(0.6)
	var pool: Dictionary = MobVoices.shared(tree)._pools[AudioMix.COMBAT]._pools
	var levels: Array = pool[&"mob_oarsman_fall"].map(
		func(voice: AudioStreamPlayer3D) -> float: return voice.volume_db
	)
	levels.sort()
	assert_eq(levels, [-12.0, -8.0, -4.0, 0.0])


func test_a_pack_notices_the_hero_with_one_voice() -> void:
	await _open(6.0)
	_add(6.5)
	_add(7.0)
	await stage.seconds(0.3)
	assert_eq(_names(), [&"spot"])


func test_warnings_rise_to_the_blow_and_are_heard_at_once() -> void:
	var sfx := CombatSfx.new()
	for path in sfx.variant_paths(&"mob_oarsman_tell"):
		var peak := WavMeter.peak_time(path)
		assert_true(peak > WINDUP * 0.5 and peak < WINDUP, "%s peaks at %.3f s" % [path, peak])
		var file := WavMeter.read(path)
		# The random pitch of a take can stretch it by 5%.
		assert_true(file["length"] * 1.05 < WINDUP + 0.05, "%s is too long" % path)
		var onset: float = WavMeter.read(path, 0.126 * file["peak"])["onset"]
		assert_true(onset <= 0.01, "%s is heard after %.3f s" % [path, onset])
