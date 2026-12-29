# gdlint: disable=max-public-methods
extends RefCounted
## Reference implementation of the Emberfall combat and levelling formulas
## (docs/design/fundamentals/). Pure static functions, one per rule. Every
## number comes from the tunables Dictionary `t`, loaded from
## data/balance/fundamentals.json; the only literals here are 0, 1 and the 100
## that turns percent into a fraction. Percent inputs are plain numbers
## (30.0 means 30%), chances and reductions come back as fractions (0.3).

const TUNABLES_PATH := "res://data/balance/fundamentals.json"
const PERCENT := 100.0


static func load_tunables(path := TUNABLES_PATH) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


# --- Yardstick and attributes ------------------------------------------------


## The reference hit H(L): one plain on-level mob hit. Most numbers scale by it.
static func reference_hit(t: Dictionary, level: float) -> float:
	var hit: Dictionary = t["reference_hit"]
	return hit["at_level_1"] * pow(hit["growth_per_level"], level - 1.0)


## Only attribute points above the shared start value count. Never negative.
static func bonus_points(t: Dictionary, attribute: float) -> float:
	return maxf(0.0, attribute - t["attributes"]["start_value"])


static func max_life(t: Dictionary, level: float, stamina: float) -> float:
	var pct: float = t["attributes"]["life_pct_per_stamina"] * bonus_points(t, stamina)
	return base_life(t, level) * (1.0 + pct / PERCENT)


## Life with 10 Stamina and no gear. The telegraph rule measures against this.
static func base_life(t: Dictionary, level: float) -> float:
	return t["life"]["base_in_reference_hits"] * reference_hit(t, level)


## Percent damage bonus from the class's main attribute. Adds to the
## other bonuses, it does not multiply them.
static func main_attribute_bonus_pct(t: Dictionary, attribute: float) -> float:
	return t["attributes"]["damage_pct_per_main_attribute"] * bonus_points(t, attribute)


## Armor, Dodge rating or Mana Barrier after its paired attribute.
static func defence_with_attribute(t: Dictionary, from_gear: float, attribute: float) -> float:
	var pct: float = t["attributes"]["defence_pct_per_attribute"] * bonus_points(t, attribute)
	return from_gear * (1.0 + pct / PERCENT)


# --- Attacker ----------------------------------------------------------------


static func crit_chance(t: Dictionary, base_pct: float, bonus_pct: float, flat: float) -> float:
	var chance := base_pct * (1.0 + bonus_pct / PERCENT) + flat
	return clampf(chance, 0.0, t["offence"]["crit_chance_cap_pct"]) / PERCENT


## Average damage multiplier from crits: 5% at 150% gives 1.025.
static func average_crit_multiplier(chance: float, crit_damage_pct: float) -> float:
	return 1.0 + chance * (crit_damage_pct / PERCENT - 1.0)


## Pipeline steps 1 to 4: rolled damage x skill x (1 + all bonuses) x each multiplier.
static func hit_before_crit(
	rolled: float, skill_pct: float, bonus_pct: float, multipliers_pct: Array = []
) -> float:
	var hit := rolled * skill_pct / PERCENT * (1.0 + bonus_pct / PERCENT)
	for extra: float in multipliers_pct:
		hit *= 1.0 + extra / PERCENT
	return maxf(0.0, hit)


## 1 + speed, held between the shared floor (slows) and that speed's cap.
static func speed_multiplier(t: Dictionary, speed_pct: float, cap_key: String) -> float:
	var rules: Dictionary = t["offence"]
	return 1.0 + clampf(speed_pct, rules["speed_floor_pct"], rules[cap_key]) / PERCENT


static func attack_time(t: Dictionary, base_seconds: float, speed_pct: float) -> float:
	return base_seconds / speed_multiplier(t, speed_pct, "attack_speed_cap_pct")


static func cast_time(t: Dictionary, base_seconds: float, speed_pct: float) -> float:
	return base_seconds / speed_multiplier(t, speed_pct, "cast_speed_cap_pct")


static func move_speed(t: Dictionary, base_speed: float, speed_pct: float) -> float:
	return base_speed * speed_multiplier(t, speed_pct, "move_speed_cap_pct")


