extends SceneTree
## Balance simulation for the core fundamentals. Prints markdown tables:
##   godot --headless --script res://tools/design/fundamentals/simulate.gd
## Add `-- --write` to put them into 04-balance-targets.md instead. The random
## numbers are seeded, so the same data always gives the same tables.
## Formulas live in combat_math.gd, tunables in fundamentals.json. The constants
## here only describe the test scenarios.

const Rules := preload("res://scripts/combat/combat_math.gd")

const DOC_PATH := "res://docs/design/fundamentals/04-balance-targets.md"
const START_MARK := "<!-- generated:start -->"
const END_MARK := "<!-- generated:end -->"
const CLASSES: Array[String] = ["warrior", "ranger", "mage"]
const ACTS: Array[String] = ["1", "2", "3", "4"]
const SEED := 20261225
const TRIALS := 100
## A share near 70% is then good to about 1.5 points; with 300 one bad draw cost 5.
const PACK_TRIALS := 1000
const BOSS_TRIALS := 20
const MAX_FIGHT_SECONDS := 600.0
const LEVEL_GAP := 5
## More targets than any pack holds: the hero hits every mob.
const ALL_TARGETS := 99
## Roles whose swings are heavy telegraphed attacks, which ignore Dodge.
const HEAVY_ROLES: Array[String] = ["bruiser", "boss"]

## Multipliers on the expected hero for the gear and skill sensitivity tables.
const EXPECTED := {}
const POOR_GEAR := {"weapon": 0.8, "attributes": 0.5, "defences": 0.6, "resistance": 0.5}
const GREAT_GEAR := {"weapon": 1.4, "attributes": 1.5, "defences": 2.0, "resistance": 1.5}
const NAKED := {"weapon": 1.0, "attributes": 0.0, "defences": 0.0, "resistance": 0.0, "regen": 0.0}

## What pack_fight has worked out, by everything it was asked with.
static var _fought := {}


func _initialize() -> void:
	var block := build_report(Rules.load_tunables())
	if "--write" in OS.get_cmdline_user_args():
		quit(0 if write_report(block) else 1)
		return
	print(block)
	quit()


static func write_report(block: String) -> bool:
	var parts := split_document(FileAccess.get_file_as_string(DOC_PATH))
	if parts.is_empty():
		printerr("No generated block found in %s" % DOC_PATH)
		return false
	var file := FileAccess.open(DOC_PATH, FileAccess.WRITE)
	file.store_string(parts[0] + START_MARK + "\n" + block + "\n" + END_MARK + parts[2])
	print("Updated %s" % DOC_PATH)
	return true


## [text before the block, the block, text after it], or empty when not found.
static func split_document(text: String) -> PackedStringArray:
	var start := text.find(START_MARK)
	var end := text.find(END_MARK)
	if start < 0 or end < start:
		return []
	var block := text.substr(start + START_MARK.length(), end - start - START_MARK.length())
	return [text.left(start), block.strip_edges(), text.substr(end + END_MARK.length())]


# --- The expected hero -------------------------------------------------------


## Reads one expected_hero row at any level, straight-line between the anchors.
static func expected(t: Dictionary, key: String, level: float) -> float:
	var levels: Array = t["expected_hero"]["levels"]
	var values: Array = t["expected_hero"][key]
	for i in range(1, levels.size()):
		if level <= levels[i]:
			return remap(level, levels[i - 1], levels[i], values[i - 1], values[i])
	return values[-1]


