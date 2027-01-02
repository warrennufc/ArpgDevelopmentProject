extends "res://tests/test_case.gd"
## Skills move when the input lands (QA review on PR 32): the look takes the
## basic attacks' timing from their AttackData, dodges move from the first
## frame, and every keyed clip starts at 0 s.

const SKILL_DIR := "res://data/skills/"
## SkillFx look -> the AttackData that owns its gameplay timing (Spec 0002).
const BASIC_ATTACKS := {
	"warrior_basic": "warrior_axe_basic",
	"ranger_basic": "ranger_bow_basic",
	"mage_basic": "mage_staff_basic",
}
const DODGES := ["leap", "dash", "blink"]
## Swing whooshes must peak on the blow: from 50 ms before contact to one frame after.
const SWING_EARLY := 0.05
const SWING_LATE := 1.0 / 60.0
const KITS := ["warrior", "warrior_alt", "ranger", "ranger_alt", "mage", "mage_alt", "sluagh"]


func test_basic_attacks_land_on_the_attack_data_contact() -> void:
	for look_id in BASIC_ATTACKS:
		var look := load(SKILL_DIR + look_id + ".tres") as SkillFx
		var attack := load(SKILL_DIR + BASIC_ATTACKS[look_id] + ".tres") as AttackData
		assert_true(look.attack_data == attack, "%s reads %s" % [look_id, BASIC_ATTACKS[look_id]])
		assert_almost_eq(look.contact_time, attack.windup, 0.0001, look_id + " contact")
		assert_almost_eq(look.total_time, attack.total_time(), 0.0001, look_id + " total")


func test_clip_contact_pose_lands_on_the_contact_frame() -> void:
	var look := load(SKILL_DIR + "warrior_basic.tres") as SkillFx
	# The 2H cut's strike pose is keyed at 0.5 s; the attack lands at 0.25 s.
	assert_almost_eq(look.contact_time * look.play_speed(), look.clip_contact_time, 0.0001)


func test_dodges_move_on_the_first_frame() -> void:
	for dodge_id in DODGES:
		var dodge := load(SKILL_DIR + dodge_id + ".tres") as SkillFx
		assert_eq(dodge.dodge_start, 0.0, dodge_id + " should move on the first frame")
		assert_eq(dodge.phase_events()[1]["t"], 0.0, dodge_id + " move phase at 0 s")


func test_every_clip_starts_at_time_zero() -> void:
	for kit in KITS:
		var model: Node = (
			(load("res://assets/characters/%s.glb" % kit) as PackedScene).instantiate()
		)
		var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for clip in player.get_animation_list():
			var anim := player.get_animation(clip)
			var first := INF
			for track in anim.get_track_count():
				if anim.track_get_key_count(track) > 0:
					first = minf(first, anim.track_get_key_time(track, 0))
			assert_true(first < 0.001, "%s %s first key at %.4f s" % [kit, clip, first])
		model.free()


func test_swing_whoosh_peaks_on_contact() -> void:
	var dir := DirAccess.open(SKILL_DIR)
	for file in dir.get_files():
		var skill := load(SKILL_DIR + file) as SkillFx
		if skill == null or not String(skill.windup_sound).begins_with("swing"):
			continue
		for take in range(1, 6):
			var path := "res://assets/audio/sfx/%s_%d.wav" % [skill.windup_sound, take]
			if not FileAccess.file_exists(path):
				continue
			var peak := skill.windup_sound_at + _loudest_at(path)
			assert_true(
				(
					peak >= skill.contact_time - SWING_EARLY
					and peak <= skill.contact_time + SWING_LATE
				),
				(
					"%s: %s take %d peaks at %.3f s, contact %.3f s"
					% [skill.id, skill.windup_sound, take, peak, skill.contact_time]
				)
			)


## Seconds into a 16-bit PCM wav where its 10 ms loudness peaks.
func _loudest_at(path: String) -> float:
	var bytes := FileAccess.get_file_as_bytes(path)
	var rate := bytes.decode_u32(24)
	var channels := bytes.decode_u16(22)
	var at := 12
	while at + 8 <= bytes.size() and bytes.slice(at, at + 4).get_string_from_ascii() != "data":
		at += 8 + bytes.decode_u32(at + 4)
	var start := at + 8
	var frames := int(bytes.decode_u32(at + 4) / (2 * channels))
	var window := int(rate * 0.01)
	var energy := 0.0
	var best := 0.0
	var best_frame := 0
	for i in frames:
		var v := float(bytes.decode_s16(start + i * 2 * channels))
		energy += v * v
		if i >= window:
			var old := float(bytes.decode_s16(start + (i - window) * 2 * channels))
			energy -= old * old
		if energy > best:
			best = energy
			best_frame = i - window / 2
	return float(best_frame) / rate
