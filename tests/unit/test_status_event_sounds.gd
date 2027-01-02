extends "res://tests/test_case.gd"
## The bursts by damage type, the big status moments and the Barrier (specs 0008
## and 0009, #247): heard on their tick, over the weapon's hit, each in its order
## of size, and never as loud as a crowd.

const BURSTS: Array[StringName] = [
	&"burst_fire", &"burst_frost", &"burst_lightning", &"burst_chaos"
]
const STATUS: Array[StringName] = [
	&"status_stagger", &"status_freeze", &"status_shatter", &"status_overload", &"status_ignite"
]
const BARRIER := &"hero_barrier"
const FEEDBACK := "res://data/combat/hit_feedback.json"
## 18 dB under the peak: from here on a sound is noticed.
const HEARD := 0.126

var sfx: CombatSfx


func before_each() -> void:
	sfx = CombatSfx.new()


func _all() -> Array[StringName]:
	return BURSTS + STATUS + [BARRIER] as Array[StringName]


func _lufs(key: StringName) -> float:
	return float(sfx.rows[key]["lufs"])


## Loudness of every 10 ms of a take, in dB under its loudest 10 ms.
func _levels(path: String) -> Array[float]:
	var bytes := FileAccess.get_file_as_bytes(path)
	var step := int(0.01 * bytes.decode_u32(24))
	var energy: Array[float] = []
	var at := WavMeter.HEADER
	while at + 2 * step <= bytes.size():
		var sum := 0.0
		for i in step:
			var sample := bytes.decode_s16(at + 2 * i) / 32768.0
			sum += sample * sample
		energy.append(sum)
		at += 2 * step
	var loudest: float = energy.max()
	var levels: Array[float] = []
	for sum in energy:
		levels.append(10.0 * log(maxf(sum / loudest, 1e-12)) / log(10.0))
	return levels


func test_each_has_four_takes_of_different_length() -> void:
	for key in _all():
		assert_eq(sfx.variants(key), 4, "%s takes" % key)
		var lengths: Array[float] = []
		for path in sfx.variant_paths(key):
			var length: float = WavMeter.read(path)["length"]
			for other in lengths:
				assert_true(
					absf(length - other) > 0.004, "%s: two takes last %.3f s" % [key, length]
				)
			lengths.append(length)


func test_all_are_heard_on_the_tick_they_start() -> void:
	for key in _all():
		assert_true(sfx.rows[key]["instant"], "%s is instant" % key)
		for path in sfx.variant_paths(key):
			var peak: float = WavMeter.read(path)["peak"]
			var onset: float = WavMeter.read(path, HEARD * peak)["onset"]
			assert_true(onset <= 0.012, "%s is heard after %.3f s" % [path, onset])


func test_none_ends_in_silence_or_in_a_click() -> void:
	for key in _all():
		for path in sfx.variant_paths(key):
			var levels := _levels(path)
			assert_true(levels.slice(-5).max() > -60.0, "%s has a dead end" % path)
			var bytes := FileAccess.get_file_as_bytes(path)
			assert_true(absi(bytes.decode_s16(bytes.size() - 2)) < 33, "%s is cut off" % path)


func test_shatter_is_the_loudest_and_longest() -> void:
	for key in sfx.keys():
		if key != &"status_shatter":
			assert_true(_lufs(&"status_shatter") > _lufs(key), "louder than %s" % key)
	for key in STATUS:
		if key == &"status_shatter":
			continue
		for path in sfx.variant_paths(key):
			for big in sfx.variant_paths(&"status_shatter"):
				assert_true(
					WavMeter.read(big)["length"] > WavMeter.read(path)["length"],
					"%s outlasts %s" % [path, big]
				)


func test_every_body_that_bursts_is_as_loud() -> void:
	for key in BURSTS:
		assert_eq(_lufs(key), _lufs(&"burst_physical"), "%s" % key)


## Two pulses of light, two claps: the first at once, the second about 0.1 s later.
func test_overload_claps_as_often_as_it_flashes() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FEEDBACK))
	assert_eq(table["events"]["overload"]["pulses"], 2.0)
	for path in sfx.variant_paths(&"status_overload"):
		var levels := _levels(path)
		assert_true(levels.slice(0, 2).max() > -6.0, "%s: no first clap" % path)
		assert_true(levels.slice(4, 9).min() < -10.0, "%s: one long clap" % path)
		assert_true(levels.slice(8, 12).max() > -6.0, "%s: no second clap" % path)


func test_a_crowd_that_bursts_at_once_keeps_its_cap() -> void:
	var root := Node3D.new()
	tree.root.add_child(root)
	var bridge := AnimationSoundBridge.new()
	bridge.source = PosedClipSource.new()
	root.add_child(bridge)
	for key in BURSTS + STATUS:
		var most := int(sfx.rows[key]["max_voices"])
		assert_true(most <= 3, "%s in a crowd" % key)
		for i in 7:
			bridge.combat_audio.play_in_crowd(key, Vector3(i, 0, 0))
		assert_eq(bridge.combat_audio.voice_count(key), most, "%s voices" % key)
	root.free()
