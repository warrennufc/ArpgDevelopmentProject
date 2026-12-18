extends "res://tests/test_case.gd"

const SKILL_DIR := "res://data/skills/"
const ALPHA_SKILLS := [
	"warrior_basic",
	"sundering_strike",
	"leap",
	"ranger_basic",
	"blast_shot",
	"dash",
	"mage_basic",
	"fireball",
	"blink",
	"warrior_basic_1h",
	"ranger_basic_daggers",
	"blast_shot_daggers",
	"mage_basic_wand",
]
## Every setup of a class must carry the same skill actions.
const SETUP_ACTIONS := {
	"warrior_alt": ["idle", "attack_basic", "sundering_strike", "dodge"],
	"ranger_alt": ["idle", "attack_basic", "blast_shot", "dodge"],
	"mage_alt": ["idle", "attack_basic", "fireball", "dodge"],
}
const SHOWCASE := "res://scenes/dev/skill_showcase.tscn"


func _skill(skill_id: String) -> SkillFx:
	return load(SKILL_DIR + skill_id + ".tres") as SkillFx


func test_every_alpha_skill_has_valid_fx_data() -> void:
	for skill_id in ALPHA_SKILLS:
		var skill := _skill(skill_id)
		assert_not_null(skill, "%s.tres should load as SkillFx" % skill_id)
		if skill == null:
			continue
		assert_eq(String(skill.id), skill_id, "id should match the file name")
		var problems := skill.validate()
		assert_true(problems.is_empty(), ", ".join(problems))


func test_every_skill_sound_exists() -> void:
	for skill_id in ALPHA_SKILLS:
		var skill := _skill(skill_id)
		for sound: StringName in [
			skill.windup_sound,
			skill.release_sound,
			skill.travel_sound,
			skill.impact_sound,
			skill.land_sound,
		]:
			if sound != &"":
				assert_true(SfxBank.has_sound(sound), "%s: missing sound %s" % [skill_id, sound])


func test_hit_sounds_have_variants_that_do_not_repeat() -> void:
	var stream := SfxBank.stream(&"axe_hit") as AudioStreamRandomizer
	assert_not_null(stream, "axe_hit should load as a randomizer")
	if stream:
		assert_true(stream.streams_count >= 3, "hit sounds need 3-5 variants")
		assert_eq(stream.playback_mode, AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS)


func test_every_skill_animation_is_keyed_on_its_character() -> void:
	for skill_id in ALPHA_SKILLS:
		var skill := _skill(skill_id)
		var scene: PackedScene = load("res://assets/characters/%s.glb" % skill.character)
		var model := scene.instantiate()
		var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		assert_true(
			anim != null and anim.has_animation(skill.animation),
			"%s needs animation %s on %s" % [skill_id, skill.animation, skill.character]
		)
		if anim != null and anim.has_animation(skill.animation):
			var length := anim.get_animation(skill.animation).length
			assert_almost_eq(length, skill.total_time, 0.05, "%s animation length" % skill_id)
		model.free()


func test_second_weapon_setups_have_every_action() -> void:
	for setup: String in SETUP_ACTIONS:
		var model: Node = load("res://assets/characters/%s.glb" % setup).instantiate()
		var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for action: String in SETUP_ACTIONS[setup]:
			assert_true(anim.has_animation(action), "%s needs %s" % [setup, action])
		model.free()


func test_fx_sockets_find_their_bones() -> void:
	for model_name in [
		"warrior", "ranger", "mage", "warrior_alt", "ranger_alt", "mage_alt", "sluagh"
	]:
		var model: Node = load("res://assets/characters/%s.glb" % model_name).instantiate()
		var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
		for bone: String in FxActor.BONE_ALIAS.values():
			assert_true(skeleton.find_bone(bone) >= 0, "%s lacks bone %s" % [model_name, bone])
		model.free()


func test_enemy_has_reaction_animations() -> void:
	var model: Node = load("res://assets/characters/sluagh.glb").instantiate()
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for name in ["idle", "hit_light", "hit_heavy", "death"]:
		assert_true(anim.has_animation(name), "sluagh needs %s" % name)
	model.free()


