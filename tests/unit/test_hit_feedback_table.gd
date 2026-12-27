extends "res://tests/test_case.gd"
## Checks the hit feedback table (spec 0008, data/combat/hit_feedback.json):
## every row is whole, the rows agree with the values the game uses today, and
## the worst fight stays inside the limits.

const PATH := "res://data/combat/hit_feedback.json"
const FUNDAMENTALS := "res://data/balance/fundamentals.json"
const ROW := [
	"flash", "flash_seconds", "push_m", "kick_px", "kick_seconds", "particles", "dust", "mark_m"
]
const WEIGHTS := {
	"light": HitFeel.Weight.LIGHT,
	"medium": HitFeel.Weight.MEDIUM,
	"heavy": HitFeel.Weight.HEAVY,
}
const TYPES := ["physical", "fire", "frost", "lightning", "chaos"]
## Words in a sound field that the game turns into a key: the weapon's own
## impact, the creature's own blow or death, the hero's own cry, the burst of the
## damage type.
const SPOKEN := ["", "weapon", "death", "flinch", "stagger", "blow", "burst"]
const BASICS := ["warrior_axe_basic", "ranger_bow_basic", "mage_staff_basic"]

var t: Dictionary


func before_each() -> void:
	t = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func test_every_row_is_whole() -> void:
	for group: String in ["weights", "events"]:
		for key: String in t[group]:
			var row: Dictionary = t[group][key]
			for field: String in ROW:
				assert_true(row.has(field) and row[field] >= 0.0, "%s has no %s" % [key, field])
			assert_true(row.has("sound"), "%s names no sound" % key)
			assert_true(row["flash"] <= 0.45, "%s bleaches the body" % key)
	for type: String in TYPES:
		for size: String in ["normal", "overkill"]:
			var death: Dictionary = t["deaths"][type][size]
			assert_true(death["look"] != "" and death["down_seconds"] > 0.0, "%s %s" % [type, size])
	for role: String in t["roles"]:
		for field: String in ["push_share", "light", "medium", "heavy"]:
			assert_true(t["roles"][role].has(field), "%s has no %s" % [role, field])
	for case: String in t["hero_hits"]["order"]:
		if case == "untouchable":
			continue
		for field: String in ["edge", "edge_seconds", "kick_px", "blood", "reaction", "sound"]:
			assert_true(t["hero_hits"][case].has(field), "hero %s has no %s" % [case, field])


## M, 2026-12-18: 0 ms on every hit, so the table can't even hold one.
func test_nothing_can_stop_the_game() -> void:
	var words := FileAccess.get_file_as_string(PATH).replace("no hit-stop column", "")
	for word: String in ["hit_stop", "hitstop", "hit-stop", "freeze_frame", "time_scale"]:
		assert_false(words.contains(word), "%s in the table" % word)


func test_a_heavier_hit_is_bigger_in_every_layer() -> void:
	var light: Dictionary = t["weights"]["light"]
	var medium: Dictionary = t["weights"]["medium"]
	var heavy: Dictionary = t["weights"]["heavy"]
	for field: String in ["flash", "push_m", "particles"]:
		assert_true(light[field] < medium[field] and medium[field] < heavy[field], field)
	assert_eq(medium["kick_px"], 0.0, "only heavy hits move the camera")


## The game's own copies go when HitFeedback reads the table (#11). Until then
## they may not drift from it.
func test_the_game_uses_the_same_numbers() -> void:
	for key: String in WEIGHTS:
		var row: Dictionary = t["weights"][key]
		var weight: HitFeel.Weight = WEIGHTS[key]
		assert_almost_eq(HitFeel.knockback_meters(weight), row["push_m"], 0.001, key)
		assert_almost_eq(HitFeel.kick_pixels(weight), row["kick_px"], 0.001, key)
		assert_almost_eq(HitFeel.FLASH_SECONDS, row["flash_seconds"], 0.001, key)
		assert_almost_eq(BodyFlash.SECONDS, row["flash_seconds"], 0.001, key)
	assert_almost_eq(HitFeel.CRIT_MULTIPLIER, t["crit"]["push_multiplier"])
	var crit_kick := HitFeel.kick_pixels(HitFeel.Weight.HEAVY, true)
	assert_almost_eq(crit_kick, t["crit"]["kick_px_if_heavy"])
	for id: String in BASICS:
		var attack := load("res://data/skills/%s.tres" % id) as AttackData
		var row: Dictionary = t["weights"][WEIGHTS.keys()[attack.weight]]
		assert_almost_eq(attack.knockback, row["push_m"], 0.001, id)
		assert_almost_eq(attack.camera_kick_px, row["kick_px"], 0.001, id)
		if attack.burst_radius > 0.0:
			assert_almost_eq(attack.burst_knockback, t["weights"]["light"]["push_m"], 0.001, id)
	var vitals := PlayerVitals.new()
	assert_almost_eq(vitals.flinch_gap, t["hero_hits"]["flinch_gap_seconds"])
	vitals.free()
	var leap := load("res://data/dodges/warrior_leap.tres") as DodgeData
	assert_almost_eq(leap.landing_push, t["events"]["leap_land"]["push_m"])
	assert_almost_eq(leap.landing_radius, t["events"]["leap_land"]["area_m"])


