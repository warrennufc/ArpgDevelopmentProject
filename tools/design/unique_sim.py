#!/usr/bin/env python3
"""What the unique items of spec 0017 are worth, and how often a hero sees one.

    python3 tools/design/unique_sim.py           prints the tables (about a minute of computing, 20 to 40 s on four cores)
    python3 tools/design/unique_sim.py --write   puts them into the spec
    python3 tools/design/unique_sim.py --check   fails when the spec's tables are out of date
    python3 tools/design/unique_sim.py --seed 7  the tables with other dice
    python3 tools/design/unique_sim.py --tried   two more sets of drop rules in the tables, prints only
    python3 tools/design/unique_sim.py --smith   the heroes who also go to the smith (about 2 minutes), prints only

POWER. A hero with the average gear of loot_sim.py wears the unique, and then a good rare of the same slot, base and item
level: the average of the best of three such rares. Damage is a whole rotation of each build of his class in skill_fight.py,
on a boss (one target) and on a pack of five; staying alive is loot_sim.py's pack, and a boss fight played out here.
Power = damage x seconds he lasts, and 1.00 is the hero with the good rare.

DROPS. The heroes of loot_sim.py play the story with these uniques in the drops, by the rules of the spec and without them. A hero
counts a unique's effect for what the power table says. Home mobs are left out: loot_sim does not tell an elite from a rare.

What the specs leave open is an ASSUMPTION and stands in ASSUMED, so it can be argued with.
"""
import json
import math
import random
import statistics
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_pace as pace
import loot_sim as sim
from skill_data import SETUP, STAGGER_UP, load
from skill_fight import Fight
from skill_rules import CRIT_CAP
from skill_sim import build_at

FILE = sim.ROOT / "data" / "items" / "uniques.json"
SPEC = sim.ROOT / "docs" / "design" / "specs" / "0017-unique-items.md"
RULES = json.loads(FILE.read_text())
UNIQUES = {u["id"]: u for u in RULES["uniques"]}
BASES = {b["id"]: b for b in sim.BASES}
SKILLS = load()
HANDS = {"sparth": ("two_hand_axe",), "axe_targe": ("one_hand_axe", "shield"), "bow": ("bow",), "skeans": ("dagger", "dagger"),
         "staff": ("staff",), "wand_focus": ("wand", "focus")}
IN_HAND = {slot for slots in HANDS.values() for slot in slots}
for one_handed in ("one_hand_axe", "dagger", "wand"):  # loot_sim's heroes never hold them (0005: x0.6)
    sim.ADDED.setdefault(one_handed, 0.6)

BODY_HEROES = 20  # of each class, for the average gear
RARES = 200  # threes of rares
HEROES = 40  # of each class and set of drop rules
FIRST = min(u["item_level"] for u in RULES["uniques"])
ACTS = ((1, 15), (15, 30), (30, 45), (45, 60))
ASSUMED = {
    "fight_seconds": (90, 120),  # lengths averaged, so that one lucky last blow counts for little
    "boss_blows_avoided": {"warrior": 0.5, "ranger": 0.7, "mage": 0.7},  # as hard_pack.moving_hero in fundamentals.json
    "boss_fight_seconds": 80.0,  # skills/balance.md, kill times
    "front": {"boss": 0.9, "pack": 0.5},  # share of the blows a targe can block; the pack's is skill_sim's
    "blocks_a_second": {"boss": 0.27, "pack": 1.7},  # warrior.md, "Where the block uptimes come from"
    "read_the_blow": {"boss": 0.28, "pack": 0.20},  # share of the damage that meets an enemy he Dashed through in its blow
    "drawn_in": {"boss": 0.0, "pack": 0.25},  # share of a pack fight within 2 s of a Leap into the middle
    "dodge_ready": {"boss": 0.6, "pack": 0.6},  # share of the blows that come while his dodge is ready
    "lodged": 2,  # of a pack, stand within 2 m of the body the arrows are in
}
SKILLED = 0.9  # the same three shares for a player who hardly ever misses
SHARE_OF = {"read_the_blow": "read_the_blow", "drawn_in": "drawn_in", "kept_step": "dodge_ready"}


# --- Items ----------------------------------------------------------------------------------------
def span(line):
    """(lowest, highest) value of a unique's line, from the mod's own table."""
    mod, first, last = line
    tiers = {t["tier"]: t for t in sim.MODS[mod]["tiers"]}
    return tiers[first]["min"], tiers[last]["max"]


def shown(unique, line):
    """The range as the item shows it: a staff doubles spell damage, added damage has its weapon's share."""
    slot = BASES[unique["base"]]["slot"]
    times = 2 if line[0] == "spell_damage_pct" and slot == "staff" else sim.ADDED[slot] if line[0].startswith("added_") else 1
    return tuple(v * times for v in span(line))


def made(unique, rng=None):
    """The item itself, every line in the middle of its range, or rolled."""
    base = BASES[unique["base"]]
    twice = {"spell_damage_pct": 2} if base["slot"] == "staff" else {}
    at = rng.random if rng else lambda: 0.5
    mods = {}
    for line in unique["lines"]:
        low, high = span(line)
        mods[line[0]] = twice.get(line[0], 1) * (low + at() * (high - low))
    rolled = {k: v[0] + at() * (v[1] - v[0]) if isinstance(v, list) else v for k, v in base["implicit"].items()}
    base = {**base, "implicit": rolled}
    return {"slot": base["slot"], "rarity": "unique", "need": needs(unique), "base": base, "mods": mods, "unique": unique["id"],
            "item_level": unique["item_level"], "stats": {**sim.item_stats(base, mods, rng), unique["id"]: 1}}


