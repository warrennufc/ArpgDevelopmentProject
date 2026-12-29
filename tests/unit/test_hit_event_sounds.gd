extends "res://tests/test_case.gd"
## The sounds a hit adds when it is more than a hit (spec 0008, #247): each one
## is heard at once, and none hides the sounds it plays together with.

const ALL: Array[StringName] = [&"hit_crit", &"burst_physical", &"hero_dodged", &"hero_blocked"]
const WEAPONS: Array[StringName] = [&"sparth", &"axe", &"skean", &"targe", &"arrow"]
## 18 dB under the peak: from here on a sound is noticed.
const HEARD := 0.126

var sfx: CombatSfx
var root: Node3D
var bridge: AnimationSoundBridge


func before_each() -> void:
	sfx = CombatSfx.new()
	root = Node3D.new()
	tree.root.add_child(root)
	bridge = AnimationSoundBridge.new()
	bridge.source = PosedClipSource.new()
	root.add_child(bridge)


func after_each() -> void:
	root.free()


func _lufs(key: StringName) -> float:
	return float(sfx.rows[key]["lufs"])


func _playing(key: StringName) -> int:
	var pool: Array = bridge.combat_audio._pools.get(key, [])
	return pool.filter(func(v: AudioStreamPlayer3D) -> bool: return v.playing).size()


func test_a_crit_rings_on_top_of_every_weapon() -> void:
	for weapon in WEAPONS:
		var hit := {"weight": &"heavy", "weapon": weapon}
		assert_eq(bridge.combat_audio.on_hit_landed(hit), 1, "%s: a plain hit" % weapon)
		hit["crit"] = true
		# Its own tick, or it would be one more enemy of the same swing.
		await tree.physics_frame
		assert_eq(bridge.combat_audio.on_hit_landed(hit), 2, "%s: and its ring" % weapon)
		var under := _lufs(StringName("impact_%s" % weapon)) - _lufs(&"hit_crit")
		assert_true(under >= 0.5, "the ring stays under the %s" % weapon)


func test_a_crowd_that_bursts_at_once_is_heard_as_two() -> void:
	for i in 7:
		bridge.combat_audio.play(&"burst_physical", Vector3(i, 0, 0))
		bridge.combat_audio.play(&"hit_crit", Vector3(i, 0, 0))
		bridge.combat_audio.play(&"impact_sparth", Vector3(i, 0, 0))
	assert_eq(_playing(&"burst_physical"), 2)
	assert_eq(_playing(&"hit_crit"), 2)
	assert_eq(_playing(&"impact_sparth"), 4, "the weapon's own hits keep the house cap")


func test_all_are_heard_on_the_tick_they_start() -> void:
	for key in ALL:
		for path in sfx.variant_paths(key):
			var peak: float = WavMeter.read(path)["peak"]
			var onset: float = WavMeter.read(path, HEARD * peak)["onset"]
			assert_true(onset <= 0.012, "%s is heard after %.3f s" % [path, onset])


func test_takes_of_one_sound_differ_in_length() -> void:
	for key in ALL:
		var lengths: Array[float] = []
		for path in sfx.variant_paths(key):
			var length: float = WavMeter.read(path)["length"]
			for other in lengths:
				assert_true(
					absf(length - other) > 0.004, "%s: two takes last %.3f s" % [key, length]
				)
			lengths.append(length)


func test_a_dodged_blow_is_not_taken_for_a_blow() -> void:
	for key in sfx.keys():
		if key.ends_with("_blow") or key.begins_with("impact_"):
			assert_true(_lufs(key) - _lufs(&"hero_dodged") >= 5.0, "well under %s" % key)
	assert_true(_lufs(&"hero_dodged") > _lufs(&"mob_oarsman_miss"), "over the miss it comes with")
	for path in sfx.variant_paths(&"hero_dodged"):
		assert_true(WavMeter.read(path)["length"] < 0.2, "%s is a whisk, not a swing" % path)