func test_hit_stop_follows_weight_and_crit_rules() -> void:
	var light := HitFeel.hit_stop_seconds(HitFeel.Weight.LIGHT)
	var medium := HitFeel.hit_stop_seconds(HitFeel.Weight.MEDIUM)
	var heavy := HitFeel.hit_stop_seconds(HitFeel.Weight.HEAVY)
	assert_true(light >= 0.03 and light <= 0.04, "light 30-40 ms, got %s" % light)
	assert_true(medium >= 0.05 and medium <= 0.06, "medium 50-60 ms, got %s" % medium)
	assert_true(heavy >= 0.08 and heavy <= 0.1, "heavy 80-100 ms, got %s" % heavy)
	assert_almost_eq(HitFeel.hit_stop_seconds(HitFeel.Weight.MEDIUM, true), medium * 1.5)
	assert_almost_eq(
		HitFeel.hit_stop_seconds(HitFeel.Weight.HEAVY, true, true), HitFeel.CROWD_HIT_STOP_CAP
	)


func test_crowd_hit_stop_uses_largest_and_caps() -> void:
	assert_almost_eq(HitFeel.crowd_hit_stop([0.03, 0.09, 0.05]), 0.09)
	assert_almost_eq(HitFeel.crowd_hit_stop([0.2, 0.3]), 0.12)


func test_knockback_and_shake_by_weight() -> void:
	assert_almost_eq(HitFeel.knockback_meters(HitFeel.Weight.LIGHT), 0.2)
	assert_almost_eq(HitFeel.knockback_meters(HitFeel.Weight.MEDIUM), 0.5)
	assert_almost_eq(HitFeel.knockback_meters(HitFeel.Weight.HEAVY), 1.0)
	assert_eq(HitFeel.kick_pixels(HitFeel.Weight.MEDIUM, true), 0.0, "no shake below heavy")
	assert_true(HitFeel.kick_pixels(HitFeel.Weight.HEAVY) > 0.0, "heavy hits kick the camera")


func test_vfx_colours_keep_reserved_signals_free() -> void:
	for type: HitFeel.DamageType in HitFeel.DAMAGE_COLOR:
		var color := HitFeel.damage_color(type)
		assert_true(_distance(color, HitFeel.HOSTILE_GREEN) > 0.35, "%s too close to green" % type)
		assert_true(_distance(color, HitFeel.TELEGRAPH_RED) > 0.25, "%s too close to red" % type)


func test_phase_events_run_in_order() -> void:
	var events := _skill("fireball").phase_events(0.5)
	var phases: Array = events.map(func(e: Dictionary) -> StringName: return e["phase"])
	assert_eq(phases, [&"windup", &"release", &"impact", &"linger_end", &"end"])
	for i in range(1, events.size()):
		assert_true(events[i]["t"] >= events[i - 1]["t"], "phase times must not go backwards")
	var dodge: Array = _skill("leap").phase_events().map(
		func(e: Dictionary) -> StringName: return e["phase"]
	)
	assert_eq(dodge, [&"windup", &"move", &"land", &"end"])


func test_every_status_effect_has_a_look() -> void:
	for status in [
		"stagger",
		"bleed",
		"ignite",
		"chill",
		"freeze",
		"shatter",
		"shock",
		"stun",
		"blind",
		"wither",
		"overload",
	]:
		assert_true(StatusFx.has_preset(StringName(status)), "%s needs a visible state" % status)


func test_showcase_plays_a_skill_without_errors() -> void:
	var stage: Node = load(SHOWCASE).instantiate()
	stage.sequence = &"none"
	tree.root.add_child(stage)
	await tree.process_frame
	var hero: FxActor = stage._spawn(stage.CHARACTERS[&"warrior"], Vector3.ZERO)
	var target: FxActor = stage._spawn(stage.ENEMY, Vector3(0, 0, -1.6))
	var landed := []
	stage.fx.hit_landed.connect(func(event: Dictionary) -> void: landed.append(event))
	stage.fx.perform(_skill("sundering_strike"), hero, target)
	await tree.create_timer(1.2).timeout
	assert_eq(landed.size(), 1, "the strike should land exactly once")
	if landed.size() == 1:
		assert_eq(landed[0]["weight"], HitFeel.Weight.HEAVY)
	# Stop sounds still ringing so the audio server lets go of their streams
	# before the runner quits (otherwise they show as leaks at exit).
	for player in stage.find_children("*", "AudioStreamPlayer3D", true, false):
		(player as AudioStreamPlayer3D).stop()
	stage.queue_free()
	await tree.process_frame
	await tree.process_frame
	SfxBank.clear_cache()


func _distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