static func cooldown(t: Dictionary, base_seconds: float, recovery_pct: float) -> float:
	var recovery: float = minf(recovery_pct, t["offence"]["cooldown_recovery_cap_pct"])
	return base_seconds / (1.0 + recovery / PERCENT)


## Cooldown left after one landed basic attack, however many mobs it hit.
static func cooldown_after_basic_hit(t: Dictionary, seconds_left: float) -> float:
	return maxf(0.0, seconds_left - t["offence"]["basic_hit_cooldown_reduction_seconds"])


# --- Defender ----------------------------------------------------------------


## The one curve behind Armor, Dodge and Block: cap x R / (R + K).
static func defence_curve(t: Dictionary, rating: float, k: float) -> float:
	if rating <= 0.0:
		return 0.0
	return t["defences"]["curve_cap_pct"] / PERCENT * rating / (rating + k)


## Share of a Physical hit removed. K follows the size of that hit.
static func armor_reduction(t: Dictionary, armor: float, incoming_hit: float) -> float:
	return defence_curve(t, armor, t["defences"]["armor_k_per_hit"] * incoming_hit)


## Chance to avoid a dodgeable hit. K follows the attacker's level, not the hit.
static func dodge_chance(t: Dictionary, rating: float, attacker_level: float) -> float:
	var k: float = t["defences"]["dodge_k_per_reference_hit"] * reference_hit(t, attacker_level)
	return defence_curve(t, rating, k)


static func block_chance(t: Dictionary, points: float) -> float:
	return defence_curve(t, points, t["defences"]["block_k"])


static func is_in_block_arc(t: Dictionary, degrees_from_facing: float) -> bool:
	return absf(degrees_from_facing) <= t["defences"]["block_arc_degrees"] / 2.0


## Share of a hit that still lands after a block.
static func blocked_hit_multiplier(t: Dictionary) -> float:
	return 1.0 - t["defences"]["block_damage_removed_pct"] / PERCENT


## Share of an elemental or Chaos hit removed. `raised_cap_pct` is extra cap.
static func resistance_reduction(
	t: Dictionary, resistance_pct: float, raised_cap_pct := 0.0
) -> float:
	var defences: Dictionary = t["defences"]
	var cap: float = minf(
		defences["resistance_cap_pct"] + raised_cap_pct, defences["resistance_max_cap_pct"]
	)
	return minf(resistance_pct, cap) / PERCENT


## Streak protection. Adds the dodge chance to the hero's shared dodge meter; a meter
## that reaches 1 dodges the hit and keeps the remainder.
## Returns {"dodged": bool, "meter": float}.
static func dodge_meter_step(meter: float, chance: float) -> Dictionary:
	var filled := meter + chance
	# The tiny tolerance stops ten steps of 0.1 from landing just under 1.
	if filled >= 1.0 or is_equal_approx(filled, 1.0):
		return {"dodged": true, "meter": maxf(0.0, filled - 1.0)}
	return {"dodged": false, "meter": filled}


## Most dodgeable hits in a row that can land, counting every attacker.
static func longest_hit_streak(chance: float) -> int:
	return ceili(snappedf(1.0 / chance, 0.000001)) - 1


## "Damage taken" after mitigation: Shock on everything, Wither on Chaos only.
static func taken_multiplier(
	t: Dictionary, shock_stacks: int, wither_stacks: int, is_chaos: bool
) -> float:
	var shock: Dictionary = t["status"]
	var wither: Dictionary = t["damage_over_time"]["wither"]
	var pct: float = (
		mini(shock_stacks, shock["shock_max_stacks"]) * shock["shock_taken_pct_per_stack"]
	)
	if is_chaos:
		pct += mini(wither_stacks, wither["max_stacks"]) * wither["chaos_taken_pct_per_stack"]
	return 1.0 + pct / PERCENT


static func mana_barrier_max(
	t: Dictionary, from_gear: float, intellect: float, life: float
) -> float:
	var cap: float = life * t["defences"]["mana_barrier_cap_pct_of_life"] / PERCENT
	return minf(defence_with_attribute(t, from_gear, intellect), cap)