def needs(unique):
    """Level he needs: spec 0005's rule, with the last tier of each line."""
    levels = [t["item_level"] for mod, _, last in unique["lines"] for t in sim.MODS[mod]["tiers"] if t["tier"] == last]
    return max(BASES[unique["base"]]["level_req"], math.ceil(sim.DROPS["level_requirement_share"] * max(levels)))


def rare(shop, base, item_level):
    """A rare on this base, rolled by spec 0005."""
    rng, mods, used = shop.rng, {}, {"prefix": 0, "suffix": 0}
    pools = shop.pool(base, item_level, shop.cls)
    for _ in range(rng.choices(*sim.MOD_COUNTS["rare"])[0]):
        odds = {n: w for kind, (names, weights) in pools.items() if used[kind] < sim.MOST_OF_A_KIND["rare"]
                for n, w in zip(names, weights) if n not in mods}
        if not odds:
            break
        name = rng.choices(list(odds), list(odds.values()))[0]
        used[sim.MODS[name]["type"]] += 1
        mods[name] = shop.roll(name, base["slot"], item_level)[0]
    return sim.item_stats(sim.rolled_base(base, rng), mods, rng)


def newest(slot, item_level, material=None):
    can = [b for b in sim.BASES if b["slot"] == slot and b.get("material") == material and b["drop_level"] <= item_level]
    return max(can, key=lambda b: b["drop_level"])


# --- The hero -------------------------------------------------------------------------------------
def total(*parts):
    out = {}
    for part in parts:
        for k, v in part.items():
            out[k] = out.get(k, 0.0) + v
    return out


def average(parts):
    return {k: v / len(parts) for k, v in total(*parts).items()}


def half(stats):
    """One of two skeans: what is counted for the weapon itself is the mean of both hands."""
    return {k: v / 2 if k in ("weapon", "crit", "attack_speed_pct") else v for k, v in stats.items()}


class Diary(sim.Hero):
    """Keeps what he wore at each level."""

    def __init__(self, hero_class):
        super().__init__(hero_class)
        self.wore = {}

    def level_up(self):
        super().level_up()
        self.wore[self.level] = dict(self.worn)


def diary(job):
    hero = Diary(job[0])
    sim.play((*job, max(u["item_level"] for u in RULES["uniques"])), hero_type=lambda _: hero)
    return job[0], {lv: hero.wore[lv] for lv in {u["item_level"] for u in RULES["uniques"]}}


class Body:
    """The average hero of a class at a level, without the places under test. Places in hand are good rares."""

    def __init__(self, wore, hero_class, level):
        self.cls, self.level, self.wore = hero_class, level, wore
        self.hero = sim.Hero(hero_class)
        self.hero.level = level
        self.shop = sim.Shop(hero_class, random.Random(f"{sim.SEED} rares {hero_class} {level}"))
        self.hands, self.odds = {}, {}

    def rest(self, *slots):
        """Everything he wears but his hands and these slots."""
        gone = {"ring_1" if s == "ring" else s for s in slots} | {self.hero.weapon}
        return average([total(*(s for place, s in worn.items() if place not in gone)) for worn in self.wore])

    def good_rare(self, slot, base=None):
        """The average of the best of three rares of this slot and level, by damage x seconds he lasts."""
        key = (slot, base and base["id"])
        if key not in self.hands:
            base = base or newest(slot, self.level)
            rest = self.rest(slot)
            if slot not in IN_HAND or slot in ("shield", "focus"):  # something to strike with, so that damage lines count
                weapon = newest(self.hero.weapon, self.level)
                rest = total(rest, sim.item_stats(weapon, {}, self.shop.rng))

            def worth(stats):
                worn = total(rest, stats)
                return self.hero.score(worn) * blocked(worn, "pack")

            threes = [[(worth(s), i, s) for i, s in enumerate(rare(self.shop, base, self.level) for _ in range(3))] for _ in range(RARES)]
            self.hands[key] = average([max(three)[2] for three in threes])
            par = worth(self.hands[key])
            self.odds[key] = [s[0] / par for three in threes for s in three]  # every single rare against the good one
        return self.hands[key]

    def wearing(self, setup, slot, stats):
        """His totals with this item, and good rares in the hands it leaves free."""
        parts, free = [self.rest(slot)], list(HANDS[setup])
        if slot in free:
            free.remove(slot)
        parts += [half(s) if hand == "dagger" else s for hand, s in [(h, self.good_rare(h)) for h in free] + [(slot, stats)]]
        return total(*parts)


def blocked(t, fight):
    """How many times longer he lasts for his Block."""
    points = t.get("block_chance", 0)
    chance = sim.curve(points, sim.RULES["defences"]["block_k"]) * ASSUMED["front"][fight]
    return 1 / (1 - chance * sim.RULES["defences"]["block_damage_removed_pct"] / 100)


