extends "res://tests/support/sound_bridge_case.gd"
## Moves that are cut short, the staff, and a body posed by code: its clips come
## through PosedClipSource and its steps through on_foot_planted.

## sound_events of the dodge clips as Animation wrote them (PR 163), no cloth.
const DODGES := {
	"leap":
	{
		"length": 1.15,
		"sound_events":
		[
			{"t": 0.0167, "event": "dodge"},
			{"t": 0.55, "event": "foot:r"},
			{"t": 0.5833, "event": "foot:l"},
			{"t": 0.5833, "event": "land"},
		],
	},
	"dash":
	{
		"length": 0.95,
		"sound_events":
		[
			{"t": 0.0167, "event": "dodge"},
			{"t": 0.1333, "event": "foot:r"},
			{"t": 0.3, "event": "foot:l"},
			{"t": 0.3, "event": "scuff:l"},
			{"t": 0.3333, "event": "foot:r"},
			{"t": 0.3333, "event": "land"},
		],
	},
	"blink_out": {"length": 0.1667, "sound_events": [{"t": 0.0167, "event": "dodge"}]},
	"blink_in":
	{
		"length": 0.65,
		"sound_events":
		[
			{"t": 0.0, "event": "foot:l"},
			{"t": 0.0, "event": "foot:r"},
			{"t": 0.0, "event": "land"},
		],
	},
}


func _keys(names: Array) -> Array[StringName]:
	return Array(names, TYPE_STRING_NAME, &"", null)


## Steps an attack past its wind-up at 0.05 s, for this many ticks, then dodges.
func _attack_then_roll(windup: String, release: String, release_at: float, ticks: int) -> void:
	_add_clip(&"attack", _clip(1.0, {windup: 0.05, release: release_at}, false))
	_add_clip(&"roll", _clip(1.0, {}, false))
	player.play(&"attack")
	_step(ticks)
	player.play(&"roll", 0.1)
	_step()


func _check_cancel(weapon: StringName, windup: String, release: String, key: StringName) -> void:
	bridge.weapon = weapon
	_attack_then_roll(windup, release, 0.6, 6)
	var voice: AudioStreamPlayer3D = bridge.combat_audio._pools[key][-1]
	assert_true(voice.playing, "%s fades instead of clicking off" % key)
	for i in int(HitAudio.CUT_FADE * Engine.physics_ticks_per_second) + 2:
		await tree.physics_frame
	assert_false(voice.playing, "%s still sounds after the cancel" % key)


func test_an_attack_that_plays_on_is_not_faded() -> void:
	_add_clip(&"attack", _clip(1.0, {"whoosh": 0.05, "contact": 0.6}, false))
	player.play(&"attack")
	_step(6)
	for i in 8:
		await tree.physics_frame
	var voice: AudioStreamPlayer3D = bridge.combat_audio._pools[&"whoosh_axe"][-1]
	assert_true(voice.playing, "the silence of the cancel tests comes from the fade")


func test_a_cancelled_bow_draw_fades_out() -> void:
	await _check_cancel(&"bow", "bow:draw", "bow:release", &"bow_draw")


func test_a_cancelled_staff_hum_fades_out() -> void:
	await _check_cancel(&"staff", "cast:charge", "cast", &"staff_hum")


func test_a_cancelled_swing_fades_out() -> void:
	await _check_cancel(&"axe", "whoosh", "contact", &"whoosh_axe")


## Spec 0004 casts the staff out of a swing.
func test_a_cancelled_staff_swing_fades_the_hum_too() -> void:
	bridge.weapon = &"staff"
	var markers := {"cast:charge": 0.02, "whoosh": 0.06, "cast": 0.6}
	_add_clip(&"attack", _clip(1.0, markers, false))
	_add_clip(&"roll", _clip(1.0, {}, false))
	player.play(&"attack")
	_step(6)
	player.play(&"roll", 0.1)
	_step()
	assert_eq(heard, _keys([&"staff_hum", &"whoosh_staff"]))
	assert_eq(bridge.combat_audio._fades.size(), 2, "both wind-up sounds fade")


func test_a_cast_ends_the_staff_swing() -> void:
	bridge.weapon = &"staff"
	var markers := {"cast:charge": 0.02, "whoosh": 0.06, "cast": 0.1}
	_add_clip(&"attack", _clip(1.0, markers, false))
	_add_clip(&"roll", _clip(1.0, {}, false))
	player.play(&"attack")
	_step(8)
	player.play(&"roll", 0.1)
	_step()
	assert_true(bridge.combat_audio._fades.is_empty(), "the bolt had already left")


func test_a_split_staff_windup_is_held_until_it_casts_or_is_cancelled() -> void:
	bridge.weapon = &"staff"
	_add_clip(&"spell_enter", _clip(0.3, {"cast:charge": 0.02, "whoosh": 0.1}, false))
	_add_clip(&"spell_cast", _clip(1.0, {"cast": 0.5}, false))
	_add_clip(&"roll", _clip(1.0, {}, false))
	player.play(&"spell_enter")
	_step(10)
	player.play(&"spell_cast")
	_step(3)
	assert_true(bridge.combat_audio._fades.is_empty(), "handing over is no cancel")
	player.play(&"roll")
	_step()
	assert_eq(bridge.combat_audio._fades.size(), 2, "the dodge still cuts hum and swing")


func _check_swing_cut_by_spell(weapon: StringName) -> void:
	bridge.weapon = weapon
	_add_clip(&"attack", _clip(1.0, {"whoosh": 0.05, "contact": 0.6}, false))
	_add_clip(&"spell_cast", _clip(1.0, {"cast": 0.5}, false))
	player.play(&"attack")
	_step(6)
	player.play(&"spell_cast", 0.1)
	_step()
	assert_eq(bridge.combat_audio._fades.size(), 1, "only spell_* to spell_* hands over")


