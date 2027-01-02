# gdlint: disable=max-public-methods
extends "res://tests/test_case.gd"
## Pins the core fundamentals (docs/design/fundamentals/): formulas against
## hand-computed values, the balance targets against the simulation, and the
## generated tables in 04-balance-targets.md against the data.

const Rules := preload("res://scripts/combat/combat_math.gd")
const Sim := preload("res://tools/design/fundamentals/simulate.gd")
const ACTS := ["1", "2", "3", "4"]
const CLASSES := ["warrior", "ranger", "mage"]

var t: Dictionary


func before_each() -> void:
	t = Rules.load_tunables()


# --- Attributes and attacker ---


func test_reference_hit_and_life() -> void:
	assert_almost_eq(Rules.reference_hit(t, 1), 10.0)
	assert_almost_eq(Rules.reference_hit(t, 2), 10.4)
	assert_almost_eq(Rules.reference_hit(t, 60), 101.15, 0.01)
	assert_almost_eq(Rules.max_life(t, 1, 10), 100.0, 0.001, "level 1 matches spec 0005")
	assert_almost_eq(Rules.max_life(t, 1, 30), 120.0)
	assert_almost_eq(Rules.max_life(t, 60, 64), 1557.7, 0.1)
	assert_almost_eq(Rules.max_life(t, 1, 4), 100.0, 0.001, "below the start value costs nothing")


func test_attribute_bonuses_count_points_above_ten() -> void:
	assert_almost_eq(Rules.main_attribute_bonus_pct(t, 10), 0.0)
	assert_almost_eq(Rules.main_attribute_bonus_pct(t, 60), 25.0)
	assert_almost_eq(Rules.defence_with_attribute(t, 200, 10), 200.0)
	assert_almost_eq(Rules.defence_with_attribute(t, 200, 50), 220.0)


func test_attacker_pipeline() -> void:
	assert_almost_eq(Rules.hit_before_crit(18, 100, 0), 18.0, 0.001, "level 1 axe, spec 0002")
	assert_almost_eq(Rules.hit_before_crit(20, 150, 50, [20.0]), 54.0)
	assert_almost_eq(Rules.crit_chance(t, 5, 100, 3), 0.13)
	assert_almost_eq(Rules.crit_chance(t, 50, 100, 0), 0.75, 0.001, "crit cap")
	assert_almost_eq(Rules.average_crit_multiplier(0.05, 150), 1.025)


func test_speed_and_cooldown_caps() -> void:
	assert_almost_eq(Rules.attack_time(t, 0.85, 20), 0.70833)
	assert_almost_eq(Rules.attack_time(t, 0.85, 200), 0.85 / 1.75)
	assert_almost_eq(Rules.cast_time(t, 0.7, 200), 0.4)
	assert_almost_eq(Rules.move_speed(t, 6, 80), 9.0)
	assert_almost_eq(Rules.cooldown(t, 7, 40), 5.0)
	assert_almost_eq(Rules.cooldown(t, 7, 100), 5.0, 0.001, "recovery cap")
	assert_almost_eq(Rules.cooldown_after_basic_hit(t, 3), 2.75)
	assert_almost_eq(Rules.cooldown_after_basic_hit(t, 0.1), 0.0)


# --- Defender ---


func test_armor_dodge_and_block_values() -> void:
	assert_almost_eq(Rules.armor_reduction(t, 40, 10), 0.4, 0.001, "plain Plate, spec 0005")
	assert_almost_eq(Rules.dodge_chance(t, 25, 1), 0.25)
	assert_almost_eq(Rules.block_chance(t, 30), 0.3)
	assert_almost_eq(Rules.blocked_hit_multiplier(t), 0.3)
	assert_true(Rules.is_in_block_arc(t, 60) and Rules.is_in_block_arc(t, -60), "arc edge")
	assert_false(Rules.is_in_block_arc(t, 61), "outside the arc")
	assert_eq(Rules.armor_reduction(t, 0, 0), 0.0, "no armor and no hit")