## Builds the numbers a fight needs. `scale` holds optional multipliers: weapon,
## attributes, defences, resistance, skill. `extra_main` adds main attribute.
static func build_hero(
	t: Dictionary, hero_class: String, level: float, scale := {}, extra_main := 0.0
) -> Dictionary:
	var attack: Dictionary = t["basic_attacks"][hero_class]
	var start: float = t["attributes"]["start_value"]
	var main: float = start + expected(t, "main_attribute", level) * scale.get("attributes", 1.0)
	main += extra_main
	var stamina: float = start + expected(t, "stamina", level) * scale.get("attributes", 1.0)
	var weapon: float = expected(t, "weapon", level) * scale.get("weapon", 1.0)
	weapon *= Rules.reference_hit(t, level) / Rules.reference_hit(t, 1.0)
	var increased := Rules.main_attribute_bonus_pct(t, main)
	if hero_class == "mage":
		increased += expected(t, "mage_spell_damage_pct", level) * scale.get("attributes", 1.0)
	var speed := expected(t, "speed_pct", level)
	var life := Rules.max_life(t, level, stamina)
	var gear: float = Rules.reference_hit(t, level) * scale.get("defences", 1.0)
	var hero := {
		"class": hero_class,
		"level": level,
		"max_life": life,
		"life": life,
		"gear_regen":
		life * expected(t, "life_regen_pct", level) / Rules.PERCENT * scale.get("regen", 1.0),
		"on_hit":
		life * expected(t, "life_on_hit_pct", level) / Rules.PERCENT * scale.get("regen", 1.0),
		"armor": 0.0,
		"dodge_rating": 0.0,
		"max_barrier": 0.0,
		"resistance_pct": expected(t, "resistance_pct", level) * scale.get("resistance", 1.0),
		"weapon_min": attack["damage"][0] * weapon,
		"weapon_max": attack["damage"][1] * weapon,
		"skill_pct": expected(t, "skill", level) * scale.get("skill", 1.0) * Rules.PERCENT,
		"bonus_pct": increased,
		"crit_chance": Rules.crit_chance(t, expected(t, "crit_chance_pct", level), 0.0, 0.0),
		"crit_damage_pct": expected(t, "crit_damage_pct", level),
		"windup": Rules.attack_time(t, attack["windup_seconds"], speed),
		"attack_time":
		Rules.attack_time(t, attack["windup_seconds"] + attack["recovery_seconds"], speed),
	}
	# Life on hit heals twice a second at most (#335).
	hero["on_hit"] *= minf(1.0, hero["attack_time"] * t["life"]["on_hit_heals_per_second_max"])
	match hero_class:
		"warrior":
			var armor: float = expected(t, "armor", level) * gear
			hero["armor"] = Rules.defence_with_attribute(t, armor, main)
		"ranger":
			var dodge: float = expected(t, "dodge", level) * gear
			hero["dodge_rating"] = Rules.defence_with_attribute(t, dodge, main)
		"mage":
			var barrier: float = expected(t, "mana_barrier", level) * gear
			hero["max_barrier"] = Rules.mana_barrier_max(t, barrier, main, life)
	hero["barrier"] = hero["max_barrier"]
	return hero


static func average_hit(hero: Dictionary) -> float:
	var rolled: float = (hero["weapon_min"] + hero["weapon_max"]) / 2.0
	var hit := Rules.hit_before_crit(rolled, hero["skill_pct"], hero["bonus_pct"])
	return hit * Rules.average_crit_multiplier(hero["crit_chance"], hero["crit_damage_pct"])


# --- Closed form -------------------------------------------------------------


## Mob life divided by damage per second.
static func quick_time_to_kill(
	t: Dictionary, hero: Dictionary, level: float, role: String, rank: String
) -> float:
	var dps: float = average_hit(hero) / hero["attack_time"]
	var taken := Rules.mob_taken(t, role)
	return Rules.mob_life(t, level, role, rank) / (dps * taken)


## (Life + Mana Barrier) divided by damage taken per second after defences.
static func quick_time_to_die(t: Dictionary, hero: Dictionary, level: float, act: String) -> float:
	var rules: Dictionary = t["acts"][act]
	var elemental: float = rules["elemental_share_pct"] / Rules.PERCENT
	var hit := Rules.mob_hit(t, level, "chaser")
	var physical := 1.0 - Rules.armor_reduction(t, hero["armor"], hit)
	var element := 1.0 - Rules.resistance_reduction(t, hero["resistance_pct"])
	var per_hit := hit * lerpf(physical, element, elemental)
	per_hit *= 1.0 - Rules.dodge_chance(t, hero["dodge_rating"], level)
	var per_second: float = (
		per_hit * rules["attackers"] / t["mobs"]["roles"]["chaser"]["attack_interval"]
	)
	per_second -= Rules.life_regen(t, hero["max_life"], hero["gear_regen"], 0.0)
	return (hero["max_life"] + hero["max_barrier"]) / per_second


# --- Event-by-event fight ----------------------------------------------------


static func make_mob(
	t: Dictionary, level: float, role: String, rank: String, rng: RandomNumberGenerator
) -> Dictionary:
	var rules: Dictionary = t["mobs"]["roles"][role]
	return {
		"level": level,
		"life": Rules.mob_life(t, level, role, rank),
		"hit": Rules.mob_hit(t, level, role, rank),
		"interval": rules["attack_interval"],
		"next_swing": rng.randf() * rules["attack_interval"],
		"taken": Rules.mob_taken(t, role),
		"heavy": role in HEAVY_ROLES,
	}