def boss_lasts(hero, t, wait=None):
    """Seconds he lasts against a boss he moves around: everything he can lose in a fight of the usual length (life, what he
    heals, every barrier that fills again), over what the boss deals to him a second."""
    d, level = sim.RULES["defences"], hero.level
    wait = wait or d["mana_barrier_unhit_seconds"]
    s, hit = hero.sheet(t), sim.reference_hit(level)
    life = sim.RULES["life"]["base_in_reference_hits"] * hit * (1 + s["stamina"] / 100)
    role = sim.RULES["mobs"]["roles"]["boss"]
    step, blow = role["attack_interval"], role["damage"] * hit * (1 + sim.RULES["mobs"]["damage_extra_per_level"] * (level - 1))

    def points(attribute):
        return s["main_attribute"] if attribute == hero.main else t.get(attribute, 0)

    more = {k: 1 + sim.RULES["attributes"]["defence_pct_per_attribute"] * points(a) / 100
            for k, a in (("armor", "strength"), ("dodge", "agility"), ("mana_barrier", "intellect"))}
    elemental = sim.RULES["acts"][sim.act_of(level)]["elemental_share_pct"] / 100
    armor = sim.curve(s["armor"] * hit * more["armor"], d["armor_k_per_hit"] * blow)
    blow *= ((1 - elemental) * (1 - armor) + elemental * (1 - s["resistance_pct"] / 100)) / blocked(t, "boss")
    chance = (1 - ASSUMED["boss_blows_avoided"][hero.cls]) * \
        (1 - sim.curve(s["dodge"] * hit * more["dodge"], d["dodge_k_per_reference_hit"] * hit))
    full = min(s["mana_barrier"] * hit * more["mana_barrier"], life)
    regen = life * (sim.RULES["life"]["regen_pct_per_second"] + s["life_regen_pct"]) / 100
    heal = life * s["life_on_hit_pct"] / 100 * sim.heals_a_second(hero.cls, s["speed_pct"])
    rng, barrier, unhit, steps = random.Random(1), full, 99.0, 6000
    healed = soaked = dealt = 0.0
    for _ in range(steps):
        quiet = max(0.0, min(step, unhit + step - wait))  # of this step, the seconds after the wait
        healed += regen * (step + quiet) + heal * step
        barrier = min(full, barrier + full * quiet / d["mana_barrier_refill_seconds"])
        unhit += step
        if rng.random() < chance:
            soaked += min(barrier, blow)
            dealt += blow
            barrier, unhit = max(barrier - blow, 0.0), 0.0
    fights = steps * step / ASSUMED["boss_fight_seconds"]
    return (life + (healed + soaked) / fights) / (dealt / (steps * step))