## Barrier after `delta` seconds that end `unhit_after` seconds since the last
## hit. Only the part of `delta` past the unhit wait refills.
static func mana_barrier_refill(
	t: Dictionary, current: float, maximum: float, unhit_after: float, delta: float
) -> float:
	var defences: Dictionary = t["defences"]
	var active := clampf(unhit_after - defences["mana_barrier_unhit_seconds"], 0.0, delta)
	return minf(maximum, current + maximum * active / defences["mana_barrier_refill_seconds"])


## Returns {"barrier": left, "life_lost": what got through}.
static func absorb(barrier: float, damage: float) -> Dictionary:
	var soaked := minf(barrier, damage)
	return {"barrier": barrier - soaked, "life_lost": damage - soaked}


## Life regenerated per second, base only; gear regen adds before the doubling.
static func life_regen(
	t: Dictionary, life: float, gear_per_second: float, unhit_seconds: float
) -> float:
	var rules: Dictionary = t["life"]
	var per_second: float = life * rules["regen_pct_per_second"] / PERCENT + gear_per_second
	if unhit_seconds >= rules["unhit_seconds"]:
		per_second *= rules["regen_unhit_multiplier"]
	return per_second


## The whole defender side, steps 6 to 11, for one hit. No randomness inside:
## the caller passes the rolls, so tests and the simulation can repeat a hit.
## defender: life, barrier, armor, dodge_rating, block_points, resistance_pct,
##   dodge_meter (missing keys count as 0).
##   resistance_pct covers every type that is not Physical.
## attack: parts (damage per type, for example {"physical": 20.0, "fire": 5.0}),
##   attacker_level, plus optional ignores_dodge (heavy telegraphed hits),
##   degrees_from_facing, block_roll (0 to 1, 1 never blocks), shock_stacks,
##   wither_stacks, taken_pct (for example -50 during the Warrior's Leap).
## Returns the new defender values plus dodged, blocked and damage.
static func resolve_hit(t: Dictionary, defender: Dictionary, attack: Dictionary) -> Dictionary:
	var result := defender.duplicate()
	result.merge({"dodged": false, "blocked": false, "damage": 0.0}, true)
	if not attack.get("ignores_dodge", false):
		var chance := dodge_chance(t, defender.get("dodge_rating", 0.0), attack["attacker_level"])
		var step := dodge_meter_step(defender.get("dodge_meter", 0.0), chance)
		result["dodge_meter"] = step["meter"]
		if step["dodged"]:
			result["dodged"] = true
			return result
	var after_block := 1.0
	var can_block := is_in_block_arc(t, attack.get("degrees_from_facing", 0.0))
	if (
		can_block
		and attack.get("block_roll", 1.0) < block_chance(t, defender.get("block_points", 0.0))
	):
		result["blocked"] = true
		after_block = blocked_hit_multiplier(t)
	var hit := 0.0
	for type: String in attack["parts"]:
		var part: float = maxf(0.0, attack["parts"][type]) * after_block
		if type == "physical":
			part *= 1.0 - armor_reduction(t, defender.get("armor", 0.0), part)
		else:
			part *= 1.0 - resistance_reduction(t, defender.get("resistance_pct", 0.0))
		var shock: int = attack.get("shock_stacks", 0)
		part *= taken_multiplier(t, shock, attack.get("wither_stacks", 0), type == "chaos")
		hit += part
	hit *= maxf(0.0, 1.0 + attack.get("taken_pct", 0.0) / PERCENT)
	var soaked := absorb(defender.get("barrier", 0.0), hit)
	result["damage"] = hit
	result["barrier"] = soaked["barrier"]
	result["life"] = defender["life"] - soaked["life_lost"]
	return result


# --- Damage over time --------------------------------------------------------


## Total of a "bleed", "ignite" or "wither" put on a mob by the hero. `hit` is
## the matching damage type before crit and before Armor or resistance.
static func dot_total(t: Dictionary, kind: String, hit: float, target_moving := false) -> float:
	var rules: Dictionary = t["damage_over_time"][kind]
	var total: float = hit * rules["pct_of_hit"] / PERCENT
	return total * rules.get("moving_multiplier", 1.0) if target_moving else total


static func dot_per_tick(t: Dictionary, kind: String, hit: float, target_moving := false) -> float:
	var rules: Dictionary = t["damage_over_time"]
	var ticks: float = rules[kind]["duration_seconds"] / rules["tick_seconds"]
	return dot_total(t, kind, hit, target_moving) / ticks