func test_defence_curve_rises_and_never_reaches_its_cap() -> void:
	var previous := 0.0
	for rating in [1, 10, 50, 200, 1000, 100000]:
		var value := Rules.defence_curve(t, rating, 50)
		assert_true(value > previous and value < 0.9, "rating %d gives %f" % [rating, value])
		previous = value


func test_resistance_cap_and_raised_cap() -> void:
	assert_almost_eq(Rules.resistance_reduction(t, 40), 0.4)
	assert_almost_eq(Rules.resistance_reduction(t, 95), 0.75)
	assert_almost_eq(Rules.resistance_reduction(t, 95, 5), 0.8)
	assert_almost_eq(Rules.resistance_reduction(t, 95, 50), 0.9)


func test_mana_barrier_cap_and_refill() -> void:
	assert_almost_eq(Rules.mana_barrier_max(t, 40, 50, 1000), 44.0)
	assert_almost_eq(Rules.mana_barrier_max(t, 500, 10, 100), 100.0, 0.001, "never above life")
	assert_almost_eq(Rules.mana_barrier_refill(t, 10, 100, 3.9, 3.9), 10.0, 0.001, "waits 4 s")
	assert_almost_eq(Rules.mana_barrier_refill(t, 0, 100, 5, 5), 50.0, 0.001, "half after 1 s")
	assert_almost_eq(Rules.mana_barrier_refill(t, 0, 100, 6, 6), 100.0, 0.001, "full after 2 s")
	assert_almost_eq(Rules.mana_barrier_refill(t, 90, 100, 9, 5), 100.0, 0.001, "never overfills")


func test_life_regen_doubles_when_unhit() -> void:
	assert_almost_eq(Rules.life_regen(t, 1000, 5, 3.9), 15.0)
	assert_almost_eq(Rules.life_regen(t, 1000, 5, 4), 30.0)


func test_whole_hit_in_order() -> void:
	# 40 blocked leaves 12; 60 Armor against 12 removes 45%, leaving 6.6;
	# two Shock stacks make 7.26; 5 Mana Barrier leaves 2.26 for life.
	var hero := {"life": 100.0, "barrier": 5.0, "armor": 60.0, "block_points": 30.0}
	var attack := {
		"parts": {"physical": 40.0}, "attacker_level": 1, "block_roll": 0.0, "shock_stacks": 2
	}
	var result := Rules.resolve_hit(t, hero, attack)
	assert_true(result["blocked"], "blocked")
	assert_almost_eq(result["damage"], 7.26)
	assert_almost_eq(result["barrier"], 0.0)
	assert_almost_eq(result["life"], 97.74)
	assert_almost_eq(hero["life"], 100.0, 0.001, "the input is not changed")


func test_elemental_hits_skip_armor_and_use_resistance() -> void:
	var hero := {"life": 100.0, "armor": 1000.0, "resistance_pct": 30.0}
	var attack := {"parts": {"fire": 20.0}, "attacker_level": 1, "taken_pct": -50.0}
	assert_almost_eq(Rules.resolve_hit(t, hero, attack)["damage"], 7.0, 0.001, "Leap halves it")


func test_heavy_hits_ignore_dodge_and_leave_the_meter_alone() -> void:
	var hero := {"life": 100.0, "dodge_rating": 500.0, "dodge_meter": 0.9}
	var attack := {"parts": {"physical": 20.0}, "attacker_level": 1}
	assert_true(Rules.resolve_hit(t, hero, attack)["dodged"], "a normal hit is dodged")
	attack["ignores_dodge"] = true
	var result := Rules.resolve_hit(t, hero, attack)
	assert_almost_eq(result["life"], 80.0)
	assert_almost_eq(result["dodge_meter"], 0.9)