# --- The fights -----------------------------------------------------------------------------------
class Duel(Fight):
    """skill_fight's rotation with this hero's own gear, and the effects of the uniques he wears."""

    def __init__(self, build, hero, t, effects=(), **kw):
        super().__init__(SKILLS, build, **kw)
        s = hero.sheet(t)
        self.sp = (t.get("weapon", 0) + t.get("added", 0)) * self.factor
        self.inc = s["main_attribute"] * sim.RULES["attributes"]["damage_pct_per_main_attribute"] + s["mage_spell_damage_pct"]
        self.gear = {"crit_chance": s["crit_chance_pct"], "crit_damage": s["crit_damage_pct"] - 100, "speed": s["speed_pct"]}
        self.also = {"cdr": t.get("cooldown_recovery_pct", 0), "inc_dot": t.get("dot_damage_pct", 0)}
        self.reaction = 1 + t.get("reaction_damage_pct", 0) / 100
        self.does = {e["id"]: e for e in effects}
        self.where = "boss" if self.n == 1 else "pack"
        self.lodged = self.lodged_until = self.lit_basics = self.lit_end = self.bashed = 0
        self.counted = False
        if self.has("drawn_in") and self.n > 1:
            near = ASSUMED["drawn_in"]["pack"]
            self.spread = tuple(x + near * (1 - x) for x in self.spread)

    def has(self, effect):
        return effect in self.does

    def stat(self, stat, skill=None):
        return super().stat(stat, skill) + self.also.get(stat, 0)

    def burst(self, x, kind, pct, mult, element):
        super().burst(x, kind, pct * (self.reaction if kind in ("shatter", "overload") else 1), mult, element)

    def one_skill(self, k):
        found = super().one_skill(k)
        if self.has("spent_momentum") and k == "sundering_strike":
            found["unique"] = self.does["spent_momentum"]["bonus_damage_pct_per_stack"] * self.held()
        return found

    def held(self):
        """The stacks the strike counts: never more than five, also in Red Harvest."""
        return min(self.stacks, self.does["spent_momentum"]["most_stacks"]) if self.t - self.last_hit < 2 else 0

    def value(self, k):
        if self.has("spent_momentum") and k == "sundering_strike" and self.held() < 4:
            return 0  # he waits for his stacks
        return super().value(k)

    def amounts(self, k):
        direct, dot = super().amounts(k)
        if self.has("loaded_targe") and k == "shield_bash":
            loads = ASSUMED["blocks_a_second"][self.where] * min(self.t - self.bashed, self.does["loaded_targe"]["seconds"])
            direct += self.does["loaded_targe"]["damage_pct_sp"] * min(loads, self.does["loaded_targe"]["most"])
        if self.has("far_ring") and k == "hoar_ring":
            direct *= 1 + self.does["far_ring"]["way_back_damage_pct"] / 100
        if self.has("the_way_back") and k == "cutthroat_step":
            direct *= 1 + self.does["the_way_back"]["damage_pct_of_step"] / 100
        if self.has("called_back") and k == "ball_of_starlight":
            direct *= 1 + self.does["called_back"]["extra_strikes"] / 5
        return direct, dot

    def cast_time(self, k):
        wind, whole = super().cast_time(k)
        return wind, whole + (0.25 if self.has("the_way_back") and k == "cutthroat_step" else 0)

    def reach(self, k):
        n = super().reach(k)
        if self.has("loaded_targe") and k == "shield_bash":
            beside = self.does["loaded_targe"]["beside_pct"] / 100
            n = 1 + beside * min(len(self.alive()) - 1, 2)
        if self.has("drawn_in") and self.n > 1 and self.tag(k) == "melee" and n >= 2:
            n += ASSUMED["drawn_in"]["pack"] * min(1, len(self.alive()) - n)
        return n

    def victim(self, x, skill, element):
        m = super().victim(x, skill, element)
        marks = 0
        if self.has("read_the_blow"):
            marks += self.does["read_the_blow"]["bonus_taken_pct"] * ASSUMED["read_the_blow"][self.where]
        if self.has("drawn_in") and self.n > 1:
            marks += self.does["drawn_in"]["bonus_taken_pct"] * ASSUMED["drawn_in"]["pack"]
        taken = 5 * x.shock if x.shock_end > self.t else 0  # what Fight.victim adds up: a mark joins that sum
        taken += self.passive("fear_feeds") * (1 if self.on("keening") else STAGGER_UP)
        taken += self.passive("snare_trap", "taken") if x.taken > self.t else 0
        return m * (1 + marks / (100 + taken))

    def press(self, k):
        began = self.t
        self.counted = self.counted or k != "basic"
        super().press(k)
        if k == "shield_bash":
            self.bashed = began

    def land(self, k, shares, direct, dot, mult, dot_mult, cast, n, i):
        live = self.alive()
        if k == "basic" and live:
            if self.counted and self.has("counted_stroke"):
                self.cd = {j: c - (self.does["counted_stroke"]["seconds_off"] - 0.25) for j, c in self.cd.items()}
            self.counted = False
            if self.lit_basics and self.lit_end > self.t:
                self.lit_basics -= 1
                shares, mult = (1, 1, 1), mult * (1 + self.does["lit_staff"]["bonus_damage_pct"] / (100 + self.inc))
                super().land(k, shares, direct, dot, mult, dot_mult, cast, n, i)
                for x, _ in zip(live, shares):
                    if x.life > 0:
                        self.dot(x, "ignite", self.does["lit_staff"]["ignite_pct_sp"], 4, "ignite", self.source("fireball", True))
                return
        super().land(k, shares, direct, dot, mult, dot_mult, cast, n, i)
        if not live:
            return
        if self.has("spent_momentum") and k == "sundering_strike" and not self.on("red_harvest"):
            self.stacks = 0
        if self.has("lit_staff") and k == "fireball":
            self.lit_basics, self.lit_end = self.does["lit_staff"]["basics"], self.t + self.does["lit_staff"]["seconds"]
        if self.has("lodged_arrows"):
            if k == "basic":
                self.lodged = min(self.does["lodged_arrows"]["most"], (self.lodged if self.lodged_until > self.t else 0) + 1)
                self.lodged_until = self.t + self.does["lodged_arrows"]["seconds"]
            elif k == "blast_shot" and self.lodged_until > self.t:
                crit = self.crit(min(CRIT_CAP, self.gear["crit_chance"] + self.aim() + self.stat("crit_chance", k)), k)
                for x in self.alive()[:ASSUMED["lodged"]]:
                    self.hurt(x, self.lodged * self.does["lodged_arrows"]["damage_pct_sp"] / 100 * self.sp * mult / crit *
                              self.victim(x, "lodged", "physical"), "lodged")
                self.lodged = 0


def damage(build, hero, t, n, effects=()):
    return statistics.mean(Duel(build, hero, t, effects, n=n, length=s).run().dps for s in ASSUMED["fight_seconds"])


def endures(hero, t, fight, effects=()):
    wait = min((e["unhit_seconds"] for e in effects if "unhit_seconds" in e), default=None)
    seconds = boss_lasts(hero, t, wait) if fight == "boss" else hero.lasts(t) * blocked(t, "pack")
    for e in effects:
        if e["id"] == "kept_step":
            seconds /= 1 - ASSUMED["dodge_ready"][fight] * e["less_taken_pct"] / 100
    return seconds


def classes(unique):
    return (unique["class"],) if unique["class"] else tuple(sim.CLASSES)


def builds(hero_class, level, slot):
    """Every written build that can use an item of this slot."""
    for row in (b for b in SKILLS[hero_class]["builds"] if b["level"] == 60):
        if slot not in IN_HAND or slot in HANDS[row["setup"]]:
            yield build_at(SKILLS, hero_class, row["build"], level)