## The same effect put on the hero by a mob: `hit` is taken after Block, and a
## mob's effect is a fraction of a hero's, so it can't get around the warnings.
static func mob_dot_total(t: Dictionary, kind: String, hit: float, hero_moving := false) -> float:
	return dot_total(t, kind, hit, hero_moving) * t["damage_over_time"]["mob_dot_multiplier"]


# --- Mobs --------------------------------------------------------------------


static func mob_life(t: Dictionary, level: float, role: String, rank := "normal") -> float:
	var mobs: Dictionary = t["mobs"]
	var story_end: float = t["levelling"]["story_end_level"]
	var bend: float = mobs["life_slope_change_level"]
	var extra: float = mobs["life_extra_per_level"] * (minf(level, bend) - 1.0)
	extra += mobs["life_extra_per_level_late"] * maxf(0.0, minf(level, story_end) - bend)
	extra += mobs["life_extra_per_level_after_60"] * maxf(0.0, level - story_end)
	var growth: float = pow(t["reference_hit"]["growth_per_level"], level - 1.0)
	var life: float = mobs["life_at_level_1"] * growth * (1.0 + extra)
	return life * mobs["roles"][role]["life"] * mobs["ranks"][rank]["life"]


## Share of a damage type a mob takes: bosses resist every type, bruisers only Physical.
static func mob_taken(t: Dictionary, role: String, type := "physical") -> float:
	var key := "physical_taken_pct" if type == "physical" else "other_taken_pct"
	return t["mobs"]["roles"][role][key] / PERCENT


static func mob_hit(t: Dictionary, level: float, role: String, rank := "normal") -> float:
	var mobs: Dictionary = t["mobs"]
	var slope: float = 1.0 + mobs["damage_extra_per_level"] * (level - 1.0)
	var hit := reference_hit(t, level) * slope
	return hit * mobs["roles"][role]["damage"] * mobs["ranks"][rank]["damage"]


## True when an attack must show a warning first. `hit` includes the full worth
## of any damage over time it applies, on a moving hero.
static func needs_telegraph(t: Dictionary, hit: float, level: float) -> bool:
	return hit > base_life(t, level) * t["mobs"]["telegraph_above_pct_of_base_life"] / PERCENT


# --- Levelling ---------------------------------------------------------------


static func kill_xp(t: Dictionary, mob_level: float, rank := "normal", role := "chaser") -> float:
	var rules: Dictionary = t["levelling"]
	var xp: float = rules["kill_xp_at_level_1"] * pow(rules["kill_xp_growth"], mob_level - 1.0)
	return xp * t["mobs"]["ranks"][rank]["xp"] * t["mobs"]["roles"][role]["xp"]


## On-level normal kills needed to leave `level`.
static func kills_to_next(t: Dictionary, level: int) -> float:
	var rules: Dictionary = t["levelling"]
	var kills: float = rules["kills_first_level"] + rules["kills_added_per_level"] * (level - 1)
	kills = minf(kills, rules["kills_plateau"])
	var past_story := maxi(0, level + 1 - int(rules["story_end_level"]))
	return kills * pow(rules["endgame_kills_growth"], past_story)


static func xp_to_next(t: Dictionary, level: int) -> float:
	return kills_to_next(t, level) * kill_xp(t, level)


## Share of a mob's XP the hero gets. Full unless the mob is far below.
static func xp_share(t: Dictionary, hero_level: int, mob_level: int) -> float:
	var rules: Dictionary = t["levelling"]
	var too_low := maxi(0, hero_level - mob_level - int(rules["low_mob_grace_levels"]))
	var pct: float = PERCENT - too_low * rules["low_mob_xp_loss_per_level_pct"]
	return maxf(rules["low_mob_xp_floor_pct"], pct) / PERCENT


## Hours to go from one level to another on on-level mobs.
static func hours_between(t: Dictionary, from_level: int, to_level: int) -> float:
	var kills := 0.0
	for level in range(from_level, to_level):
		kills += kills_to_next(t, level)
	return kills / t["levelling"]["campaign_kills_per_minute"] / 60.0