## Plays one fight, one swing at a time, until a side is dead. The hero stands
## still and avoids nothing, unless moving_hero() made them. hero_targets is how
## many mobs each attack hits (0: the hero never attacks). mobs_attack false
## gives a pure time to kill. Returns {seconds, won, life_left_pct}.
static func fight(
	t: Dictionary,
	hero_template: Dictionary,
	mobs: Array[Dictionary],
	elemental_pct: float,
	hero_targets: int,
	rng: RandomNumberGenerator,
	mobs_attack := true
) -> Dictionary:
	var hero := hero_template.duplicate()
	hero["dodge_meter"] = rng.randf()
	var now := 0.0
	var last_hit_at := 0.0
	var next_contact: float = hero["windup"] if hero_targets > 0 else INF
	while now < MAX_FIGHT_SECONDS and hero["life"] > 0.0 and not mobs.is_empty():
		var attacker := _next_attacker(mobs) if mobs_attack else {}
		var mob_time: float = attacker.get("next_swing", INF)
		var event_time := minf(next_contact, mob_time)
		_recover(t, hero, now - last_hit_at, event_time - now)
		now = event_time
		if next_contact <= mob_time:
			_hero_attack(hero, mobs, hero_targets, rng)
			next_contact += hero["attack_time"]
			continue
		attacker["next_swing"] += attacker["interval"]
		var avoided: float = hero.get(
			"slams_avoided" if attacker["heavy"] else "swings_avoided", 0.0
		)
		if avoided > 0.0 and rng.randf() < avoided:
			continue
		var type := "physical" if rng.randf() * Rules.PERCENT >= elemental_pct else "fire"
		var attack := {
			"parts": {type: attacker["hit"]},
			"attacker_level": attacker["level"],
			"ignores_dodge": attacker["heavy"],
		}
		hero = Rules.resolve_hit(t, hero, attack)
		if not hero["dodged"]:
			last_hit_at = now
	return {
		"seconds": now,
		"won": hero["life"] > 0.0,
		"life_left_pct": maxf(0.0, hero["life"]) / hero["max_life"] * Rules.PERCENT,
	}


static func _next_attacker(mobs: Array[Dictionary]) -> Dictionary:
	var first := mobs[0]
	for mob in mobs:
		if mob["next_swing"] < first["next_swing"]:
			first = mob
	return first


static func _hero_attack(
	hero: Dictionary, mobs: Array[Dictionary], targets: int, rng: RandomNumberGenerator
) -> void:
	# Life on hit heals once per attack that hits anything, not once per enemy (#335).
	if targets > 0 and not mobs.is_empty():
		hero["life"] = minf(hero["max_life"], hero["life"] + hero["on_hit"])
	for i in range(mini(targets, mobs.size()) - 1, -1, -1):
		var rolled := rng.randf_range(hero["weapon_min"], hero["weapon_max"])
		var hit := Rules.hit_before_crit(rolled, hero["skill_pct"], hero["bonus_pct"])
		if rng.randf() < hero["crit_chance"]:
			hit *= hero["crit_damage_pct"] / Rules.PERCENT
		mobs[i]["life"] -= hit * mobs[i]["taken"]
		if mobs[i]["life"] <= 0.0:
			mobs.remove_at(i)


## Life regen and Mana Barrier refill between two events.
static func _recover(t: Dictionary, hero: Dictionary, unhit: float, delta: float) -> void:
	var slow := clampf(t["life"]["unhit_seconds"] - unhit, 0.0, delta)
	var gained := Rules.life_regen(t, hero["max_life"], hero["gear_regen"], 0.0) * slow
	gained += Rules.life_regen(t, hero["max_life"], hero["gear_regen"], INF) * (delta - slow)
	hero["life"] = minf(hero["max_life"], hero["life"] + gained)
	hero["barrier"] = Rules.mana_barrier_refill(
		t, hero["barrier"], hero["max_barrier"], unhit + delta, delta
	)


static func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	return rng


## Average simulated seconds to kill one mob, crits and overkill included.
static func time_to_kill(
	t: Dictionary, hero: Dictionary, level: float, role: String, rank: String
) -> float:
	var rng := _rng()
	var trials := BOSS_TRIALS if role == "boss" else TRIALS
	var total := 0.0
	for i in trials:
		var mobs: Array[Dictionary] = [make_mob(t, level, role, rank, rng)]
		total += fight(t, hero, mobs, 0.0, 1, rng, false)["seconds"]
	return total / trials