func test_a_swing_cut_short_by_a_spell_fades_out() -> void:
	_check_swing_cut_by_spell(&"axe")


func test_a_staff_swing_cut_short_by_a_spell_fades_out() -> void:
	_check_swing_cut_by_spell(&"staff")


## Two clips of one family, the second winding up before the first released.
func _check_replaced(weapon: StringName, family: String, windup: String, release: String) -> void:
	bridge.weapon = weapon
	var first := StringName(family + "one")
	var second := StringName(family + "two")
	_add_clip(first, _clip(1.0, {windup: 0.05, release: 0.6}, false))
	_add_clip(second, _clip(1.0, {windup: 0.05, release: 0.6}, false))
	_add_clip(&"roll", _clip(1.0, {}, false))
	player.play(first)
	_step(6)
	player.play(second)
	_step(6)
	assert_eq(heard.size(), 2, "%s sounds in both clips" % windup)
	assert_eq(bridge.combat_audio._fades.size(), 1, "the replaced %s fades" % windup)
	player.play(&"roll")
	_step()
	assert_eq(bridge.combat_audio._fades.size(), 2, "a dodge then fades the new %s" % windup)


func test_a_bow_draw_replaced_by_another_fades_out() -> void:
	_check_replaced(&"bow", "bow_", "bow:draw", "bow:release")


func test_a_staff_hum_replaced_by_another_fades_out() -> void:
	_check_replaced(&"staff", "spell_", "cast:charge", "cast")


func test_a_released_attack_keeps_its_sound() -> void:
	bridge.weapon = &"bow"
	_attack_then_roll("bow:draw", "bow:release", 0.2, 14)
	assert_eq(heard, _keys([&"bow_draw", &"bow_release"]))
	assert_true(bridge.combat_audio._fades.is_empty(), "the arrow had already left")


func test_draw_that_hands_over_to_the_hold_is_not_a_cancel() -> void:
	_add_clip(&"bow_draw", _clip(0.5, {"bow:draw": 0.1}, false))
	_add_clip(&"bow_hold", _clip(1.0, {}))
	player.play(&"bow_draw")
	_step(20)
	player.play(&"bow_hold", 0.1)
	_step()
	assert_true(bridge.combat_audio._fades.is_empty())


func test_a_faded_voice_comes_back_at_full_volume() -> void:
	var pool := bridge.combat_audio
	pool.max_voices_per_sound = 1
	var voice := pool.play(&"cloth_rags_run", Vector3.ZERO)
	pool.fade_out(voice)
	await tree.physics_frame
	await tree.physics_frame
	# The prewarmed second voice is taken first, then the fading one.
	for i in 2:
		if pool.play(&"cloth_rags_run", Vector3.ZERO) == voice:
			break
	for i in 8:
		await tree.physics_frame
	assert_almost_eq(voice.volume_db, 0.0)
	assert_true(voice.playing, "the old fade must not stop the new sound")


func test_staff_hums_then_fires() -> void:
	bridge.weapon = &"staff"
	_add_clip(&"staff_bolt", _clip(0.7, {"cast:charge": 0.0, "cast": 0.32}, false))
	player.play(&"staff_bolt")
	_step(30)
	assert_eq(heard, _keys([&"staff_hum", &"cast_staff"]))
	bridge.combat_audio.on_hit_landed({"weapon": &"staff_bolt", "weight": &"medium"})
	var bolt: AudioStreamPlayer3D = bridge.combat_audio._pools[&"impact_staff_bolt"][-1]
	assert_true(bolt.playing, "the bolt's burst replaces the plain hit")


func _check_dodge(parts: Array[String], expected: Array) -> void:
	var source := PosedClipSource.new()
	bridge.source = source
	var table := SoundEventTable.from_clips(DODGES)
	for part in parts:
		var length: float = DODGES[part]["length"]
		var animation := _clip(length, {}, false)
		assert_true(table.install_clip(part, animation) > 0, "%s has events" % part)
		var at := TICK
		while at < length:
			source.show_clip(part, animation, at)
			bridge.tick(TICK)
			# The animator reports the same feet; they must not double.
			bridge.on_foot_planted(1, Vector3.ZERO)
			at += TICK
	assert_eq(heard, _keys(expected))


func test_leap_lands_once() -> void:
	_check_dodge(["leap"], [&"dodge_leap_push", &"land_stone", &"dodge_leap_land"])


func test_dash_steps_and_brakes() -> void:
	_check_dodge(
		["dash"],
		[
			&"dodge_dash_rush",
			&"foot_stone_run",
			&"scuff_stone",
			&"scuff_stone",
			&"dodge_dash_settle",
		]
	)


func test_blink_leaves_and_arrives() -> void:
	_check_dodge(["blink_out", "blink_in"], [&"dodge_blink_out", &"dodge_blink_in"])


func test_reported_steps_follow_the_ground_speed() -> void:
	bridge.source = PosedClipSource.new()
	_step()
	bridge.on_foot_planted(0, Vector3.ZERO)
	bridge.on_foot_planted(0, Vector3.ZERO)
	assert_eq(heard, _keys([&"foot_stone_walk", &"cloth_rags_walk"]), "the same foot once")
	heard.clear()
	for i in 12:
		root.position.x += 6.0 * TICK
		_step()
	bridge.on_foot_planted(1, root.position)
	assert_eq(heard, _keys([&"foot_stone_run", &"cloth_rags_run"]))
	root.position.x += 6.0
	_step()
	assert_almost_eq(bridge.step_weight.speed, 6.0, 0.01, "a blink is not running")
