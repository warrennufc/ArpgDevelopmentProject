# gdlint: disable=max-public-methods
extends "res://tests/test_case.gd"
## Spec 0009: the reference rules and the limits they promise.

const Rules := preload("res://tools/design/status/status_rules.gd")
const Sim := preload("res://tools/design/status/status_sim.gd")
const HEAVY_AXE := {"parts": {"physical": 18.0}, "weight": "heavy"}
const SHARD := {"parts": {"frost": 20.0}, "weight": "heavy", "freezes": true}
const BOLT := {"parts": {"frost": 20.0}, "weight": "medium"}
const SPARK := {"parts": {"lightning": 20.0}, "weight": "medium"}


func _wait(status: Rules, seconds: float, hz := 60) -> void:
	for k in roundi(seconds * hz):
		status.tick(1.0 / hz)


## A target that has just been Frozen.
func _frozen(kind: String) -> Rules:
	var status := Rules.new(kind)
	var frost := SHARD if kind == "hero" else SHARD.merged({"weight": "medium"}, true)
	for k in 2:
		assert_eq(status.hit(frost), [], "not Chilled enough yet")
	assert_eq(status.hit(frost), ["freeze"])
	return status


func test_every_target_has_every_number() -> void:
	var s := Rules.load_table()
	for kind: String in s["targets"]:
		var row: Dictionary = s["targets"][kind]
		for what: String in row["seconds"]:
			assert_true(row["seconds"][what] > 0.0 and row["same_rest"].has(what), kind)
			var rest: float = maxf(row["same_rest"][what], row["any_rest"])
			assert_true(
				rest >= row["seconds"][what], "%s %s rests as long as it held" % [kind, what]
			)
	for what: String in s["targets"]["boss"]["seconds"]:
		var normal: float = s["targets"]["normal"]["seconds"][what]
		assert_almost_eq(s["targets"]["boss"]["seconds"][what], normal / 2.0, 0.001, what)


func test_a_type_counts_from_a_fifth_of_the_hit() -> void:
	var s := Rules.load_table()
	assert_true(Rules.counts(s, {"physical": 80.0, "frost": 20.0}, "frost"))
	assert_false(Rules.counts(s, {"physical": 81.0, "frost": 19.0}, "frost"))
	assert_false(Rules.counts(s, {"physical": 10.0}, "frost"))
	assert_false(Rules.counts(s, {"frost": 0.0}, "frost"), "no damage, no effect")


func test_chill_climbs_renews_and_runs_out() -> void:
	var status := Rules.new("normal")
	for slow: float in [-10.0, -20.0, -30.0, -30.0]:
		status.hit(BOLT)
		assert_almost_eq(status.speed_pct(), slow)
	_wait(status, 3.9)
	status.hit(BOLT)
	_wait(status, 3.9)
	assert_almost_eq(status.speed_pct(), -30.0, 0.001, "renewed")
	_wait(status, 0.1)
	assert_almost_eq(status.speed_pct(), 0.0, 0.001, "all steps go together")


## Every hold on every target, to the tick: how long it lasts, how long until the
## same one, and until a different one.
func test_every_hold_and_rest_to_the_tick() -> void:
	var s := Rules.load_table()
	for kind: String in s["targets"]:
		var row: Dictionary = s["targets"][kind]
		for what: String in row["seconds"]:
			for hz: int in [60, 120]:
				var label := "%s %s at %d Hz" % [kind, what, hz]
				var status := _held_by(kind, what)
				assert_eq(status.helpless, what, label)
				var held := _ticks_until(status, status.is_free, hz)
				assert_eq(held, roundi(row["seconds"][what] * hz), label)
				var again := func() -> bool: return _would_hold(status, what)
				var rest: float = maxf(row["same_rest"][what], row["any_rest"])
				assert_eq(_ticks_until(status, again, hz), roundi(rest * hz), label + ", again")
				var second := _held_by(kind, what)
				_ticks_until(second, second.is_free, hz)
				var other := "stun" if what != "stun" else "freeze"
				again = func() -> bool: return _would_hold(second, other)
				var gap := roundi(row["any_rest"] * hz)
				assert_eq(_ticks_until(second, again, hz), gap, label + ", other")


func _hold(what: String) -> Dictionary:
	var blow := {"parts": {"physical": 1.0}, "weight": "heavy"}
	match what:
		"freeze":
			return blow.merged({"freezes": true, "chill_steps": 3, "no_points": true})
		"stun":
			return blow.merged({"stuns": true, "no_points": true})
	return blow.merged({"staggers": true})


func _held_by(kind: String, what: String) -> Rules:
	var status := Rules.new(kind)
	status.stagger_points = maxf(0.0, status.row["stagger_bar"] - 1.0)
	status.hit(_hold(what))
	return status


## Asks a copy, so that asking changes nothing.
func _would_hold(status: Rules, what: String) -> bool:
	var copy := Rules.new(status.kind, status.s, status.f)
	copy.helpless = status.helpless
	copy._left = status._left.duplicate()
	copy.stagger_points = copy.row["stagger_bar"]
	return what in copy.hit(_hold(what))


