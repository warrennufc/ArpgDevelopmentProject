extends SceneTree
## The tables behind spec 0009. About 20 seconds:
## godot --headless --script res://tools/design/status/status_sim.gd

const Rules := preload("res://tools/design/status/status_rules.gd")
const Maths := preload("res://scripts/combat/combat_math.gd")
const TICK := 1.0 / 60.0
## Name, class, weight, slot in gear_bases.json, slot of the class's first weapon, and the
## seconds of a basic attack that count only while the weapon has no attack data (#115).
const WEAPONS := [
	["Sparth", "warrior", "heavy", "two_hand_axe", "two_hand_axe", 0.0],
	["Hand axe", "warrior", "medium", "one_hand_axe", "two_hand_axe", 0.60],
	["Bow", "ranger", "medium", "bow", "bow", 0.0],
	["Skeans", "ranger", "light", "dagger", "bow", 0.40],
	["Staff", "mage", "medium", "staff", "staff", 0.0],
]

var s: Dictionary = Rules.load_table()
var f: Dictionary = Maths.load_tunables()


func _initialize() -> void:
	print_shares()
	print_staggers()
	print_locks()
	print_hero()
	quit()


## How big a part of a basic attack added damage makes, best roll of the best tier,
## and how many of Frost, Lightning and Chaos can count at once on four pieces.
func print_shares() -> void:
	print(
		"\n| Weapon, level | Frost: weapon mod, all four | Lightning: the same | most types at once |"
	)
	for level: int in [8, 30, 60, 85]:
		for slot: Array in [["two_hand_axe", 1.0], ["bow", 0.75], ["dagger", 0.6]]:
			var line := []
			for type: String in ["added_frost", "added_lightning"]:
				for pieces: float in [slot[1], slot[1] + 0.75]:
					var part := best_roll(type, level) * pieces
					line.append(roundi(100.0 * part / (weapon_damage(slot[0], level) + part)))
			print("%s %d: %s, %d" % [slot[0], level, line, most_types(slot, level)])


func weapon_damage(slot: String, level: int) -> float:
	var damage := 0.0
	for base: Dictionary in _json("res://data/items/gear_bases.json")["bases"]:
		if base["slot"] == slot and base["drop_level"] <= level:
			damage = (base["damage"][0] + base["damage"][1]) / 2.0
	return damage


func best_roll(id: String, level: int) -> float:
	var best := 0.0
	for mod: Dictionary in _json("res://data/items/gear_mods.json")["mods"]:
		for tier: Dictionary in mod["tiers"] if mod["id"] == id else []:
			if tier["item_level"] <= level:
				best = tier["max"]
	return best


## The first base of a kind of weapon.
func first_base(slot: String) -> Dictionary:
	for base: Dictionary in _json("res://data/items/gear_bases.json")["bases"]:
		if base["slot"] == slot:
			return base
	return {}


## Seconds of a whole basic attack, from the weapon's own attack data.
func weapon_seconds(weapon: Array) -> float:
	var path: String = first_base(weapon[3])["attack_data"]
	if not ResourceLoader.exists(path):
		return weapon[5]
	var attack: Resource = load(path)
	return float(attack.get("windup")) + float(attack.get("recovery"))


## Tries every type on the weapon, the gloves and both rings.
func most_types(slot: Array, level: int) -> int:
	var pieces: Array = [slot[1], 0.25, 0.25, 0.25]
	var ids := ["added_frost", "added_lightning", "added_chaos"]
	var types := ["frost", "lightning", "chaos"]
	var rolls: Array = ids.map(func(id: String) -> float: return best_roll(id, level))
	if slot[0] == "two_hand_axe":
		rolls[2] = 0.0
	var most := 0
	for code in 81:
		var parts := {"physical": weapon_damage(slot[0], level)}
		for i in 4:
			var pick := code / int(pow(3, i)) % 3
			parts[types[pick]] = parts.get(types[pick], 0.0) + rolls[pick] * pieces[i]
		var passing := types.filter(func(id: String) -> bool: return Rules.counts(s, parts, id))
		most = maxi(most, passing.size())
	return most


## Staggers in one fight, new bar against today's rule for elites (25% of life, 2% back a second).
func print_staggers() -> void:
	print("\n| Weapon | level | target | fight s | first stagger s | staggers | today's rule |")
	for weapon: Array in WEAPONS:
		for level: int in [1, 30, 60]:
			for who: Array in [
				["chaser", "normal"], ["bruiser", "normal"], ["chaser", "rare"], ["boss", "boss"]
			]:
				var r := stagger_fight(weapon, level, who[0], who[1])
				var line := [weapon[0], level, who, r["seconds"], r["first"], r["new"], r["old"]]
				print("%s | %d | %s | %.1f | %.1f | %d | %d" % line)