func test_dodge_streak_is_bounded_and_the_average_is_exact() -> void:
	assert_eq(Rules.longest_hit_streak(0.3), 3, "30% dodge")
	assert_eq(Rules.longest_hit_streak(0.25), 3, "25% dodge")
	assert_eq(Rules.longest_hit_streak(0.1), 9, "10% dodge")
	for chance in [0.1, 0.25, 0.3, 0.47, 0.9]:
		for start in [0.0, 0.5, 0.99]:
			var meter: float = start
			var streak := 0
			var longest := 0
			var dodges := 0
			for i in 1000:
				var step := Rules.dodge_meter_step(meter, chance)
				meter = step["meter"]
				streak = 0 if step["dodged"] else streak + 1
				longest = maxi(longest, streak)
				dodges += int(step["dodged"])
			assert_true(longest <= Rules.longest_hit_streak(chance), "%f: %d" % [chance, longest])
			assert_almost_eq(dodges, chance * 1000, 1.01, "average for %f" % chance)


func test_shock_wither_and_damage_over_time() -> void:
	assert_almost_eq(Rules.taken_multiplier(t, 5, 0, false), 1.15, 0.001, "Shock max")
	assert_almost_eq(Rules.taken_multiplier(t, 0, 5, false), 1.0, 0.001, "Wither is Chaos only")
	assert_almost_eq(Rules.taken_multiplier(t, 3, 2, true), 1.25)
	assert_almost_eq(Rules.dot_total(t, "bleed", 100), 60.0)
	assert_almost_eq(Rules.dot_total(t, "bleed", 100, true), 120.0)
	assert_almost_eq(Rules.dot_per_tick(t, "bleed", 100), 7.5)
	assert_almost_eq(Rules.dot_total(t, "ignite", 100, true), 80.0, 0.001, "only Bleed cares")


## Doc 02, worked example 1: hero hits a shocked bruiser, crit, mixed damage.
func test_worked_example_hero_hits_mob() -> void:
	var physical := Rules.hit_before_crit(53.33, 190, 27) * 1.535
	var fire := Rules.hit_before_crit(10, 190, 27) * 1.535
	assert_almost_eq(physical, 197.5, 0.1)
	var shock := Rules.taken_multiplier(t, 2, 0, false)
	var taken: float = t["mobs"]["roles"]["bruiser"]["physical_taken_pct"] / 100.0
	assert_almost_eq((physical * taken + fire) * shock, 214.6, 0.1)


## Doc 02, worked example 2 and its mixed-hit edge case.
func test_worked_example_mob_hits_hero() -> void:
	var hero := {"life": 412.0, "armor": 134.2, "block_points": 22.0}
	var hit := Rules.mob_hit(t, 30, "chaser")
	var attack := {"parts": {"physical": hit}, "attacker_level": 30, "shock_stacks": 2}
	assert_almost_eq(Rules.resolve_hit(t, hero, attack)["damage"], 26.6, 0.1)
	attack["block_roll"] = 0.0
	assert_almost_eq(Rules.resolve_hit(t, hero, attack)["damage"], 4.7, 0.1)
	var mixed := {"parts": {"physical": hit / 2, "fire": hit / 2}, "attacker_level": 30}
	assert_almost_eq(Rules.resolve_hit(t, hero, mixed)["damage"], hit / 2 * (1 + 0.475), 0.1)


## Doc 02, worked example 4: three hits on a 92.2 Mana Barrier.
func test_worked_example_mana_barrier() -> void:
	var hero := {"life": 405.0, "barrier": 92.2}
	var attack := {"parts": {"physical": 38.4}, "attacker_level": 30}
	for i in 3:
		hero = Rules.resolve_hit(t, hero, attack)
	assert_almost_eq(hero["barrier"], 0.0)
	assert_almost_eq(hero["life"], 382.0, 0.1)


