extends "res://tests/test_case.gd"

const RIGS := ["castaway", "warrior"]


func _animation(length: float) -> Animation:
	var animation := Animation.new()
	animation.length = length
	return animation


func test_suffix_scheme_round_trips() -> void:
	assert_eq(SoundEventTable.event_name(&"foot:l"), &"foot:l")
	assert_eq(SoundEventTable.event_name(&"foot:l#2"), &"foot:l")
	assert_eq(SoundEventTable.event_name(&"bow:release#13"), &"bow:release")


func test_repeated_and_simultaneous_events_all_survive() -> void:
	var animation := _animation(1.0)
	var events := [
		{"t": 0.0, "event": "effort"},
		{"t": 0.0, "event": "dodge"},
		{"t": 0.7, "event": "foot:l"},
		{"t": 0.3, "event": "foot:l"},
		{"t": 1.0, "event": "land"},
		{"t": 1.0, "event": "cloth"},
	]
	assert_eq(SoundEventTable.add_markers(animation, events), 6)
	assert_eq(animation.get_marker_names().size(), 6, "Godot drops a marker that shares a time")
	assert_almost_eq(animation.get_marker_time(&"foot:l"), 0.3)
	assert_almost_eq(animation.get_marker_time(&"foot:l#2"), 0.7)
	for marker in animation.get_marker_names():
		assert_true(
			animation.get_marker_time(marker) <= animation.length, "%s is past the end" % marker
		)


func test_markers_already_in_the_clip_win() -> void:
	var animation := _animation(1.0)
	animation.add_marker(&"contact", 0.4)
	assert_eq(SoundEventTable.add_markers(animation, [{"t": 0.5, "event": "contact"}]), 0)
	assert_almost_eq(animation.get_marker_time(&"contact"), 0.4)
	var other := _animation(1.0)
	other.add_marker(&"loop_from", 0.2)
	assert_eq(SoundEventTable.add_markers(other, [{"t": 0.5, "event": "contact"}]), 1)


func test_install_fills_the_clips_the_player_has() -> void:
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	library.add_animation(&"walk", _animation(1.0))
	library.add_animation(&"wave", _animation(1.0))
	player.add_animation_library(&"", library)
	var data := {
		"clips":
		{
			"walk": {"events": [{"t": 0.1, "event": "foot:l"}, {"t": 0.6, "event": "foot:r"}]},
			"absent": {"events": [{"t": 0.1, "event": "foot:l"}]},
		}
	}
	var table := SoundEventTable.from_data(data)
	assert_eq(table.install(player), 2)
	assert_eq(table.install(player), 0, "installing again changes nothing")
	assert_eq(player.get_animation(&"wave").get_marker_names().size(), 0)
	player.free()


func test_rig_tables_follow_the_contract() -> void:
	for rig: String in RIGS:
		var table := SoundEventTable.load_rig(rig)
		assert_true(table.clips.size() > 0, "%s has no clips" % rig)
		for clip: String in table.clips:
			var row: Dictionary = table.clips[clip]
			var length: float = row["length"]
			var steps: Array[float] = []
			var last := 0.0
			for entry: Dictionary in row["events"]:
				var time: float = entry["t"]
				var event := StringName(entry["event"])
				assert_true(event in SoundEventTable.EVENTS, "%s: %s" % [clip, event])
				assert_true(time >= last and time <= length, "%s: %s at %f" % [clip, event, time])
				last = time
				if event in [&"foot:l", &"foot:r"]:
					steps.append(time)
			if row["loop"]:
				assert_eq(steps.size(), 2, "%s: one plant per foot" % clip)
				var gap := (steps[1] - steps[0]) / length
				assert_true(
					absf(gap - 0.5) <= 0.12, "%s: steps %.2f of a cycle apart" % [clip, gap]
				)


func test_every_attack_has_a_whoosh_before_its_contact() -> void:
	var clips := SoundEventTable.load_rig("castaway").clips
	clips.merge(SoundEventTable.load_rig("warrior").clips)
	var attacks := [
		["sword_a_heavy", 1],
		["sword_b_heavy", 1],
		["sword_c_heavy", 1],
		["sword_combo", 3],
		["skean_slash", 1],
		["skean_jab", 1],
		["skean_thrust", 1],
		["shield_bash", 1],
		["twohand_chop", 1],
		["twohand_cut", 1],
		["twohand_jab", 1],
		["twohand_rising", 1],
	]
	for attack: Array in attacks:
		var strikes: Array = clips[attack[0]]["events"].map(
			func(entry: Dictionary) -> String: return entry["event"]
		)
		strikes = strikes.filter(func(event: String) -> bool: return event in ["whoosh", "contact"])
		var expected := []
		for i: int in attack[1]:
			expected.append_array(["whoosh", "contact"])
		assert_eq(strikes, expected, attack[0])


## A swing that is loudest after its hit reads as late and blurs the impact.
func test_every_swing_peaks_before_its_hit() -> void:
	var bridge := AnimationSoundBridge.new()
	var sfx := CombatSfx.new()
	for rig: String in ["castaway", "warrior"]:
		var clips := SoundEventTable.load_rig(rig).clips
		for clip: String in clips:
			bridge.weapon = &"skean" if clip.begins_with("skean") else &"axe"
			if clip.begins_with("twohand"):
				bridge.weapon = &"sparth"
			var start := -1.0
			for event: Dictionary in clips[clip]["events"]:
				if event["event"] == "whoosh":
					start = event["t"]
				elif event["event"] == "contact":
					var gap: float = event["t"] - start
					var key := bridge.keys_for(&"whoosh", clip, &"stone")[0]
					for path in sfx.variant_paths(key):
						var peak := WavMeter.peak_time(path)
						assert_true(
							peak <= gap - 0.01, "%s: %s %.3f/%.3f" % [clip, path, peak, gap]
						)
	bridge.free()