def uses(unique, build):
    """Whether this build has the thing the unique changes: a skill must be on its bar, a rule is everybody's."""
    return unique["changes"] not in SKILLS[build["class"]]["acts"] or unique["changes"] in build["bar"]


def users(unique, hero_class, level):
    """The share of his class's builds that use it at this level: a core skill leaves most bars in act 3."""
    return statistics.mean(uses(unique, b) for b in builds(hero_class, level, BASES[unique["base"]]["slot"]))


def power_of(job):
    """[{build, and damage and life on a boss and a pack against the good rare, with the effect and without}] of one unique."""
    name, bodies, seed = job
    sim.SEED = seed
    unique, out = UNIQUES[name], []
    item, level = made(unique), unique["item_level"]
    slot = item["slot"]
    for cls in classes(unique):
        body = Body(bodies[cls], cls, level)
        plain = BASES[unique["base"]] if slot in ("ring", "amulet", "belt") else newest(slot, level, item["base"].get("material"))
        against, singles = body.good_rare(slot, plain), body.odds[slot, plain["id"]]
        for build in builds(cls, level, slot):
            mine, other = (body.wearing(build["setup"], slot, s) for s in (item["stats"], against))
            row = {"build": build["build"], "class": cls, "uses": uses(unique, build)}
            for fight, n in (("boss", 1), ("pack", 5)):
                base = damage(build, body.hero, other, n), endures(body.hero, other, fight)
                for key, effects in (("with", (unique["effect"],)), ("without", ())):
                    row[fight, key] = (damage(build, body.hero, mine, n, effects) / base[0],
                                       endures(body.hero, mine, fight, effects) / base[1])
                if SHARE_OF.get(unique["effect"]["id"]):
                    usual, now = ASSUMED[SHARE_OF[unique["effect"]["id"]]], {"boss": SKILLED, "pack": SKILLED}
                    ASSUMED[SHARE_OF[unique["effect"]["id"]]] = now
                    row[fight, "skilled"] = (damage(build, body.hero, mine, n, (unique["effect"],)) / base[0],
                                             endures(body.hero, mine, fight, (unique["effect"],)) / base[1])
                    ASSUMED[SHARE_OF[unique["effect"]["id"]]] = usual
            row["beaten"] = statistics.mean(x > both(row) for x in singles)
            out.append(row)
    return name, out


def together(job):
    """What all the effects a build can wear at once are worth, on top of the same good rares: the smallest and the largest."""
    hero_class, bodies, seed = job
    sim.SEED, level = seed, max(u["item_level"] for u in RULES["uniques"])
    body, found = Body(bodies[hero_class], hero_class, level), []
    for build in (b for setup in HANDS for b in builds(hero_class, level, HANDS[setup][0]) if b["setup"] == setup):
        hands = HANDS[build["setup"]]
        effects = [u["effect"] for u in RULES["uniques"] if u["class"] in (None, hero_class) and
                   (BASES[u["base"]]["slot"] not in IN_HAND or BASES[u["base"]]["slot"] in hands)]
        t = body.wearing(build["setup"], hands[0], body.good_rare(hands[0]))
        gains = [damage(build, body.hero, t, n, effects) / damage(build, body.hero, t, n) *
                 endures(body.hero, t, fight, effects) / endures(body.hero, t, fight) for fight, n in (("boss", 1), ("pack", 5))]
        found.append((math.sqrt(math.prod(gains)), build["build"], len(effects)))
    return hero_class, min(found), max(found)


def both(row, key="with"):
    """Overall power: damage x life, boss and pack alike."""
    return math.sqrt(math.prod(row["boss", key]) * math.prod(row["pack", key]))


def summary(unique, rows):
    """The unique with the builds that use it, and with every build of the class."""
    mean, using = statistics.geometric_mean, [r for r in rows if r["uses"]]
    meant = [r for r in using if unique["build"] in ("any", r["build"])]
    top = max(meant, key=lambda r: max(math.prod(r[f, "with"]) for f in ("boss", "pack")))
    niche = {f: math.prod(top[f, "with"]) for f in ("boss", "pack")}
    skilled = [math.prod(r[f, "skilled"]) for r in using for f in ("boss", "pack") if (f, "skilled") in r]
    return {"boss": mean(math.prod(r["boss", "with"]) for r in using), "pack": mean(math.prod(r["pack", "with"]) for r in using),
            "overall": mean(both(r) for r in using), "class": mean(both(r) for r in rows),
            "using": f"{len(using)} of {len(rows)}", "lines": mean(both(r, "without") for r in rows),
            "top": top["build"], "niche": max(niche.values()), "niche_fight": max(niche, key=niche.get),
            "beaten": statistics.mean(r["beaten"] for r in using), "skilled": max(skilled, default=None),
            "effect": {c: mean(both(r) / both(r, "without") for r in using if r["class"] == c) for c in {r["class"] for r in using}}}


def worth_at(sums):
    """{unique: {class: [what its effect is worth at each level]}}: nothing for a build without its skill on the bar."""
    return {name: {c: [gain ** users(UNIQUES[name], c, max(lv, UNIQUES[name]["item_level"])) for lv in range(61)]
                   for c, gain in x["effect"].items()} for name, x in sums.items()}