func _ticks_until(status: Rules, done: Callable, hz: int) -> int:
	for k in range(1, 10 * hz):
		status.tick(1.0 / hz)
		if done.call():
			return k
	return -1


func test_a_freeze_uses_up_the_chill() -> void:
	assert_almost_eq(_frozen("normal").speed_pct(), 0.0)


func test_no_second_freeze_until_the_rest_is_over() -> void:
	var status := _frozen("normal")
	_wait(status, 1.5)
	_wait(status, 2.9)
	for k in 3:
		assert_eq(status.hit(SHARD), [])
	assert_almost_eq(status.speed_pct(), -30.0, 0.001, "it still Chills")
	_wait(status, 0.1)
	assert_eq(status.hit(SHARD), ["freeze"])


func test_a_heavy_hit_shatters_and_ends_the_freeze() -> void:
	var status := _frozen("normal")
	assert_eq(status.hit(BOLT), [], "only heavy hits break ice")
	assert_eq(status.hit(HEAVY_AXE), ["shatter"])
	assert_true(status.is_free())


func test_the_sparth_staggers_on_the_fourth_hit() -> void:
	var status := Rules.new("normal")
	var sparth := HEAVY_AXE.merged({"stagger_pct": 11.0})
	for k in 3:
		assert_eq(status.hit(sparth), [])
		_wait(status, 0.85)
	assert_eq(status.hit(sparth), ["stagger"])
	assert_almost_eq(status.stagger_points, 0.0)
	status.hit(sparth)
	assert_almost_eq(status.stagger_points, 0.0, 0.001, "nothing fills while it is held")


func test_a_full_bar_waits_for_the_rest_to_end() -> void:
	var status := Rules.new("normal")
	var bash := {"parts": {"physical": 5.0}, "weight": "medium", "staggers": true}
	assert_eq(status.hit(bash), ["stagger"])
	_wait(status, 1.0)
	assert_eq(status.hit(bash), [])
	assert_almost_eq(status.stagger_points, 100.0)
	_wait(status, 1.5)
	assert_almost_eq(status.stagger_points, 100.0, 0.001, "it waited, it did not drain")
	assert_eq(status.hit(BOLT), [], "a hit without points doesn't set it off")
	assert_eq(status.hit(HEAVY_AXE), ["stagger"], "the first one with points does")


func test_a_stagger_skill_fills_the_bar_but_not_a_boss() -> void:
	var bash := {"parts": {"physical": 5.0}, "weight": "medium", "staggers": true}
	for kind: String in ["normal", "rare"]:
		assert_eq(Rules.new(kind).hit(bash), ["stagger"], kind)
	var boss := Rules.new("boss")
	assert_eq(boss.hit(bash), [])
	assert_almost_eq(boss.stagger_points, 100.0)
	var longer := Rules.new("normal")
	longer.hit(bash.merged({"hold_seconds": 1.5}))
	assert_eq(_ticks_until(longer, longer.is_free, 60), 90, "a card may name its own time")


func test_a_cast_fills_the_bar_once() -> void:
	var status := Rules.new("normal")
	status.hit(HEAVY_AXE)
	for turn in 5:
		assert_eq(status.hit(HEAVY_AXE.merged({"no_points": true})), [])
	assert_almost_eq(status.stagger_points, 25.0)


## One Fireball on three Frozen enemies side by side: all three Shatter, and each
## is hurt by one burst, not three.
func test_bursts_hurt_an_enemy_once_in_two_seconds() -> void:
	var pack: Array[Rules] = [_frozen("normal"), _frozen("normal"), _frozen("normal")]
	var hurt := 0
	for enemy in pack:
		assert_eq(enemy.hit({"parts": {"fire": 9.0}, "weight": "heavy"}), ["shatter"])
		for near in pack:
			hurt += 1 if near.take_burst("shatter") else 0
	assert_eq(hurt, 3)
	_wait(pack[0], 2.0)
	assert_true(pack[0].take_burst("shatter"))


func test_a_denied_freeze_says_so() -> void:
	var status := _frozen("normal")
	_wait(status, 1.5)
	status.hit(SHARD)
	assert_false(status.freeze_denied, "not enough Chill yet, so nothing was denied")
	status.hit(SHARD.merged({"chill_steps": 2}))
	assert_true(status.freeze_denied)
	assert_almost_eq(status.speed_pct(), -30.0, 0.001, "and it keeps its Chill")


func test_the_bar_drains_when_the_hero_lets_go() -> void:
	var status := Rules.new("boss")
	for k in 4:
		status.hit(HEAVY_AXE)
	_wait(status, 4.0)
	assert_almost_eq(status.stagger_points, 100.0)
	_wait(status, 0.5)
	assert_almost_eq(status.stagger_points, 50.0, 0.01)