func test_bad_inputs_never_heal_or_break() -> void:
	var hero := {"life": 50.0, "barrier": 5.0}
	for attack: Dictionary in [
		{"parts": {"physical": -20.0}, "attacker_level": 1},
		{"parts": {"fire": 20.0}, "attacker_level": 1, "taken_pct": -150.0},
	]:
		var result := Rules.resolve_hit(t, hero, attack)
		assert_almost_eq(result["life"], 50.0)
		assert_almost_eq(result["barrier"], 5.0)
	assert_almost_eq(Rules.hit_before_crit(10, 100, -250), 0.0)
	assert_almost_eq(Rules.attack_time(t, 1.0, -100), 2.0, 0.001, "slows stop at -50%")


# --- Mobs and levelling ---


func test_mob_values() -> void:
	assert_almost_eq(Rules.mob_life(t, 1, "chaser"), 80.0, 0.001, "spec 0002 test mob")
	assert_almost_eq(Rules.mob_life(t, 1, "bruiser", "magic"), 400.0)
	assert_almost_eq(Rules.mob_life(t, 11, "chaser"), 187.10, 0.01)
	assert_almost_eq(Rules.mob_life(t, 45, "chaser"), 1235.2, 0.1, "slower growth after 23")
	assert_almost_eq(Rules.mob_taken(t, "boss", "fire"), 0.85)
	assert_almost_eq(Rules.mob_taken(t, "bruiser", "fire"), 1.0)
	assert_almost_eq(Rules.mob_taken(t, "boss", "bleed"), 0.85, 0.001, "a boss resists Bleed too")
	assert_almost_eq(Rules.mob_taken(t, "bruiser", "bleed"), 1.0, 0.001, "Bleed skips Armor")
	assert_almost_eq(Rules.mob_hit(t, 1, "chaser"), 10.0)
	assert_almost_eq(Rules.mob_hit(t, 26, "chaser"), 31.99, 0.01)


func test_curves_always_rise() -> void:
	for level in range(1, 100):
		var next := level + 1
		var label := "level %d" % level
		assert_true(Rules.xp_to_next(t, next) > Rules.xp_to_next(t, level), label + " XP")
		assert_true(Rules.base_life(t, next) > Rules.base_life(t, level), label + " life")
		for rule: Callable in [Rules.mob_life, Rules.mob_hit]:
			assert_true(
				rule.call(t, next, "chaser") > rule.call(t, level, "chaser"), label + " mobs"
			)


func test_xp_totals() -> void:
	assert_almost_eq(Rules.kill_xp(t, 1, "rare"), 60.0)
	assert_almost_eq(Rules.xp_to_next(t, 1), 200.0)
	assert_almost_eq(Rules.xp_to_next(t, 2), 364.0)
	assert_almost_eq(Rules.kills_to_next(t, 9), 140.0)
	assert_almost_eq(Rules.kills_to_next(t, 59), 140.0)
	assert_almost_eq(Rules.kills_to_next(t, 60), 148.4)
	var hours := Rules.hours_between(t, 1, t["levelling"]["story_end_level"])
	assert_almost_eq(hours, 9.9, 0.01)
	_assert_in_band(hours, t["targets"]["story_hours"], "story hours")


func test_low_mobs_lose_xp() -> void:
	assert_almost_eq(Rules.xp_share(t, 20, 17), 1.0)
	assert_almost_eq(Rules.xp_share(t, 20, 16), 0.85)
	assert_almost_eq(Rules.xp_share(t, 40, 10), 0.1)
	assert_almost_eq(Rules.xp_share(t, 10, 20), 1.0, 0.001, "no bonus for higher mobs")


## Doc 03: XP follows how long a mob takes to kill, so no role is worth farming.
func test_xp_per_life_is_the_same_for_every_role() -> void:
	for role in ["swarmer", "chaser", "ranged", "bruiser"]:
		var per_life := Rules.kill_xp(t, 20, "normal", role) / Rules.mob_life(t, 20, role)
		assert_almost_eq(
			per_life / (Rules.kill_xp(t, 20) / Rules.mob_life(t, 20, "chaser")), 1.0, 0.001, role
		)
	assert_almost_eq(Rules.kill_xp(t, 1, "boss", "boss"), 250.0)
	assert_almost_eq(Rules.kill_xp(t, 23, "rare") * Rules.xp_share(t, 30, 23), 56.88, 0.01)