def powers(pool):
    wore = {}
    for cls, by_level in pool.map(diary, [(c, i) for c in sim.CLASSES for i in range(BODY_HEROES)], chunksize=5):
        for level, worn in by_level.items():
            wore.setdefault(level, {}).setdefault(cls, []).append(worn)
    jobs = [(u["id"], wore[u["item_level"]], sim.SEED) for u in RULES["uniques"]]
    last = wore[max(wore)]
    return dict(pool.map(power_of, jobs)), list(pool.map(together, [(c, last, sim.SEED) for c in sim.CLASSES]))


# --- The drops ------------------------------------------------------------------------------------
class UniqueShop(sim.Shop):
    """loot_sim's drops with real uniques instead of its placeholder, a rare with 5 mods."""
    drop, always = RULES["drop"], False

    def __init__(self, hero_class, rng):
        super().__init__(hero_class, rng)
        self.seen, self.holds = [], (sim.Hero(hero_class).weapon,)

    def item(self, mob_level, rank="normal", at_least="", for_class=False):
        item_level, names = mob_level + sim.RANK_ITEM_LEVEL[rank], list(sim.RARITY)
        more = [sim.RARITY[n] * (1 if n == "common" else sim.RANK_RARITY[rank]) for n in names]
        act = sim.act_of(mob_level - (rank == "boss"))
        none = not any(act == a and UNIQUES[n]["class"] in (None, self.cls) for a, n in self.seen)
        sure = rank == "boss" and not at_least and self.drop["boss_makes_up_for_an_act_without"] and (none or self.always)
        rarity = at_least or ("unique" if sure else self.rng.choices(names, more)[0])
        found = self.unique(item_level) if rarity == "unique" else None
        if found is None:  # nothing so low yet: still a rare with 5 mods
            return super().item(mob_level, rank, rarity, for_class)
        self.seen.append((act, found["id"]))
        mine = BASES[found["base"]]["slot"] in (*sim.SLOTS[self.cls], "ring") and found["class"] in (None, self.cls)
        return made(found, self.rng) if mine else None

    def unique(self, item_level):
        """Which one: his class or not, near his level, and more likely one he has not had."""
        own, had = self.rng.random() < self.drop["own_class"], {name for _, name in self.seen}
        can = [u for u in RULES["uniques"] if item_level - self.drop["levels_below"] <= u["item_level"] <= item_level and
               (u["class"] in (None, self.cls)) == own]
        if self.drop.get("fits_his_hands_first"):  # what goes in other hands than his only when nothing else is there
            can = [u for u in can if BASES[u["base"]]["slot"] not in IN_HAND or BASES[u["base"]]["slot"] in self.holds] or can
        odds = [self.drop["found_before_weight" if u["id"] in had else "not_yet_found_weight"] for u in can]
        return self.rng.choices(can, odds)[0] if can else None


def knows_effects(hero_type, gains):
    """A hero who counts an effect for what the power table says it is worth to his class."""
    class Knowing(hero_type):
        def score(self, t):
            worth = super().score(t)
            for name in t:
                if name in UNIQUES:
                    worth *= gains[name][self.cls][self.level]
            return worth
    return Knowing


ODDS = {**RULES["drop"], "own_class": sim.OWN_CLASS, "fits_his_hands_first": False, "boss_makes_up_for_an_act_without": False}
KINDS = {"none": (None, "No uniques yet: a rare with 5 mods instead"),
         "odds": (ODDS, "Uniques, with the odds of `drops.json` and nothing else"),
         "spec": (RULES["drop"], "**This spec: one he can wear, and the boss makes up for an act without**")}
TRIED = {"hands": ({**RULES["drop"], "fits_his_hands_first": False}, "As the spec, but also for hands he doesn't fight with"),
         "own": ({**RULES["drop"], "boss_makes_up_for_an_act_without": False}, "Always one he can wear, no help from the boss"),
         "every": (RULES["drop"], "Always one he can wear, and a sure one from each act's boss")}


def shop_of(kind, shops):
    """loot_sim's shop with these drop rules. Every one that is opened is added to shops."""
    rules = {**KINDS, **TRIED}[kind][0]

    class Shop(UniqueShop if rules else sim.Shop):
        drop, always = rules, kind == "every"

        def __init__(self, *args):
            super().__init__(*args)
            shops.append(self)
    return Shop


def story(job):
    """One hero's story: when he found something better, which uniques he saw and how long he wore them."""
    hero_class, number, kind, gains, seed = job
    sim.SEED, shops, plain = seed, [], sim.Shop
    hero = knows_effects(sim.Hero, gains)(hero_class)
    ranks, a_minute = sim.RULES["mobs"]["ranks"], sim.RULES["levelling"]["campaign_kills_per_minute"]
    log, since, spells, minutes = [], {}, [], 0.0

    def watch(_, rank, items):
        nonlocal minutes
        minutes += ranks[rank]["xp"] / a_minute
        new = {place: stats for place, stats in hero.worn.items() if place not in since or since[place][0] is not stats}
        for place, stats in new.items():
            if place in since:
                spells.append((*since[place], minutes))
            since[place] = (stats, minutes, hero.level)
        log.append((minutes, hero.level, rank, len(items), [], bool(new) and len(log) > 0, bool(new)))

    sim.Shop = shop_of(kind, shops)
    try:
        sim.play((hero_class, number, sim.RULES["levelling"]["story_end_level"]), watch, lambda _: hero)
    finally:
        sim.Shop = plain
    worn = [(name, until - put_on) for stats, put_on, _, until in spells for name in stats if name in UNIQUES]
    rest = [until - put_on for stats, put_on, level, until in spells if level >= FIRST and not any(n in UNIQUES for n in stats)]
    put_on = worn + [(name, None) for stats, *_ in since.values() for name in stats if name in UNIQUES]
    t = hero.totals()
    lasts = hero.lasts(t)
    return kind, {"class": hero_class, "log": log, "seen": getattr(shops[0], "seen", []), "put_on": len(put_on), "worn": worn,
                  "rest": rest, "damage": hero.score(t) / lasts, "lasts": lasts}