func test_every_sound_exists_or_is_listed_as_missing() -> void:
	var made := CombatSfx.new().keys()
	made.append(&"hit_crit")
	var missing: Array = t["missing_sounds"]
	var used: Array[String] = []
	for group: String in ["weights", "events", "hero_hits"]:
		for row: Variant in t[group].values():
			if row is Dictionary:
				used.append(row["sound"])
	for type: String in TYPES:
		used.append(t["deaths"][type]["normal"]["sound"])
		used.append(t["deaths"][type]["overkill"]["sound"])
	for key in used:
		var known := key in SPOKEN or StringName(key) in made
		assert_true(known != (key in missing), "%s: made or missing, not both or neither" % key)
	for key: String in missing:
		assert_true(key in used, "%s is missing but nothing asks for it" % key)


func test_bodies_that_never_burst_say_so() -> void:
	assert_false(t["materials"]["person"]["bursts"], "living people never burst")
	assert_eq(t["materials"]["person"]["spray"], "blood")
	for key: String in t["materials"]:
		if key != "person":
			assert_true(t["materials"][key]["spray"] != "blood", "%s bleeds red" % key)


## The hardest mark and spray load a hero can make: seven enemies in every
## swing of the axe at the attack-speed cap, and all seven die at once.
func test_the_worst_fight_stays_inside_the_limits() -> void:
	var limits: Dictionary = t["limits"]
	var tunables: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FUNDAMENTALS))
	var axe := load("res://data/skills/warrior_axe_basic.tres") as AttackData
	var fastest := 1.0 + float(tunables["offence"]["attack_speed_cap_pct"]) / 100.0
	var life: float = limits["mark_seconds"] + limits["mark_fade_seconds"]
	var swings := ceili(life / axe.total_time(fastest))
	assert_true(swings * limits["weapon_marks_per_tick"] + 7 <= limits["marks_max"], "marks")

	var hit: Dictionary = t["weights"]["heavy"]
	var each := 0.0
	for key: String in ["overkill", "shatter", "overload"]:
		var event: Dictionary = t["events"][key]
		each = maxf(each, event["particles"] + event["dust"])
	each += hit["particles"] + hit["dust"] + t["crit"]["extra_particles"]
	var full: float = limits["full_bursts_per_tick"]
	var worst := each * full + each * (7.0 - full) * float(limits["rest_particle_share"])
	assert_true(worst <= limits["particles_max"], "%d particles in one tick" % worst)
	assert_true(limits["particle_seconds"] < axe.total_time(fastest), "sprays never pile up")

	for group: String in ["weights", "events"]:
		for row: Dictionary in t[group].values():
			assert_true(row["kick_px"] <= limits["kick_stack_px"], "kick over the cap")


## Full-screen red more than three times in a second is a seizure risk (WCAG
## 2.3.1). Seven chasers land up to seven blows a second.
func test_the_red_edge_never_strobes() -> void:
	var gap: float = t["hero_hits"]["edge_gap_seconds"]
	assert_true(ceili(1.0 / gap - 0.001) <= 3, "pulses that can start within one second")
	assert_true(gap > t["hero_hits"]["big"]["edge_seconds"], "each pulse ends before the next")


func test_the_gentle_settings_really_are_gentler() -> void:
	var gore: Dictionary = t["settings"]["gore"]
	assert_true(gore["full"]["bursts"] and gore["full"]["marks"] and gore["full"]["spray"])
	assert_false(gore["reduced"]["bursts"] or gore["reduced"]["marks"])
	assert_false(gore["off"]["bursts"] or gore["off"]["marks"] or gore["off"]["spray"])
	var calm: Dictionary = t["settings"]["flashing_reduced"]
	assert_eq(calm["pulses_max"], 1.0)
	assert_almost_eq(calm["flash_max"], t["weights"]["light"]["flash"])