## Farming a zone five levels down must pay less per second than your own.
func test_farming_low_zones_never_pays() -> void:
	for level: int in [13, 28, 43, 58]:
		var hero := Sim.build_hero(t, "warrior", level)
		var rate: Array[float] = []
		for zone: int in [level, level - 5]:
			var seconds := Sim.quick_time_to_kill(t, hero, zone, "chaser", "normal")
			rate.append(Rules.kill_xp(t, zone) * Rules.xp_share(t, level, zone) / seconds)
		assert_true(rate[1] < rate[0], "level %d: %s" % [level, rate])


## Issue #6. Ordinary mobs may swing without a warning at every story level, so
## their hits must stay under the limit; bruisers and bosses always warn.
func test_telegraph_rule() -> void:
	assert_false(Rules.needs_telegraph(t, 15, 1), "exactly 15% is allowed")
	assert_true(Rules.needs_telegraph(t, 15.1, 1), "over 15% is not")
	for level in range(1, int(t["levelling"]["story_end_level"]) + 1):
		for role in ["swarmer", "chaser", "ranged"]:
			var hit := Rules.mob_hit(t, level, role)
			assert_false(Rules.needs_telegraph(t, hit, level), "%s at %d" % [role, level])
		for role in Sim.HEAVY_ROLES:
			var hit := Rules.mob_hit(t, level, role)
			assert_true(Rules.needs_telegraph(t, hit, level), "%s at %d" % [role, level])


# --- Targets and tables ---


## Damage over time counts towards the warning limit (doc 03).
func test_mob_damage_over_time_counts_as_part_of_the_hit() -> void:
	assert_almost_eq(Rules.mob_dot_total(t, "bleed", 100, true), 30.0)
	assert_almost_eq(Rules.mob_dot_total(t, "ignite", 100), 20.0)
	var first := Rules.mob_hit(t, 1, "chaser")
	assert_false(Rules.needs_telegraph(t, first + Rules.mob_dot_total(t, "ignite", first), 1))
	var late := Rules.mob_hit(t, 60, "chaser")
	assert_true(Rules.needs_telegraph(t, late + Rules.mob_dot_total(t, "ignite", late), 60))


## M, 2026-12-26: harder packs must beat a hero who fights from one spot, even
## one who hits every mob, and must be winnable for a hero who moves.
func test_standing_still_loses_to_a_hard_pack() -> void:
	var limit: float = t["targets"]["hard_pack_standing_win_pct_max"]
	var least: Dictionary = t["targets"]["hard_pack_moving_win_pct_min_by_mobs_hit"]
	for act in ACTS:
		var level := Sim.middle_level(t, act)
		for hero_class in CLASSES:
			var hero := Sim.build_hero(t, hero_class, level)
			for targets in [1, 2, 3, 4, Sim.ALL_TARGETS]:
				var won: float = Sim.pack_fight(t, hero, level, act, targets, true)["won_pct"]
				assert_true(won <= limit, "act %s %s: %f%%" % [act, hero_class, won])
			var mover := Sim.moving_hero(t, hero)
			for targets: String in least:
				var moved: float = (
					Sim.pack_fight(t, mover, level, act, int(targets), true)["won_pct"]
				)
				var what := [act, hero_class, targets, moved]
				assert_true(moved >= least[targets], "moving, act %s %s, %s hit: %f%%" % what)
			var clumsy := Sim.moving_hero(t, hero, true)
			var luck: float = Sim.pack_fight(t, clumsy, level, act, 3, true)["won_pct"]
			var floor_pct: float = t["targets"]["hard_pack_clumsy_win_pct_min"]
			assert_true(luck >= floor_pct, "clumsy, act %s %s: %f%%" % [act, hero_class, luck])