func stagger_fight(weapon: Array, level: int, role: String, rank: String) -> Dictionary:
	var hero: Dictionary = f["expected_hero"]
	var i: int = hero["levels"].find(float(level))
	var basic: Array = f["basic_attacks"][weapon[1]]["damage"]
	var pct: float = hero["main_attribute"][i] * f["attributes"]["damage_pct_per_main_attribute"]
	if weapon[1] == "mage":
		pct += hero["mage_spell_damage_pct"][i]
	var share := weapon_damage(weapon[3], 1) / weapon_damage(weapon[4], 1)
	var damage: float = (basic[0] + basic[1]) / 2.0 * share * hero["weapon"][i]
	damage *= Maths.reference_hit(f, level) / Maths.reference_hit(f, 1)
	damage *= (1.0 + pct / 100.0) * hero["skill"][i]
	damage *= Maths.average_crit_multiplier(
		hero["crit_chance_pct"][i] / 100.0, hero["crit_damage_pct"][i]
	)
	damage *= Maths.mob_taken(f, role)
	var life := Maths.mob_life(f, level, role, rank)
	var left := life
	var gap: float = weapon_seconds(weapon) / (1.0 + hero["speed_pct"][i] / 100.0)
	var status := Rules.new(rank, s, f)
	var out := {"seconds": 0.0, "first": -1.0, "new": 0, "old": 0}
	var poise := 0.0
	var old_until := -1.0
	var stagger_pct: float = first_base(weapon[3])["implicit"].get("stagger_pct", 0.0)
	var blow := {"parts": {"physical": 1.0}, "weight": weapon[2], "stagger_pct": stagger_pct}
	var now := 0.0
	var next := gap / 2.0
	while left > 0.0:
		now += TICK
		status.tick(TICK)
		poise = maxf(0.0, poise - 0.02 * TICK)
		if now < next:
			continue
		next += gap
		left -= damage
		if left > 0.0 and "stagger" in status.hit(blow):
			out["new"] += 1
			out["first"] = now if out["first"] < 0.0 else out["first"]
		if now > old_until:
			poise += damage / life
			if poise >= 0.25 and left > 0.0:
				out["old"] += 1
				poise = 0.0
				old_until = now + 1.0
	out["seconds"] = now
	return out


## Longest share of the time a target can be held if every effect is always at hand.
func print_locks() -> void:
	print("\n| Target | held, with the shared rest | without it |")
	for kind: String in ["normal", "rare", "boss", "hero"]:
		var without := s.duplicate(true)
		without["targets"][kind]["any_rest"] = 0.0
		print("%s | %.0f%% | %.0f%%" % [kind, 100.0 * held(kind, s), 100.0 * held(kind, without)])


func held(kind: String, table: Dictionary) -> float:
	var status := Rules.new(kind, table, f)
	var ticks := 0
	var total := 60 * 120
	for k in total:
		status.tick(TICK)
		status.chill_steps = int(s["chill"]["max_steps"])
		status._left["chill"] = 1.0
		(
			status
			. hit(
				{
					"parts": {"frost": 1.0, "lightning": 1.0},
					# A heavy hit would break the ice, so on enemies the worst case avoids it.
					"weight": "heavy" if kind == "hero" else "medium",
					"stuns": true,
					"freezes": true,
					"staggers": true,
				}
			)
		)
		ticks += 0 if status.is_free() else 1
	return float(ticks) / total


## A hero in a harder pack of act 4 in which every enemy deals Frost, the worst case.
func print_hero() -> void:
	print("\n| Rule for the hero | player | frozen | most in 10 s | freezes a minute | life lost |")
	var raw := s.duplicate(true)
	(
		raw["targets"]["hero"]
		. merge(
			{
				"seconds": {"freeze": 1.5, "stun": 0.4},
				"same_rest": {"freeze": 0.0, "stun": 0.0},
				"any_rest": 0.0,
				"only_heavy_attacks_hold": false,
			},
			true
		)
	)
	var as_mob := raw.duplicate(true)
	as_mob["targets"]["hero"]["same_rest"]["freeze"] = 3.0
	as_mob["targets"]["hero"]["any_rest"] = 1.0
	var tables := {"1.5 s, any Frost hit": raw, "as on enemies": as_mob, "proposed": s}
	for rule: String in tables:
		for moving: bool in [false, true]:
			var r := frost_pack(tables[rule], moving, 40)
			var line := [rule, "moves" if moving else "stands"]
			line.append_array([r["frozen"] * 100.0, r["worst"], r["count"], r["life"] * 100.0])
			print("%s | %s | %.0f%% | %.1f s | %.1f | %.0f%%" % line)


func frost_pack(table: Dictionary, moving: bool, fights: int, seed_value := 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pack: Dictionary = f["hard_pack"]["acts"]["4"]
	var avoid: Dictionary = f["hard_pack"]["moving_hero"]
	var level := 52
	var life := Maths.max_life(f, level, 58)
	var out := {"frozen": 0.0, "worst": 0.0, "count": 0.0, "life": 0.0}
	var ticks := 60 * 30
	for fight in fights:
		var status := Rules.new("hero", table, f)
		var next := []
		for m in int(pack["attackers"]):
			next.append(rng.randf_range(0.0, f["mobs"]["roles"]["chaser"]["attack_interval"]))
		var was: Array[int] = []
		for k in ticks:
			status.tick(TICK)
			for m in next.size():
				if k * TICK < next[m]:
					continue
				var role := "bruiser" if m < int(pack["bruisers"]) else "chaser"
				var every: float = f["mobs"]["roles"][role]["attack_interval"]
				next[m] += every + rng.randf_range(0.0, 0.35)
				var key := "slams_avoided_pct" if role == "bruiser" else "swings_avoided_pct"
				var pct: float = avoid[key] if role == "bruiser" else avoid[key]["warrior"]
				if moving and status.is_free() and rng.randf() < pct / 100.0:
					continue
				if not status.is_free():
					out["life"] += Maths.mob_hit(f, level, role) / life
				var blow := {"parts": {"frost": 1.0}, "freezes": true}
				blow["weight"] = "heavy" if role == "bruiser" else "medium"
				out["count"] += 1.0 if "freeze" in status.hit(blow) else 0.0
			was.append(0 if status.is_free() else 1)
		var window := 0
		for k in ticks:
			window += was[k] - (was[k - 600] if k >= 600 else 0)
			out["worst"] = maxf(out["worst"], window * TICK)
		out["frozen"] += float(was.count(1)) / ticks / fights
	out["life"] /= maxf(1.0, out["count"])
	out["count"] /= fights * 0.5
	return out


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))