def smith_story(job):
    """One hero of smith_sim.py with these drops. kind is (drops, player)."""
    import smith_sim as smith
    hero_class, number, (kind, player), gains, seed = job
    sim.SEED, plain, customer = seed, sim.Shop, smith.Customer
    sim.Shop, smith.Customer = shop_of(kind, []), knows_effects(smith.Customer, gains)
    silver = smith.RULES["silver_from_breaking"]
    usual = silver["unique"]
    if KINDS[kind][0]:  # smith.json still says 10, and the spec proposes this
        silver["unique"] = KINDS[kind][0]["silver_from_breaking"]
    try:
        return (kind, player), smith.watched((hero_class, number, player))
    finally:
        sim.Shop, smith.Customer, silver["unique"] = plain, customer, usual


def grouped(pool, play, kinds, gains, heroes):
    out = {}
    jobs = [(c, i, k, gains, sim.SEED) for k in kinds for c in sim.CLASSES for i in range(heroes)]
    for kind, hero in pool.map(play, jobs, chunksize=4):
        out.setdefault(kind, []).append(hero)
    return out


# --- The tables -----------------------------------------------------------------------------------
def words(unique):
    """The special line with its numbers."""
    return unique["line"].format(**unique["effect"])


def name(build):
    return build.replace("_", " ").capitalize()


def number(value):
    return f"{value:.2f}".rstrip("0").rstrip(".") if value < 1 else f"{value:.0f}"  # as GearItem.number() writes it


def line_words(unique, line):
    low, high = (number(max(v, 1) if line[0].startswith("added_") else v) for v in shown(unique, line))
    return sim.MODS[line[0]]["label"].replace("#", low if low == high else f"{low}-{high}", 1)


def item_table():
    out = ["| Item | Base, item level | Needs level | Its four lines | Home |", "| --- | --- | --- | --- | --- |"]
    for u in RULES["uniques"]:
        out.append(f"| **{u['name']}** ({u['class'].capitalize() if u['class'] else 'any class'}, act {u['act']}) | {BASES[u['base']]['name']}, "
                   f"{u['item_level']} | {needs(u)} | {'; '.join(line_words(u, x) for x in u['lines'])} | {u['home']['name']} |")
    return out


def power_table(sums, whole):
    out = ["| Item | Builds that use it | With them: boss | Pack | Overall | All builds of the class | Its lines alone | In its own niche | "
           "Played at 90% | Single rares that beat it |", "| --- |" + " --- |" * 9]
    for unique, x in sums.items():
        who = f"{name(x['top'])}, {x['niche_fight']}"
        out.append(f"| {UNIQUES[unique]['name']} | {x['using']} | {x['boss']:.2f} | {x['pack']:.2f} | **{x['overall']:.2f}** | {x['class']:.2f} | "
                   f"{x['lines']:.2f} | {x['niche']:.2f} ({who}) | " + (f"{x['skilled']:.2f}" if x["skilled"] else "") + f" | {x['beaten']:.0%} |")
    last = max(u["item_level"] for u in RULES["uniques"])
    return out + ["", f"All the effects one hero can wear at once (at most six of the set), at level {last}, every line left out: " + "; ".join(
        f"{c.capitalize()} {low[0]:.2f} ({name(low[1])}) to {high[0]:.2f} ({name(high[1])})" for c, low, high in whole) + "."]


def unlucky(values, end):
    return statistics.quantiles(values, n=10)[end]


def waits(heroes):
    out = []
    for h in heroes:
        start = next(e[0] for e in h["log"] if e[1] >= 5)
        out.append(pace.longest_wait(h["log"], start, h["log"][-1][0]))
    return statistics.median(out), unlucky(out, -1)


def rate(heroes, first, last, column=6):
    found = []
    for h in heroes:
        part = [e for e in h["log"] if first <= e[1] < last]
        found.append(sum(e[column] for e in part) / ((part[-1][0] - part[0][0]) / 60))
    return statistics.mean(found)


def mine(hero):
    """The uniques his class can wear, as (act, name)."""
    return [(a, n) for a, n in hero["seen"] if UNIQUES[n]["class"] in (None, hero["class"])]


def better(heroes, plain, key):
    return 100 * (statistics.geometric_mean(a[key] / b[key] for a, b in zip(heroes, plain)) - 1)