## The harder pack is only fair if avoiding a blow really avoids it, and only
## for the hero who moves.
func test_moving_hero_avoids_blows_and_attacks_less() -> void:
	var hero := Sim.build_hero(t, "warrior", 8)
	var mover := Sim.moving_hero(t, hero)
	var share: float = t["hard_pack"]["moving_hero"]["attacking_time_pct"] / 100.0
	assert_true(share < 1.0, "moving must cost attacking time")
	assert_almost_eq(mover["attack_time"], hero["attack_time"] / share)
	assert_false(hero.has("slams_avoided"), "the standing hero must not change")
	mover["swings_avoided"] = 1.0
	mover["slams_avoided"] = 1.0
	assert_almost_eq(Sim.pack_fight(t, mover, 8, "1", 1, true)["life_left_pct"], 100.0)


## A pack fight is worked out once for each question (#310): the kept answer must be the
## worked-out one, and a changed number in the data must be a new question.
func test_a_kept_pack_fight_is_never_an_old_answer() -> void:
	var hero := Sim.build_hero(t, "warrior", 8)
	var kept := Sim.pack_fight(t, hero, 8, "1", 1, true)
	assert_eq(Sim.pack_fight(t, hero, 8, "1", 1, true), kept)
	assert_eq(Sim._pack_fight(t, hero, 8, "1", 1, true), kept, "worked out again")
	var weak := hero.duplicate()
	weak["life"] = hero["life"] * 0.5
	assert_true(Sim.pack_fight(t, weak, 8, "1", 1, true) != kept, "another hero")
	t["mobs"]["roles"]["chaser"]["attack_interval"] *= 2.0
	assert_true(Sim.pack_fight(t, hero, 8, "1", 1, true) != kept, "other data")


## Life on hit heals once per attack that hits, however many enemies it hits (#335).
func test_life_on_hit_heals_once_per_attack() -> void:
	var rng := RandomNumberGenerator.new()
	var healed: Array[float] = []
	for targets: int in [1, 5]:
		var hero := Sim.build_hero(t, "warrior", 30)
		hero["on_hit"] = 10.0
		hero["life"] = 100.0
		var mobs: Array[Dictionary] = []
		for i in 5:
			mobs.append(Sim.make_mob(t, 30, "boss", "boss", rng))
		Sim._hero_attack(hero, mobs, targets, rng)
		healed.append(hero["life"] - 100.0)
	assert_almost_eq(healed[0], 10.0, 0.001, "one enemy hit")
	assert_almost_eq(healed[1], 10.0, 0.001, "five enemies hit heal once, not five times")
	var idle := Sim.build_hero(t, "warrior", 30)
	idle["on_hit"] = 10.0
	idle["life"] = 100.0
	var nobody: Array[Dictionary] = []
	Sim._hero_attack(idle, nobody, 5, rng)
	assert_almost_eq(idle["life"], 100.0, 0.001, "an attack that hits nothing heals nothing")
	var full := Sim.build_hero(t, "warrior", 30)
	full["on_hit"] = 10.0
	var one: Array[Dictionary] = [Sim.make_mob(t, 30, "boss", "boss", rng)]
	Sim._hero_attack(full, one, 1, rng)
	assert_almost_eq(full["life"], full["max_life"], 0.001, "never above full life")
	assert_true(Sim.expected(t, "life_on_hit_pct", 60) < 0.25, "the average hero has little of it")


## A good player clears the chasers first, so the simulated one must too.
func test_hard_pack_puts_bruisers_last() -> void:
	for act in ACTS:
		var pack: Dictionary = t["hard_pack"]["acts"][act]
		var mobs := Sim.hard_pack(t, 8, act, RandomNumberGenerator.new())
		assert_eq(mobs.size(), int(pack["attackers"]))
		assert_true(mobs.size() >= 6, "M approved harder packs of six or more")
		for i in mobs.size():
			assert_eq(mobs[i]["heavy"], i >= mobs.size() - int(pack["bruisers"]))