## Seconds until a hero who does nothing dies to the act's usual number of
## chasers: {"average": s, "unlucky": the worst 1 in 10}.
## With a bruiser, one chaser is swapped for it.
static func time_to_die(
	t: Dictionary, hero: Dictionary, level: float, act: String, with_bruiser := false
) -> Dictionary:
	var rng := _rng()
	var times: Array[float] = []
	for i in TRIALS:
		var mobs := _pack(t, level, act, rng)
		if with_bruiser:
			mobs[0] = make_mob(t, level, "bruiser", "normal", rng)
		times.append(fight(t, hero, mobs, _elemental(t, act), 0, rng)["seconds"])
	times.sort()
	return {"average": _average(times), "unlucky": times[TRIALS / 10]}


## The hero trades blows with the same pack without moving or dodging,
## unless moving_hero() made them:
## {"won_pct", "life_left_pct" (average over wins and losses), "seconds"}.
## The random numbers are seeded, so the same question has one answer: it is worked out
## once. The tests and the tables ask for nearly the same fights (#310).
static func pack_fight(
	t: Dictionary, hero: Dictionary, level: float, act: String, targets: int, hard := false
) -> Dictionary:
	var asked := var_to_bytes([t, hero, level, act, targets, hard])
	if not _fought.has(asked):
		_fought[asked] = _pack_fight(t, hero, level, act, targets, hard)
		(_fought[asked] as Dictionary).make_read_only()
	return _fought[asked]


static func _pack_fight(
	t: Dictionary, hero: Dictionary, level: float, act: String, targets: int, hard: bool
) -> Dictionary:
	var rng := _rng()
	var won := 0
	var life := 0.0
	var seconds := 0.0
	for i in PACK_TRIALS:
		var mobs := hard_pack(t, level, act, rng) if hard else _pack(t, level, act, rng)
		var result := fight(t, hero, mobs, _elemental(t, act), targets, rng)
		won += int(result["won"])
		life += result["life_left_pct"]
		seconds += result["seconds"]
	return {
		"won_pct": Rules.PERCENT * won / PACK_TRIALS,
		"life_left_pct": life / PACK_TRIALS,
		"seconds": seconds / PACK_TRIALS,
	}