func test_spells_fill_the_bar_only_when_heavy() -> void:
	var status := Rules.new("normal")
	status.hit(BOLT)
	assert_almost_eq(status.stagger_points, 0.0)
	status.hit(SHARD)
	assert_almost_eq(status.stagger_points, 25.0)


func test_different_effects_cannot_be_chained_without_a_gap() -> void:
	var status := Rules.new("normal")
	var crit := SPARK.merged({"stuns": true})
	assert_eq(status.hit(crit), ["stun"])
	_wait(status, 0.4)
	var bash := {"parts": {"physical": 5.0}, "weight": "medium", "staggers": true}
	assert_eq(status.hit(bash), [], "it gets a moment to act")
	_wait(status, 1.0)
	assert_eq(status.hit(bash), ["stagger"])


## The worked example in the spec, second by second.
func test_the_worked_example() -> void:
	var status := Rules.new("rare")
	var shard := SHARD.merged({"chill_steps": 2})
	assert_eq(status.hit(shard), [])
	assert_almost_eq(status.speed_pct(), -20.0)
	_wait(status, 1.0)
	assert_eq(status.hit(shard), ["freeze"])
	assert_almost_eq(status.stagger_points, 50.0)
	_wait(status, 0.5)
	assert_eq(status.hit(shard), ["shatter"])
	assert_almost_eq(status.stagger_points, 75.0)
	assert_almost_eq(status.speed_pct(), -20.0, 0.001, "Chilled again, not Frozen")
	_wait(status, 1.0)
	assert_eq(status.hit(SPARK.merged({"stuns": true, "ignited": true})), ["overload", "stun"])


func test_a_skill_can_name_its_own_chill() -> void:
	var status := Rules.new("normal")
	var basic := {
		"parts": {"physical": 12.0}, "weight": "light", "chill_steps": 1, "chill_up_to": 2
	}
	for slow: float in [-10.0, -20.0, -20.0]:
		status.hit(basic)
		assert_almost_eq(status.speed_pct(), slow)
	status.hit(BOLT)
	status.hit(basic)
	assert_almost_eq(status.speed_pct(), -30.0, 0.001, "and never lowers it")


func test_overload_needs_a_burning_target_and_rests() -> void:
	var status := Rules.new("normal")
	assert_eq(status.hit(SPARK), [])
	assert_eq(status.hit(SPARK.merged({"ignited": true})), ["overload"])
	assert_eq(status.hit(SPARK.merged({"ignited": true})), [])
	_wait(status, 2.0)
	assert_eq(status.hit(SPARK.merged({"ignited": true})), ["overload"])
	assert_eq(status.shock_stacks, 3)


func test_only_a_heavy_attack_takes_control_from_the_hero() -> void:
	var hero := Rules.new("hero")
	for k in 5:
		assert_eq(hero.hit(BOLT.merged({"freezes": true, "stuns": true})), [])
	assert_eq(hero.hit(SHARD), ["freeze"])
	_wait(hero, 0.75)
	assert_true(hero.is_free())
	var stun := SPARK.merged({"weight": "heavy", "stuns": true}, true)
	_wait(hero, 5.9)
	assert_eq(hero.hit(stun), [], "nor anything else for 6 s")
	_wait(hero, 0.1)
	assert_eq(hero.hit(stun), ["stun"])


func test_nobody_shatters_or_staggers_the_hero() -> void:
	var hero := _frozen("hero")
	assert_eq(hero.hit(HEAVY_AXE.merged({"ignited": true})), [])
	assert_eq(hero.helpless, "freeze")
	assert_almost_eq(hero.stagger_points, 0.0)


## The promises in the spec, measured the way its tables are.
func test_nobody_is_held_for_too_long() -> void:
	var sim := Sim.new()
	for limit: Array in [
		["normal", 0.5, 0.6], ["rare", 0.4, 0.55], ["boss", 0.15, 0.25], ["hero", 0.08, 0.12]
	]:
		var share: float = sim.held(limit[0], sim.s)
		var label := "%s held %.2f" % [limit[0], share]
		assert_true(share >= limit[1] and share <= limit[2], label)
	for moving: bool in [false, true]:
		var worst: Dictionary = sim.frost_pack(sim.s, moving, 10)
		assert_true(
			worst["frozen"] > 0.02 and worst["frozen"] <= 0.12, "hero frozen %.2f" % worst["frozen"]
		)
		assert_true(worst["worst"] <= 1.51, "%.2f s in 10" % worst["worst"])
	sim.free()


func test_the_bar_gives_every_boss_fight_some_staggers() -> void:
	var sim := Sim.new()
	for weapon: Array in Sim.WEAPONS:
		for level: int in [1, 30, 60]:
			var boss: Dictionary = sim.stagger_fight(weapon, level, "boss", "boss")
			assert_true(boss["new"] >= 3 and boss["new"] <= 8, "%s %d" % [weapon[0], boss["new"]])
			var bruiser: Dictionary = sim.stagger_fight(weapon, level, "bruiser", "normal")
			assert_true(bruiser["new"] >= 1, "%s never staggers a bruiser" % weapon[0])
	sim.free()