## Great gear may pull the classes further apart than average gear, up to a limit.
func test_great_gear_class_spread() -> void:
	for act in ACTS:
		var times := Sim.class_times_to_die(t, act, Sim.GREAT_GEAR)
		var spread: float = times.max() / times.min()
		var limit: float = t["targets"]["great_gear_class_spread_max"]
		assert_true(spread <= limit, "act %s: %f" % [act, spread])


## Spec 0002: basics alone kill the level 1 test mob in 3.5 to 5 seconds.
func test_level_one_basic_attacks_match_spec_0002() -> void:
	var budget: float = t["expected_hero"]["skill"][0]
	for hero_class in CLASSES:
		var hero := Sim.build_hero(t, hero_class, 1, {"skill": 1.0 / budget})
		var seconds := Sim.time_to_kill(t, hero, 1, "chaser", "normal")
		_assert_in_band(seconds, [3.5, 5.0], hero_class)


func test_every_class_meets_the_targets_in_every_act() -> void:
	var targets: Dictionary = t["targets"]
	for act in ACTS:
		var level := Sim.middle_level(t, act)
		var die: Array[float] = []
		for hero_class in CLASSES:
			var label := "act %s %s" % [act, hero_class]
			var hero := Sim.build_hero(t, hero_class, level)
			var kill := Sim.time_to_kill(t, hero, level, "chaser", "normal")
			_assert_in_band(kill, targets["normal_time_to_kill_seconds"][act], label + " kill")
			var boss := Sim.time_to_kill(t, hero, level, "boss", "boss")
			_assert_in_band(boss, targets["boss_time_to_kill_seconds"][act], label + " boss")
			die.append(Sim.time_to_die(t, hero, level, act)["average"])
			_assert_in_band(
				die[-1], targets["stand_still_time_to_die_seconds"][act], label + " die"
			)
		var spread: float = die.max() / die.min()
		assert_true(spread <= targets["time_to_die_class_spread_max"], "act %s: %f" % [act, spread])


func test_class_spread_holds_at_every_story_level() -> void:
	for act in ACTS:
		var levels: Array = t["acts"][act]["levels"]
		for level in range(levels[0], levels[1] + 1):
			var die: Array[float] = []
			for hero_class in CLASSES:
				var hero := Sim.build_hero(t, hero_class, level)
				die.append(Sim.quick_time_to_die(t, hero, level, act))
			var spread: float = die.max() / die.min()
			var limit: float = t["targets"]["time_to_die_class_spread_max"]
			assert_true(spread <= limit, "act %s level %d: %f" % [act, level, spread])


func test_simulation_agrees_with_the_quick_formulas() -> void:
	for hero_class in CLASSES:
		var hero := Sim.build_hero(t, hero_class, 23)
		var kill := Sim.time_to_kill(t, hero, 23, "chaser", "rare")
		var quick_kill := Sim.quick_time_to_kill(t, hero, 23, "chaser", "rare")
		assert_almost_eq(kill / quick_kill, 1.0, 0.1, hero_class + " kill")
		var die: float = Sim.time_to_die(t, hero, 23, "2")["average"]
		assert_almost_eq(die / Sim.quick_time_to_die(t, hero, 23, "2"), 1.0, 0.1, hero_class)


func test_generated_tables_are_up_to_date() -> void:
	var parts := Sim.split_document(FileAccess.get_file_as_string(Sim.DOC_PATH))
	assert_eq(parts.size(), 3, "generated block markers")
	if parts.size() == 3:
		var fresh := Sim.build_report(t).strip_edges()
		assert_true(parts[1] == fresh, "run simulate.gd -- --write to refresh the tables")


func _assert_in_band(value: float, band: Array, label: String) -> void:
	assert_true(value >= band[0] and value <= band[1], "%s: %f not in %s" % [label, value, band])
