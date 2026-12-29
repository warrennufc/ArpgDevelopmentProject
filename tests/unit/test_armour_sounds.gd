extends "res://tests/support/sound_bridge_case.gd"
## What the hero's armour adds to the sounds of his body.

const BASES := "res://data/items/gear_bases.json"


## Level in dB of the newest voice of a combat key.
func _level(key: StringName) -> float:
	return (bridge.combat_audio._pools[key][-1] as AudioStreamPlayer3D).volume_db


func _gear() -> Array[StringName]:
	return heard.filter(func(key: StringName) -> bool: return key.begins_with("gear_"))


func test_every_armour_material_has_a_row_and_every_row_has_takes() -> void:
	var bases: Array = JSON.parse_string(FileAccess.get_file_as_string(BASES))["bases"]
	var worn := {}
	for base: Dictionary in bases:
		if base["slot"] == "chest":
			worn[base["material"]] = true
	assert_eq(worn.size(), 9)
	var rows := ArmourSounds.materials()
	for material: String in worn:
		assert_true(rows.has(material), "no sounds decided for %s" % material)
	for material: String in rows:
		assert_true(worn.has(material), "%s is not an armour material" % material)
		for set_name: String in rows[material]["layers"]:
			for moves in ["walk", "run", "burst"]:
				var key := StringName("gear_%s_%s" % [set_name, moves])
				assert_true(bridge.sfx.rows.has(key), "%s is not in the manifest" % key)


func test_rags_add_nothing() -> void:
	bridge.on_foot_planted(0, Vector3.ZERO)
	bridge.on_body_fell(Vector3.ZERO)
	assert_eq(heard, [&"foot_stone_walk", &"cloth_rags_walk", &"body_fall"])


func test_armour_moves_with_every_reported_step() -> void:
	bridge.armour = &"plate"
	bridge.on_foot_planted(0, Vector3.ZERO)
	assert_eq(heard, [&"foot_stone_walk", &"cloth_rags_walk", &"gear_mail_walk"])
	var step: AudioStreamPlayer3D = bridge.world_audio._pools[&"foot_stone_walk"][-1]
	assert_almost_eq(step.pitch_scale, 0.95, 0.001, "the weight makes his steps lower")
	assert_almost_eq(_level(&"gear_mail_walk"), _level(&"cloth_rags_walk"), 0.001)


func test_a_hard_stop_throws_the_armour_about() -> void:
	bridge.armour = &"leather"
	bridge.on_foot_planted(1, Vector3.ZERO, true)
	assert_eq(_gear(), [&"gear_leather_run", &"gear_leather_burst"])
	# Half a stop: as much under its takes as the grit is.
	var grit: AudioStreamPlayer3D = bridge.world_audio._pools[&"scuff_stone"][-1]
	assert_almost_eq(_level(&"gear_leather_burst"), grit.volume_db, 0.001)


func test_a_hybrid_plays_both_materials_at_their_own_level() -> void:
	bridge.armour = &"leather_plate"
	bridge.on_body_fell(Vector3.ZERO)
	assert_eq(_gear(), [&"gear_leather_burst", &"gear_mail_burst"])
	assert_almost_eq(_level(&"gear_leather_burst"), 0.0)
	assert_almost_eq(_level(&"gear_mail_burst"), -8.0)


func test_swing_and_landing_move_it_once_each() -> void:
	bridge.armour = &"plate"
	_add_clip(&"leap", _clip(1.0, {"whoosh": 0.1, "land": 0.5, "scuff:l": 0.8}, false))
	player.play(&"leap")
	_step(20)
	assert_eq(_gear(), [&"gear_mail_burst"], "the swing")
	assert_almost_eq(_level(&"gear_mail_burst"), -5.0)
	_step(20)
	assert_eq(_gear().size(), 2, "the landing")
	assert_almost_eq(_level(&"gear_mail_burst"), -1.0)
	_step(15)
	assert_eq(_gear().size(), 3)


## A dash scuffs just before it lands, and cloth settles just after a jolt.
func test_the_harder_of_two_close_movements_is_heard() -> void:
	bridge.armour = &"plate"
	_add_clip(&"cut", _clip(1.0, {"whoosh": 0.1, "cloth": 0.15, "land": 0.2}, false))
	player.play(&"cut")
	_step(8)
	var swing: AudioStreamPlayer3D = bridge.combat_audio._pools[&"gear_mail_burst"][-1]
	_step(10)
	assert_eq(_gear().size(), 2, "the cloth beats the swing, the softer landing adds nothing")
	assert_almost_eq(_level(&"gear_mail_burst"), 0.0)
	assert_true(bridge.combat_audio._fades.has(swing), "the softer one gives way")


func test_only_what_the_feet_do_gets_lower() -> void:
	bridge.armour = &"plate"
	_add_clip(&"leap", _clip(1.0, {"land": 0.1}, false))
	player.play(&"leap")
	_step(8)
	var ground: AudioStreamPlayer3D = bridge.world_audio._pools[&"land_stone"][-1]
	var dodge: AudioStreamPlayer3D = bridge.combat_audio._pools[&"dodge_leap_land"][-1]
	assert_almost_eq(ground.pitch_scale, 0.95, 0.001)
	assert_almost_eq(dodge.pitch_scale, 1.0)


func test_taking_the_armour_off_silences_it() -> void:
	bridge.armour = &"plate"
	bridge.armour = &""
	bridge.on_foot_planted(0, Vector3.ZERO)
	assert_eq(_gear().size(), 0)


## The ground and the body lead; the armour only colours them.
func test_armour_stays_under_what_moves_it() -> void:
	var world_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AudioMix.WORLD))
	var partners := {
		&"walk": [&"cloth", &"foot_stone_walk", world_db - 3.0],
		&"run": [&"cloth", &"foot_stone_run", world_db - 3.0],
		&"land": [&"land", &"land_stone", world_db - 3.0],
		&"fall": [&"body:fall", &"body_fall", -6.0],
		&"swing": [&"whoosh", &"whoosh_skean", -6.0],
	}
	for material: String in ArmourSounds.materials():
		var gear := ArmourSounds.new(StringName(material))
		for what: StringName in partners:
			var event: StringName = partners[what][0]
			var keys := gear.keys_for(event, what if event == &"cloth" else &"burst")
			var most: float = bridge.sfx.rows[partners[what][1]]["lufs"] + float(partners[what][2])
			for key: StringName in keys:
				var level: float = bridge.sfx.rows[key]["lufs"] + float(keys[key])
				assert_true(level <= most, "%s: %s at %.1f, most %.1f" % [what, key, level, most])