def drop_tables(runs):
    names = {**KINDS, **TRIED}
    lines = ["| Drops | Uniques his class can wear, act 1 / 2 / 3 / 4 | By the story's end | Unluckiest 1 in 10 | Different ones | "
             "He puts on | See none in act 2 / 3 / 4 |", "| --- | --- | --- | --- | --- | --- | --- |"]
    for kind in (k for k in runs if k != "none"):
        heroes = runs[kind]
        by_act = [[sum(a == act for a, _ in mine(h)) for h in heroes] for act in "1234"]
        all_ = [len(mine(h)) for h in heroes]
        lines.append(f"| {names[kind][1]} | " + " / ".join(f"{statistics.mean(x):.1f}" for x in by_act) +
                     f" | {statistics.mean(all_):.1f} | {unlucky(all_, 0):.0f} | {statistics.mean(len({n for _, n in mine(h)}) for h in heroes):.1f} | "
                     f"{statistics.mean(h['put_on'] for h in heroes):.1f} | " +
                     " / ".join(f"{statistics.mean(x == 0 for x in row):.0%}" for row in by_act[1:]) + " |")
    lines += ["", "| Drops | Longest wait for an upgrade: usual hero | Unluckiest 1 in 10 | Upgrades an hour, act 2 / 3 / 4 | "
              "Damage at level 60 | Seconds he lasts |", "| --- | --- | --- | --- | --- | --- |"]
    for kind, heroes in runs.items():
        usual, late = waits(heroes)
        more = [f"{better(heroes, runs['none'], k):+.0f}%" for k in ("damage", "lasts")] if kind != "none" else ["", ""]
        lines.append(f"| {names[kind][1]} | {usual:.0f} min | {late:.0f} min | " +
                     " / ".join(f"{rate(heroes, *act):.1f}" for act in ACTS[1:]) + f" | {more[0]} | {more[1]} |")
    spec = runs["spec"]
    lines += ["", f"A unique he puts on is worn for {statistics.mean(m for h in spec for _, m in h['worn']) / 60:.1f} hours until something "
              f"replaces it, any other item from level {FIRST} on for {statistics.mean(m for h in spec for m in h['rest']) / 60:.1f} hours "
              "(those still worn at level 60 left out)."]
    return lines


def smith_table(found):
    lines = ["| Drops, player | Longest wait: usual hero | Unluckiest 1 in 10 | Upgrades an hour, act 2 / 3 / 4 | Of them from the floor |",
             "| --- | --- | --- | --- | --- |"]
    for (kind, player), heroes in found.items():
        usual, late = waits(heroes)
        lines.append(f"| {KINDS[kind][1].strip('*')}; {player} | {usual:.0f} min | {late:.0f} min | " +
                     " / ".join(f"{rate(heroes, *a, 5):.1f}" for a in ACTS[1:]) + " | " +
                     " / ".join(f"{rate(heroes, *a):.1f}" for a in ACTS[1:]) + " |")
    levels = (15, 30, 45, 60)
    lines += ["", "| Damage / seconds he lasts | " + " | ".join(f"Level {lv}" for lv in levels) + " |", "| --- |" + " --- |" * 4]
    for what, one, other in (("The smith, without uniques", ("none", "patient"), ("none", "none")),
                             ("The smith, with uniques", ("spec", "patient"), ("spec", "none")),
                             ("Uniques, without the smith", ("spec", "none"), ("none", "none")),
                             ("Uniques, with the smith", ("spec", "patient"), ("none", "patient")),
                             ("Both", ("spec", "patient"), ("none", "none"))):
        cells = []
        for lv in levels:
            a, b = ([h["strength"][lv] for h in found[k]] for k in (one, other))
            cells.append(" / ".join(f"{better(a, b, key):+.0f}%" for key in ("damage", "lasts")))
        lines.append(f"| {what} | " + " | ".join(cells) + " |")
    return lines


def main():
    if "--seed" in sys.argv:
        sim.SEED = int(sys.argv[sys.argv.index("--seed") + 1])
    made_by = "_Generated by `tools/design/unique_sim.py` from `data/items/uniques.json`. Do not edit by hand._"
    with ProcessPoolExecutor() as pool:
        found, whole = powers(pool)
        sums = {name: summary(UNIQUES[name], rows) for name, rows in found.items()}
        gains = worth_at(sums)
        if "--smith" in sys.argv:
            kinds = [(k, p) for k in ("none", "spec") for p in ("none", "patient")]
            print("\n".join(smith_table(grouped(pool, smith_story, kinds, gains, HEROES))))
            return
        runs = grouped(pool, story, [*KINDS, *(TRIED if "--tried" in sys.argv else ())], gains, HEROES)
    blocks = {"items": item_table(), "power": power_table(sums, whole), "drops": drop_tables(runs)}
    if not {"--write", "--check"} & set(sys.argv):
        print("\n\n".join("\n".join(b) for b in blocks.values()))
        return
    old = new = SPEC.read_text()
    for name, block in blocks.items():
        start, end = f"<!-- {name}:start -->", f"<!-- {name}:end -->"
        new = new.split(start)[0] + start + "\n" + "\n".join([made_by, "", *block]) + "\n" + end + new.split(end)[1]
    if "--write" in sys.argv:
        SPEC.write_text(new)
    elif new != old:
        raise SystemExit("Spec 0017's tables are out of date. Run tools/design/unique_sim.py --write")


if __name__ == "__main__":
    main()