## The act's attacker count; a half attacker is there every other fight.
static func _pack(
	t: Dictionary, level: float, act: String, rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var attackers: float = t["acts"][act]["attackers"]
	var count := floori(attackers) + int(rng.randf() < attackers - floorf(attackers))
	var mobs: Array[Dictionary] = []
	for i in count:
		mobs.append(make_mob(t, level, "chaser", "normal", rng))
	return mobs


## A harder pack: the same mobs and hits, but more of them, with bruisers.
## Bruisers come last because the hero hits the front of the list first: chasers
## hurt more for the life they have, so a good player clears them first.
static func hard_pack(
	t: Dictionary, level: float, act: String, rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var pack: Dictionary = t["hard_pack"]["acts"][act]
	var mobs: Array[Dictionary] = []
	var chasers: float = pack["attackers"] - pack["bruisers"]
	for i in int(pack["attackers"]):
		var role := "chaser" if i < chasers else "bruiser"
		mobs.append(make_mob(t, level, role, "normal", rng))
	return mobs


## A hero who moves: steps out of most slams and some ordinary swings, and gives
## up part of their attacking time to do it. A clumsy one is caught by more slams.
static func moving_hero(t: Dictionary, hero: Dictionary, clumsy := false) -> Dictionary:
	var moving: Dictionary = t["hard_pack"]["moving_hero"]
	var result := hero.duplicate()
	var swings: float = moving["swings_avoided_pct"][hero["class"]]
	result["attack_time"] /= moving["attacking_time_pct"] / Rules.PERCENT
	result["swings_avoided"] = swings / Rules.PERCENT
	var slams: float = moving["clumsy_slams_avoided_pct" if clumsy else "slams_avoided_pct"]
	result["slams_avoided"] = slams / Rules.PERCENT
	return result


static func _elemental(t: Dictionary, act: String) -> float:
	return t["acts"][act]["elemental_share_pct"]


static func _average(values: Array[float]) -> float:
	var total := 0.0
	for value in values:
		total += value
	return total / values.size()


## Middle level of an act, where the per-act tables are taken.
static func middle_level(t: Dictionary, act: String) -> float:
	var levels: Array = t["acts"][act]["levels"]
	return ceilf((levels[0] + levels[1]) / 2.0)


# --- Report ------------------------------------------------------------------


static func build_report(t: Dictionary) -> String:
	var sections: PackedStringArray = [
		"_Generated by `tools/design/fundamentals/simulate.gd`. Do not edit by hand._",
		_hero_table(t),
		_kill_table(t),
		_die_table(t),
		_pack_table(t),
		_hard_pack_table(t),
		_level_gap_table(t),
		_naked_table(t),
		_sensitivity_table(t),
		_spread_table(t),
		_points_table(t),
		_telegraph_table(t),
		_xp_table(t),
		_low_mob_table(t),
		_strength_table(t),
		_streak_table(t),
	]
	return "\n\n".join(sections)


static func _table(title: String, note: String, header: Array, rows: Array) -> String:
	var lines: PackedStringArray = ["### " + title, "", note, "", _row(header)]
	lines.append("|" + " --- |".repeat(header.size()))
	for row: Array in rows:
		lines.append(_row(row))
	return "\n".join(lines)


static func _row(cells: Array) -> String:
	return "| " + " | ".join(PackedStringArray(cells)) + " |"


static func _seconds(value: float) -> String:
	return "%.1f s" % value


static func _percent(fraction: float) -> String:
	return "%.0f%%" % (fraction * Rules.PERCENT)


static func _target(t: Dictionary, key: String, act: String) -> String:
	var band: Array = t["targets"][key][act]
	return "%s to %s s" % [_short(band[0]), _short(band[1])]


static func _short(value: float) -> String:
	return String.num(value, 1).trim_suffix(".0")


static func _act_name(t: Dictionary, act: String) -> String:
	return "%s (level %d)" % [act, middle_level(t, act)]


static func _hero_table(t: Dictionary) -> String:
	var rows := []
	for level: float in t["expected_hero"]["levels"]:
		if level > t["levelling"]["story_end_level"]:
			continue
		var warrior := build_hero(t, "warrior", level)
		var ranger := build_hero(t, "ranger", level)
		var mage := build_hero(t, "mage", level)
		var hit := Rules.mob_hit(t, level, "chaser")
		var dps: Array[String] = []
		for hero: Dictionary in [warrior, ranger, mage]:
			dps.append("%.0f" % (average_hit(hero) / hero["attack_time"]))
		(
			rows
			. append(
				[
					"%d" % level,
					"%.0f" % warrior["max_life"],
					" / ".join(dps),
					_percent(Rules.armor_reduction(t, warrior["armor"], hit)),
					_percent(Rules.dodge_chance(t, ranger["dodge_rating"], level)),
					_percent(mage["max_barrier"] / mage["max_life"]),
					"%.0f" % Rules.mob_life(t, level, "chaser"),
					"%.0f" % hit,
				]
			)
		)
	return _table(
		"The hero these tables assume",
		"An average hero in the gear they are likely to have. Source: `expected_hero`.",
		[
			"Level",
			"Life",
			"Damage per second, Warrior / Ranger / Mage",
			"Warrior: Physical removed",
			"Ranger: hits dodged",
			"Mage: barrier, share of life",
			"Chaser life",
			"Chaser hit",
		],
		rows
	)


static func _kill_table(t: Dictionary) -> String:
	var rows := []
	for act in ACTS:
		var level := middle_level(t, act)
		for hero_class in CLASSES:
			var hero := build_hero(t, hero_class, level)
			var row := [_act_name(t, act), hero_class.capitalize()]
			row.append(_seconds(quick_time_to_kill(t, hero, level, "chaser", "normal")))
			for rank in ["normal", "magic", "rare"]:
				row.append(_seconds(time_to_kill(t, hero, level, "chaser", rank)))
			row.append("%.0f s" % time_to_kill(t, hero, level, "boss", "boss"))
			row.append(_target(t, "normal_time_to_kill_seconds", act))
			row.append(_target(t, "boss_time_to_kill_seconds", act))
			rows.append(row)
	return _table(
		"Time to kill one mob",
		(
			"Hero attacks without pause. The quick column is life / damage per second; "
			+ "the others are simulated swing by swing with damage rolls and crits."
		),
		[
			"Act",
			"Class",
			"Normal, quick",
			"Normal",
			"Magic",
			"Rare",
			"Boss",
			"Normal target",
			"Boss target",
		],
		rows
	)


static func _die_table(t: Dictionary) -> String:
	var rows := []
	for act in ACTS:
		var level := middle_level(t, act)
		var averages: Array[float] = []
		for hero_class in CLASSES:
			var hero := build_hero(t, hero_class, level)
			var result := time_to_die(t, hero, level, act)
			averages.append(result["average"])
			var row := [_act_name(t, act), hero_class.capitalize()]
			row.append(_seconds(quick_time_to_die(t, hero, level, act)))
			row.append(_seconds(result["average"]))
			row.append(_seconds(result["unlucky"]))
			row.append(_seconds(time_to_die(t, hero, level, act, true)["average"]))
			row.append(_target(t, "stand_still_time_to_die_seconds", act))
			rows.append(row)
		rows[-1].append("%.2fx" % (averages.max() / averages.min()))
		rows[-2].append("")
		rows[-3].append("")
	return _table(
		"Time to die standing still",
		(
			"Hero does nothing while the act's usual number of chasers attack. "
			+ "Unlucky is the worst 1 in 10. With a bruiser: one chaser "
			+ "is swapped for one, and its heavy hits ignore Dodge. Spread is safest class over weakest."
		),
		["Act", "Class", "Quick", "Simulated", "Unlucky", "With a bruiser", "Target", "Spread"],
		rows
	)


static func _pack_table(t: Dictionary) -> String:
	var rows := []
	for act in ACTS:
		var level := middle_level(t, act)
		for hero_class in CLASSES:
			var hero := build_hero(t, hero_class, level)
			var row := [_act_name(t, act), hero_class.capitalize()]
			for targets in [1, 2, 4]:
				var result := pack_fight(t, hero, level, act, targets)
				row.append(
					"%.0f%% (%.0f%% life left)" % [result["won_pct"], result["life_left_pct"]]
				)
			rows.append(row)
	return _table(
		"Trading blows with a pack",
		"Same pack, hero attacks but never moves or dodges. Share of fights won.",
		["Act", "Class", "Hits 1 mob", "Hits 2 mobs", "Hits all"],
		rows
	)


static func _hard_pack_table(t: Dictionary) -> String:
	var rows := []
	for act in ACTS:
		var level := middle_level(t, act)
		for hero_class in CLASSES:
			var hero := build_hero(t, hero_class, level)
			var mover := moving_hero(t, hero)
			var row := [_act_name(t, act), hero_class.capitalize()]
			for targets in [1, 2, 4, ALL_TARGETS]:
				row.append("%.0f%%" % pack_fight(t, hero, level, act, targets, true)["won_pct"])
			for targets in [1, 2, 3]:
				var result := pack_fight(t, mover, level, act, targets, true)
				row.append(
					"%.0f%% (%.0f%% life left)" % [result["won_pct"], result["life_left_pct"]]
				)
			var clumsy := moving_hero(t, hero, true)
			row.append("%.0f%%" % pack_fight(t, clumsy, level, act, 3, true)["won_pct"])
			rows.append(row)
	var packs: PackedStringArray = []
	for act in ACTS:
		var pack: Dictionary = t["hard_pack"]["acts"][act]
		packs.append("%d in act %s (%d bruisers)" % [pack["attackers"], act, pack["bruisers"]])
	var moving: Dictionary = t["hard_pack"]["moving_hero"]
	var facts := [", ".join(packs), moving["attacking_time_pct"]]
	facts += moving["swings_avoided_pct"].values() + [moving["slams_avoided_pct"]]
	facts.append(moving["clumsy_slams_avoided_pct"])
	return _table(
		"Trading blows with a harder pack",
		(
			(
				"Attackers: %s. Every hit is the same size as before. "
				+ "Share of fights won, chasers killed first. **Stands** never moves or dodges. "
				+ "**Moves** attacks %d%% of the time, avoids %d%% (Warrior), %d%% (Ranger) or "
				+ "%d%% (Mage) of ordinary swings, and %d%% of slams. "
				+ "**Clumsy** avoids only %d%% of slams."
			)
			% facts
		),
		[
			"Act",
			"Class",
			"Stands, hits 1",
			"Stands, hits 2",
			"Stands, hits 4",
			"Stands, hits all",
			"Moves, hits 1",
			"Moves, hits 2",
			"Moves, hits 3",
			"Clumsy, hits 3",
		],
		rows
	)


## Class-average {"kill", "boss", "die"} for a hero in a zone.
static func _class_average(
	t: Dictionary, hero_level: float, zone_level: float, act: String, scale: Dictionary
) -> Dictionary:
	var kill: Array[float] = []
	var boss: Array[float] = []
	var die: Array[float] = []
	for hero_class in CLASSES:
		var hero := build_hero(t, hero_class, hero_level, scale)
		kill.append(time_to_kill(t, hero, zone_level, "chaser", "normal"))
		boss.append(quick_time_to_kill(t, hero, zone_level, "boss", "boss"))
		die.append(time_to_die(t, hero, zone_level, act)["average"])
	return {"kill": _average(kill), "boss": _average(boss), "die": _average(die)}


static func _outcome_cells(result: Dictionary) -> Array:
	return [_seconds(result["kill"]), "%.0f s" % result["boss"], _seconds(result["die"])]


static func _level_gap_table(t: Dictionary) -> String:
	var rows := []
	for act in ACTS:
		var zone := middle_level(t, act)
		for gap in [-LEVEL_GAP, 0, LEVEL_GAP]:
			var hero_level: float = zone + gap
			var row := [_act_name(t, act), "%d (%+d)" % [hero_level, gap] if gap else "%d" % zone]
			row += _outcome_cells(_class_average(t, hero_level, zone, act, EXPECTED))
			rows.append(row)
	return _table(
		"Too low or too high for the zone",
		"Average of the three classes. The zone never changes; the hero's level does.",
		["Act and zone", "Hero level", "Kill a normal", "Kill the boss", "Die"],
		rows
	)


static func _naked_table(t: Dictionary) -> String:
	var rows := []
	for act in ACTS:
		var level := middle_level(t, act)
		for scale: Array in [["Expected gear", EXPECTED], ["Only a plain weapon", NAKED]]:
			var row := [_act_name(t, act), scale[0]]
			row += _outcome_cells(_class_average(t, level, level, act, scale[1]))
			rows.append(row)
	return _table(
		"Naked hero",
		"On-level weapon only: no armour, attributes or resistance. Skills, crit and speed stay.",
		["Act", "Hero", "Kill a normal", "Kill the boss", "Die"],
		rows
	)


static func _sensitivity_table(t: Dictionary) -> String:
	var cases := [
		["Expected", EXPECTED],
		["Skills at half budget", {"skill": 0.5}],
		["Skills at 1.5x budget", {"skill": 1.5}],
		["Poor gear", POOR_GEAR],
		["Great gear", GREAT_GEAR],
		["Great gear and 1.5x skills", GREAT_GEAR.merged({"skill": 1.5})],
	]
	var rows := []
	for act: String in ["2", "4"]:
		var level := middle_level(t, act)
		for case: Array in cases:
			var row := [_act_name(t, act), case[0]]
			row += _outcome_cells(_class_average(t, level, level, act, case[1]))
			rows.append(row)
	return _table(
		"What if skills or gear miss the budget",
		(
			"Average of the three classes. Poor gear is %s. Great gear is %s."
			% [_scale_note(POOR_GEAR), _scale_note(GREAT_GEAR)]
		),
		["Act", "Case", "Kill a normal", "Kill the boss", "Die"],
		rows
	)


static func _spread_table(t: Dictionary) -> String:
	var rows := []
	for act in ACTS:
		for case: Array in [["Average", EXPECTED], ["Great", GREAT_GEAR]]:
			var times := class_times_to_die(t, act, case[1])
			var row := [_act_name(t, act), case[0]]
			for seconds in times:
				row.append(_seconds(seconds))
			row.append("%.2fx" % (times.max() / times.min()))
			rows.append(row)
	return _table(
		"Class by class: average against great gear",
		"Standing still, as above. Great gear is the same as in the table before this one.",
		["Act", "Gear", "Warrior", "Ranger", "Mage", "Safest over weakest"],
		rows
	)


## Quick time to die per class, in CLASSES order, at the middle of an act.
static func class_times_to_die(t: Dictionary, act: String, scale: Dictionary) -> Array[float]:
	var level := middle_level(t, act)
	var times: Array[float] = []
	for hero_class in CLASSES:
		times.append(quick_time_to_die(t, build_hero(t, hero_class, level, scale), level, act))
	return times


## What 10 more points are worth to the expected hero.
static func _points_table(t: Dictionary) -> String:
	var rows := []
	for level: float in [1.0, 30.0, 60.0]:
		var stamina: float = t["attributes"]["start_value"] + expected(t, "stamina", level)
		var life_gain := (
			Rules.max_life(t, level, stamina + 10.0) / Rules.max_life(t, level, stamina)
		)
		var act := "1" if level < 15.0 else ("2" if level <= 30.0 else "4")
		for hero_class in CLASSES:
			var hero := build_hero(t, hero_class, level)
			var better := build_hero(t, hero_class, level, {}, 10.0)
			var lasts := (
				quick_time_to_die(t, better, level, act) / quick_time_to_die(t, hero, level, act)
			)
			(
				rows
				. append(
					[
						"%d" % level,
						hero_class.capitalize(),
						(
							"+%.1f%%"
							% ((average_hit(better) / average_hit(hero) - 1.0) * Rules.PERCENT)
						),
						"+%.1f%%" % ((lasts - 1.0) * Rules.PERCENT),
						"+%.1f%%" % ((life_gain - 1.0) * Rules.PERCENT),
					]
				)
			)
	return _table(
		"What 10 more points are worth",
		"On top of the average hero's gear. Main attribute is Strength, Agility or Intellect.",
		[
			"Level",
			"Class",
			"+10 main: damage",
			"+10 main: time to die",
			"+10 Stamina: life",
		],
		rows
	)


static func _scale_note(scale: Dictionary) -> String:
	var parts: PackedStringArray = []
	for key: String in scale:
		parts.append("%s x%.1f" % [key, scale[key]])
	return ", ".join(parts)


static func _telegraph_table(t: Dictionary) -> String:
	var story_end: float = t["levelling"]["story_end_level"]
	var kinds := [
		["swarmer", "normal"],
		["ranged", "normal"],
		["chaser", "normal"],
		["chaser", "magic"],
		["chaser", "rare"],
		["bruiser", "normal"],
		["boss", "boss"],
	]
	var rows := []
	for kind: Array in kinds:
		var label: String = kind[0] if kind[0] == kind[1] else "%s %s" % [kind[1], kind[0]]
		var row := [label.capitalize()]
		for level in [1.0, 30.0, story_end]:
			var hit := Rules.mob_hit(t, level, kind[0], kind[1])
			var warn := " (telegraph)" if Rules.needs_telegraph(t, hit, level) else ""
			row.append("%.1f%%%s" % [hit / Rules.base_life(t, level) * Rules.PERCENT, warn])
		rows.append(row)
	return _table(
		"One hit as a share of a hero's base life",
		(
			"Over %d%% the attack must be telegraphed (issue #6)."
			% t["mobs"]["telegraph_above_pct_of_base_life"]
		),
		["Mob", "Level 1", "Level 30", "Level %d" % story_end],
		rows
	)


static func _xp_table(t: Dictionary) -> String:
	var rows := []
	var total_kills := 0.0
	var total_hours := 0.0
	for act in ACTS:
		var levels: Array = t["acts"][act]["levels"]
		var hours := Rules.hours_between(t, levels[0], levels[1])
		var kills: float = hours * 60.0 * t["levelling"]["campaign_kills_per_minute"]
		total_kills += kills
		total_hours += hours
		rows.append(["%s" % act, "%d to %d" % levels, "%.0f" % kills, "%.1f h" % hours])
	rows.append(
		(
			["Story", "1 to %d" % t["levelling"]["story_end_level"], "%.0f" % total_kills]
			+ ["%.1f h" % total_hours]
		)
	)
	return _table(
		"Hours per act",
		(
			"At %d normal-kill equivalents a minute, walking and looting included."
			% t["levelling"]["campaign_kills_per_minute"]
		),
		["Act", "Levels", "Kills", "Time"],
		rows
	)


static func _low_mob_table(t: Dictionary) -> String:
	var hero_level: int = t["levelling"]["story_end_level"]
	var rows := []
	for gap: int in [3, 4, 5, 6, 7, 8, 9, 15]:
		rows.append(["%d" % gap, _percent(Rules.xp_share(t, hero_level, hero_level - gap))])
	return _table(
		"XP from mobs below your level",
		"Share of the mob's normal XP. Mobs above your level give no bonus.",
		["Levels below you", "XP kept"],
		rows
	)


static func _strength_table(t: Dictionary) -> String:
	var points := 50.0
	var old_flat := 2.0
	var rows := []
	for level: float in [1.0, 15.0, 30.0, 60.0]:
		var hit := Rules.reference_hit(t, level)
		var gear: float = expected(t, "armor", level) * hit
		var start: float = t["attributes"]["start_value"]
		var new_armor := Rules.defence_with_attribute(t, gear, start + points)
		(
			rows
			. append(
				[
					"%d" % level,
					_percent(Rules.armor_reduction(t, gear, hit)),
					_percent(Rules.armor_reduction(t, gear + points * old_flat, hit)),
					_percent(Rules.armor_reduction(t, new_armor, hit)),
				]
			)
		)
	return _table(
		"What +50 Strength does to Physical damage removed",
		"Spec 0005's flat +2 Armor per point against this spec's percent.",
		["Level", "Without it", "Old rule: +2 Armor a point", "New rule: percent"],
		rows
	)


static func _streak_table(t: Dictionary) -> String:
	var cap: float = t["defences"]["curve_cap_pct"] / Rules.PERCENT
	var rows := []
	for chance: float in [0.1, 0.2, 0.3, 0.4, 0.5, cap]:
		rows.append([_percent(chance), "%d" % Rules.longest_hit_streak(chance)])
	return _table(
		"Dodge streak protection",
		"The most dodgeable hits that can land in a row.",
		["Dodge chance", "Longest streak of hits"],
		rows
	)
