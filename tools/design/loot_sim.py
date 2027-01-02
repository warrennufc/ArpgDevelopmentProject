#!/usr/bin/env python3
"""Plays loot drops for many heroes and works out the average one: expected_hero in fundamentals.json.

    python3 tools/design/loot_sim.py           the average hero against the rows in the file, and the tables
    python3 tools/design/loot_sim.py --write   puts the rows and the tables into the file and into doc 04
    python3 tools/design/loot_sim.py --check   fails when either is out of date

The item files own every item number (data/items/, spec 0005), fundamentals.json every rule of
combat and levelling. What the specs leave open is an ASSUMPTION and stands in ASSUMED below, so it can be argued with.

A hero starts with a plain weapon and nothing else, and kills his way from level 1 to 100 in zones of his own level. He
looks at every item he may wear and puts it on if it makes him better overall: (damage per second) x (seconds he lasts
standing in his act's usual pack). He wears two-handed weapons and only armour that leads with his class's defence. He
never trades, crafts or farms. A row is the mean of the three classes, except the four that belong to one of them.
The skill row is not worked out here: it belongs to the skill trees (skill_sim.py).
"""
import json
import random
import re
import statistics
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RULES_FILE = ROOT / "data" / "balance" / "fundamentals.json"
DOC = ROOT / "docs" / "design" / "fundamentals" / "04-balance-targets.md"
MARK = ("<!-- loot:start -->", "<!-- loot:end -->")
RULES = json.loads(RULES_FILE.read_text())
DROPS = json.loads((ROOT / "data" / "items" / "drops.json").read_text())
BASES = json.loads((ROOT / "data" / "items" / "gear_bases.json").read_text())["bases"]
MODS = {m["id"]: m for m in json.loads((ROOT / "data" / "items" / "gear_mods.json").read_text())["mods"]}

HEROES = 200  # of each class
ENDGAME_HEROES = 40  # of them play on to level 100, which takes 20 times the kills of level 60
SEED = 20261228
LEVELS = [1, 8, 15, 23, 30, 38, 45, 53, 60, 100]  # act borders and the middle of each act, where the targets are checked
CLASSES = {"warrior": ("plate", "two_hand_axe", "strength", "armor"),
           "ranger": ("leather", "bow", "agility", "dodge"),
           "mage": ("runecloth", "staff", "intellect", "mana_barrier")}
MAIN = {"plate": "strength", "leather": "agility", "runecloth": "intellect"}
WEAPON_CLASS = {b["slot"]: b["class"] for b in BASES if "class" in b}
HYBRIDS_FROM = min(b["drop_level"] for b in BASES if "_" in b.get("material", ""))  # item level of the first ones

# Specs 0005 and 0010: what drops, from data/items/drops.json.
RARITY = DROPS["rarity"]["weights"]
RANK_RARITY = DROPS["rarity"]["rank_multiplier"]
MOD_COUNTS = {name: ([int(n) for n in row], list(row.values())) for name, row in DROPS["rarity"]["mods"].items()}
MOST_OF_A_KIND = DROPS["rarity"]["most_of_a_kind"]
RANK_ITEM_LEVEL = DROPS["item_level_bonus"]
BAND_WEIGHT = DROPS["base"]["band_weights"]  # newest band, the one below, all older ones
OWN_CLASS = DROPS["base"]["own_class"]
OWN_MATERIAL = (DROPS["base"]["own_material"], DROPS["base"]["own_hybrids"])  # the rest is anything else
ITEMS = DROPS["items_per_kill"]
# Per point spent in any tree (docs/design/skills/README.md).
POINT = {"attribute": 0.5, "stamina": 0.33, "defence_pct": 0.5}
# Added damage is written for the two-hand axe (0005's note). The staff's share is not in the spec: ASSUMED.
ADDED = {"two_hand_axe": 1.0, "bow": 0.75, "staff": 0.7, "ring": 0.25, "gloves": 0.25}

ASSUMED = {
    "mobs": {"normal": 0.90, "magic": 0.08, "rare": 0.02},  # share of the mobs met
    "upgrade": 1.03,  # puts an item on when it makes him at least 3% better
    "any_armour": False,  # True: he wears whatever makes him strongest, whichever class it is for
    "chaos_from": 30,  # level from which a quarter of the elemental hits is Chaos
}
RESISTS = ("fire_res", "frost_res", "lightning_res", "chaos_res")


def reference_hit(level):
    return RULES["reference_hit"]["at_level_1"] * RULES["reference_hit"]["growth_per_level"] ** (level - 1)


def act_of(level):
    return next((a for a, row in RULES["acts"].items() if level <= row["levels"][1]), "4")


def kills_at(level):
    r = RULES["levelling"]
    kills = min(r["kills_first_level"] + r["kills_added_per_level"] * (level - 1), r["kills_plateau"])
    return kills * r["endgame_kills_growth"] ** max(0, level + 1 - r["story_end_level"])


# --- One item -----------------------------------------------------------------------------------
class Shop:
    """Draws items the way spec 0005 describes. Tables per item level are kept, they come up again and again."""

    def __init__(self, hero_class, rng):
        self.cls, self.rng = hero_class, rng
        self.bases, self.tiers, self.pools = {}, {}, {}
        self.kinds, self.weights = zip(*DROPS["base"]["slot_weights"].items())

    def pick_base(self, kind, item_level):
        """A base of a kind of item, by band where it has bands."""
        found = self.bases.get((kind, item_level))
        if found is None:
            can = [b for b in BASES if b["drop_level"] <= item_level and
                   (kind == b["slot"] if isinstance(kind, str) else (b.get("material"), b["slot"]) == kind)]
            if can and "band" in can[0]:
                newest = max(b["band"] for b in can)
                of = [[b for b in can if b["band"] == newest], [b for b in can if b["band"] == newest - 1],
                      [b for b in can if b["band"] < newest - 1]]
                found = [(g, w) for g, w in zip(of, BAND_WEIGHT) if g]
            else:
                found = [(can, 1)] if can else []
            self.bases[(kind, item_level)] = found
        if not found:
            return None
        return self.rng.choice(self.rng.choices([g for g, _ in found], [w for _, w in found])[0])

    def base(self, item_level, for_class=False):
        """(base, whose mods it rolls, "" if he can't use it). for_class: always one for his class (spec 0010, rule 1)."""
        rng = self.rng
        slot = rng.choices(self.kinds, self.weights)[0]
        own = for_class or rng.random() < OWN_CLASS
        if slot == "weapon":
            kinds = [k for k, c in WEAPON_CLASS.items() if (c == self.cls) == own]  # each of them as likely
            return self.pick_base(rng.choice(kinds), item_level), self.cls if own else ""
        if slot not in ("head", "chest", "gloves", "boots"):
            # Jewellery fits everybody; one found for another class rolls that class's mods.
            maker = self.cls if own else rng.choice(sorted(set(CLASSES) - {self.cls}))
            return self.pick_base(slot, item_level), maker
        mine = CLASSES[self.cls][0]
        materials = {b["material"] for b in BASES if "material" in b}
        led = sorted(m for m in materials if m.startswith(mine + "_")) if item_level >= HYBRIDS_FROM else []
        # Before the first hybrids their share goes to the other two groups by their own weights.
        others = 0 if for_class else 1 - sum(OWN_MATERIAL)
        roll = rng.random() * (OWN_MATERIAL[0] + others + (OWN_MATERIAL[1] if led else 0))
        if roll < OWN_MATERIAL[0]:
            material = mine
        elif led and (for_class or roll < sum(OWN_MATERIAL)):
            material = rng.choice(led)
        else:
            material = rng.choice(sorted(m for m in materials if not m.startswith(mine) and
                                         (item_level >= HYBRIDS_FROM or m in MAIN)))
        keeps = material.startswith(mine) or ASSUMED["any_armour"]
        return self.pick_base((material, slot), item_level), self.cls if keeps else ""

    def pool(self, base, item_level, maker, rarity="rare"):
        """The mods this item can roll: prefixes and suffixes, each with weights."""
        slot, material = base["slot"], base.get("material", "")
        no_skills = slot == "amulet" and rarity == "magic"  # +skill levels: only rare amulets
        key = (slot, material, item_level, maker, no_skills)
        if key in self.pools:
            return self.pools[key]
        tags = {MAIN[m] for m in ("plate", "leather", "runecloth") if m in material}
        tags |= {{"warrior": "strength", "ranger": "agility", "mage": "intellect"}[base["class"]]} if "class" in base else set()
        pools = {"prefix": ([], []), "suffix": ([], [])}
        for mod in MODS.values():
            if slot not in mod["slots"] or mod["tiers"][0]["item_level"] > item_level:
                continue
            if mod["class"] and mod["class"] != maker or no_skills and mod["id"] == "skill_level":
                continue
            needs = {"armor_flat": "plate", "dodge_flat": "leather", "mana_barrier_flat": "runecloth",
                     "mana_barrier_recharge_pct": "runecloth"}.get(mod["id"])
            if needs and material and needs not in material:
                continue
            ids, weights = pools[mod["type"]]
            ids.append(mod["id"])
            weights.append(3 if mod["id"] in tags else 1)
        self.pools[key] = pools
        return pools

    def roll(self, mod_id, slot, item_level):
        """(value, item level of its tier): a tier the item level allows, then a place in its range."""
        key = (mod_id, slot, item_level)
        if key not in self.tiers:
            tiers = MODS[mod_id]["tiers"]
            up = (mod_id == "stamina" and slot in ("chest", "shield")) or (mod_id == "cast_speed_pct" and slot == "staff")
            can = [i for i, t in enumerate(tiers) if t["item_level"] <= item_level and
                   not (mod_id == "attack_speed_pct" and slot in ("gloves", "ring") and t["tier"] > 5)]
            self.tiers[key] = ([(tiers[min(i + up, len(tiers) - 1)], tiers[i]["item_level"]) for i in can], [tiers[i]["weight"] for i in can])
        tiers, weights = self.tiers[key]
        tier, unlocked = self.rng.choices(tiers, weights)[0]
        value = self.rng.uniform(tier["min"], tier["max"])
        return value * 2 if mod_id == "spell_damage_pct" and slot == "staff" else value, unlocked

    def item(self, mob_level, rank="normal", at_least="", for_class=False):
        rng, item_level = self.rng, mob_level + RANK_ITEM_LEVEL[rank]
        base, maker = self.base(item_level, for_class)
        names = list(RARITY)
        rarity = at_least or rng.choices(names, [RARITY["common"]] + [RARITY[n] * RANK_RARITY[rank] for n in names[1:]])[0]
        if base is None or not maker or base["slot"] not in (*SLOTS[self.cls], "ring"):
            return None
        most, count = MOST_OF_A_KIND.get(rarity, MOST_OF_A_KIND["rare"]), 0
        if rarity in MOD_COUNTS:
            count = rng.choices(*MOD_COUNTS[rarity])[0]
        elif rarity == "unique":  # PLACEHOLDER: a rare with 5 mods until uniques are written
            count = max(MOD_COUNTS["rare"][0])
        pools, mods, used = self.pool(base, item_level, maker, rarity), {}, {"prefix": 0, "suffix": 0}
        need = base["level_req"]
        for _ in range(count):
            ids, weights, types = [], [], {}
            for kind, (names_, w) in pools.items():
                if used[kind] < most:
                    for n, x in zip(names_, w):
                        if n not in mods:
                            ids.append(n)
                            weights.append(x)
                            types[n] = kind
            if not ids:
                break
            chosen = rng.choices(ids, weights)[0]
            used[types[chosen]] += 1
            mods[chosen], unlocked = self.roll(chosen, base["slot"], item_level)
            need = max(need, DROPS["level_requirement_share"] * unlocked)
        base = rolled_base(base, rng)
        return {"slot": base["slot"], "rarity": rarity, "need": need, "stats": item_stats(base, mods, rng),
                "base": base, "mods": mods, "item_level": item_level}


SLOTS = {c: ("head", "chest", "gloves", "boots", "amulet", "belt", row[1]) for c, row in CLASSES.items()}


def rolled_base(base, rng):
    """The base with its own bonus rolled."""
    return {**base, "implicit": {k: rng.uniform(*v) if isinstance(v, list) else v for k, v in base["implicit"].items()}}


def item_stats(base, mods, rng):
    """What an item adds to the hero, with its own local bonuses worked in."""
    s, slot = {}, base["slot"]

    def add(key, value):
        s[key] = s.get(key, 0.0) + value

    local = 1 + mods.get("defence_pct", 0) / 100
    for key, value in base["implicit"].items():
        value = rng.uniform(*value) if isinstance(value, list) else value
        if key in ("armor", "dodge", "mana_barrier"):
            add(key, (value + mods.get(key + "_flat", 0)) * local)
        elif key in ("all_attributes", "all_res"):
            for each in (("strength", "agility", "intellect") if key == "all_attributes" else RESISTS):
                add(each, value)
        else:
            add(key, value)
    share = ADDED.get(slot, 0)
    added = sum(v for m, v in mods.items() if m.startswith("added_")) * share
    if "damage" in base:
        crit = base["base_crit_pct"] + mods.get("crit_chance", 0) + s.pop("crit_chance", 0)
        s |= {"weapon": (sum(base["damage"]) / 2 + added) * (1 + mods.get("weapon_damage_pct", 0) / 100), "crit": crit}
    elif added:
        add("added", added)
    done = {"defence_pct", "weapon_damage_pct"} | ({"crit_chance"} if "damage" in base else set())
    for mod_id, value in mods.items():
        if mod_id in done or mod_id.startswith("added_"):
            continue
        if mod_id.endswith("_flat"):
            if mod_id[:-5] not in base["implicit"]:
                add(mod_id[:-5], value * local)
            continue
        add(mod_id, value)
    return s


# --- One hero -----------------------------------------------------------------------------------
def curve(rating, k):
    return RULES["defences"]["curve_cap_pct"] / 100 * rating / (rating + k)


class Hero:
    def __init__(self, hero_class):
        self.cls, self.worn, self.bag, self.level = hero_class, {}, [], 1
        _, weapon, self.main, self.own = CLASSES[hero_class]
        first = next(b for b in BASES if b["slot"] == weapon and b["band"] == 1)
        self.worn[weapon] = {"weapon": sum(first["damage"]) / 2, "crit": first["base_crit_pct"],
                             "spell_damage_pct": first["implicit"].get("spell_damage_pct", 0)}
        self.basic = (first["damage"][0] + first["damage"][1]) / 2
        self.weapon = weapon

    def totals(self, swap=None):
        """Sums over the worn items, with swap = (place, stats) tried on."""
        worn = self.worn if swap is None else {**self.worn, swap[0]: swap[1]}
        t = {}
        for stats in worn.values():
            for k, v in stats.items():
                t[k] = t.get(k, 0.0) + v
        return t

    def sheet(self, t):
        """The rows of expected_hero for these totals. Defences are before attributes, attributes above 10."""
        level, get = self.level, t.get
        points, hit = level - 1, reference_hit(level)
        base_hit = reference_hit(1)
        speed = get("cast_speed_pct" if self.cls == "mage" else "attack_speed_pct", 0)
        own = 1 + POINT["defence_pct"] * points / 100
        chaos = level >= ASSUMED["chaos_from"]
        cap = RULES["defences"]["resistance_cap_pct"]
        resists = [min(get(r, 0), cap) for r in RESISTS[:4 if chaos else 3]]
        return {
            "weapon": (get("weapon") + get("added", 0)) / (self.basic * hit / base_hit),
            "main_attribute": get(self.main, 0) + POINT["attribute"] * points,
            "stamina": get("stamina", 0) + POINT["stamina"] * points,
            "crit_chance_pct": get("crit") + get("crit_chance", 0),
            "crit_damage_pct": RULES["offence"]["crit_damage_base_pct"] + get("crit_damage", 0),
            "mage_spell_damage_pct": get("spell_damage_pct", 0) if self.cls == "mage" else 0,
            "speed_pct": speed,
            "life_regen_pct": get("life_regen_pct", 0),
            "life_on_hit_pct": get("life_on_hit_pct", 0),
            **{k: get(k, 0) * (1 + get(k + "_pct", 0) / 100) * (own if k == self.own else 1) / hit
               for k in ("armor", "dodge", "mana_barrier")},
            "resistance_pct": sum(resists) / len(resists),
        }

    def score(self, t):
        """Damage per second x seconds he lasts, by the formulas of combat_math.gd."""
        s, o = self.sheet(t), RULES["offence"]
        crit = min(s["crit_chance_pct"], o["crit_chance_cap_pct"]) / 100
        damage = s["weapon"] * (1 + (RULES["attributes"]["damage_pct_per_main_attribute"] * s["main_attribute"] + s["mage_spell_damage_pct"]) / 100)
        damage *= (1 + crit * (s["crit_damage_pct"] / 100 - 1)) * (1 + min(s["speed_pct"], o["attack_speed_cap_pct"]) / 100)
        return damage * self.lasts(t)

    def lasts(self, t, avoided=0.0):
        """Seconds he lasts in his act's usual pack, avoiding this share of the blows."""
        s, level, get, a, d = self.sheet(t), self.level, t.get, RULES["attributes"], RULES["defences"]
        act, hit = RULES["acts"][act_of(level)], reference_hit(level)
        life = RULES["life"]["base_in_reference_hits"] * hit * (1 + a["life_pct_per_stamina"] * s["stamina"] / 100)

        def rating(key, attribute):
            points = s["main_attribute"] if attribute == self.main else get(attribute, 0)
            return s[key] * hit * (1 + a["defence_pct_per_attribute"] * points / 100)

        mob = hit * (1 + RULES["mobs"]["damage_extra_per_level"] * (level - 1))
        taken = 1 - curve(rating("armor", "strength"), d["armor_k_per_hit"] * mob)
        elemental = act["elemental_share_pct"] / 100
        taken = (1 - elemental) * taken + elemental * (1 - s["resistance_pct"] / 100)
        taken *= 1 - curve(rating("dodge", "agility"), d["dodge_k_per_reference_hit"] * hit)
        barrier = min(rating("mana_barrier", "intellect"), life)
        a_second = (1 - avoided) * mob * taken * act["attackers"] / RULES["mobs"]["roles"]["chaser"]["attack_interval"]
        a_second -= life * (RULES["life"]["regen_pct_per_second"] + s["life_regen_pct"]) / 100
        a_second -= life * s["life_on_hit_pct"] / 100 * heals_a_second(self.cls, s["speed_pct"])
        # Very good armour could outlast the pack for ever: he always loses at least 1% of his life a second.
        return (life + barrier) / max(a_second, life / 100)

    def look_at(self, item):
        if item["need"] > self.level:
            self.bag.append(item)
            return
        now = self.score(self.totals())
        places = ("ring_1", "ring_2") if item["slot"] == "ring" else (item["slot"],)
        best, place = max((self.score(self.totals((p, item["stats"]))), p) for p in places)
        if best >= now * ASSUMED["upgrade"] or place not in self.worn and best > now:
            self.worn[place] = item["stats"]

    def level_up(self):
        self.level += 1
        waiting, self.bag = self.bag, []
        for item in waiting:
            self.look_at(item)


def best_roll(mod_id, level, top_tier=99):
    """Middle of the best tier an item of this level can roll, 0 if there is none."""
    can = [x for x in MODS[mod_id]["tiers"] if x["item_level"] <= level and x["tier"] <= top_tier]
    return (can[-1]["min"] + can[-1]["max"]) / 2 if can else 0


def places(mod_id):
    """On how many things he wears this mod can roll: two rings, and one of everything else."""
    slots = MODS[mod_id]["slots"]
    return sum(slot in slots for slot in SLOTS["warrior"]) + 2 * ("ring" in slots)


def heals_a_second(hero_class, speed_pct):
    """Basic attacks a second that heal: life on hit heals once for each, twice a second at most (#335)."""
    basic = RULES["basic_attacks"][hero_class]
    quick = 1 + min(speed_pct, RULES["offence"]["attack_speed_cap_pct"]) / 100
    return min(RULES["life"]["on_hit_heals_per_second_max"], quick / (basic["windup_seconds"] + basic["recovery_seconds"]))


REGEN_AVOIDED = (0, 50)  # % of the blows: a hero who stands still, and one who moves


def regen_set_gain(hero, t, avoided):
    """% longer he lasts with the best life regen roll on every place than with none."""
    none = {**t, "life_regen_pct": 0}
    full = {**t, "life_regen_pct": places("life_regen_pct") * best_roll("life_regen_pct", hero.level)}
    return 100 * (hero.lasts(full, avoided / 100) / hero.lasts(none, avoided / 100) - 1)


def on_hit_set_gain(hero, t, avoided):
    """% longer he lasts with the best life on hit roll on every place than with none."""
    none = {**t, "life_on_hit_pct": 0}
    full = {**t, "life_on_hit_pct": places("life_on_hit_pct") * best_roll("life_on_hit_pct", hero.level)}
    return 100 * (hero.lasts(full, avoided / 100) / hero.lasts(none, avoided / 100) - 1)


def items_of(rng, rank):
    """How many items one mob drops."""
    row = ITEMS[rank]
    if row["chance"] < 1 and rng.random() >= row["chance"]:
        return 0
    return row["min"] if row["min"] == row["max"] else rng.randint(row["min"], row["max"])


def play(job, watch=None, hero_type=Hero):
    """One hero from level 1 to `last`: {level: sheet with a few facts for the tables}.

    watch(hero, rank, items), if given, sees every kill with what it dropped (None for what he can't use)."""
    hero_class, seed, last = job
    rng = random.Random(f"{SEED} {hero_class} {seed}")
    hero, shop, seen = hero_type(hero_class), Shop(hero_class, rng), {}
    ranks, shares = zip(*ASSUMED["mobs"].items())
    xp = {r: RULES["mobs"]["ranks"][r]["xp"] for r in ranks}
    while True:
        if hero.level in LEVELS:
            t = hero.totals()
            seen[hero.level] = hero.sheet(t) | {
                "gear_attribute": t.get(hero.main, 0), "gear_stamina": t.get("stamina", 0),
                "attribute_items": sum(hero.main in s for s in hero.worn.values()),
                "stamina_items": sum("stamina" in s for s in hero.worn.values()),
                **{f"regen_set_{share}": regen_set_gain(hero, t, share) for share in REGEN_AVOIDED},
                **{f"on_hit_set_{share}": on_hit_set_gain(hero, t, share) for share in REGEN_AVOIDED}}
        if hero.level >= last:
            return hero_class, seen
        left = kills_at(hero.level)
        while left > 0:
            rank = rng.choices(ranks, shares)[0]
            left -= xp[rank]
            items = [shop.item(hero.level, rank) for _ in range(items_of(rng, rank))]
            for item in items:
                if item:
                    hero.look_at(item)
            if watch:
                watch(hero, rank, items)
        if any(hero.level + 1 == row["levels"][1] for row in RULES["acts"].values()):  # the act's boss
            sure, mine = ITEMS["boss"]["sure_rares"], ITEMS["boss"]["sure_rares_for_class"]
            items = [shop.item(hero.level + 1, "boss", *(("rare", mine) if i < sure else ())) for i in range(items_of(rng, "boss"))]
            for item in items:
                if item:
                    hero.look_at(item)
            if watch:
                watch(hero, "boss", items)
        hero.level_up()


def simulate(heroes=HEROES, endgame=ENDGAME_HEROES):
    """{(class, level): [sheets]}."""
    jobs = [(c, i, LEVELS[-1] if i < endgame else RULES["levelling"]["story_end_level"])
            for c in CLASSES for i in range(heroes)]
    out = {}
    with ProcessPoolExecutor() as pool:
        for cls, seen in pool.map(play, jobs, chunksize=5):
            for level, sheet in seen.items():
                out.setdefault((cls, level), []).append(sheet)
    return out


# --- Rows and tables ----------------------------------------------------------------------------
OF_ONE_CLASS = {"armor": "warrior", "dodge": "ranger", "mana_barrier": "mage", "mage_spell_damage_pct": "mage"}
DIGITS = {"crit_chance_pct": 1, "crit_damage_pct": 1, "life_on_hit_pct": 3}
WHOLE = ("main_attribute", "stamina", "mage_spell_damage_pct", "speed_pct", "resistance_pct")


def mean(found, key, level, classes=tuple(CLASSES)):
    return statistics.mean(statistics.mean(s[key] for s in found[(c, level)]) for c in classes)


def rows(found):
    out = {}
    for key in RULES["expected_hero"]:
        if key in found[("mage", 1)][0]:
            of = (OF_ONE_CLASS[key],) if key in OF_ONE_CLASS else tuple(CLASSES)
            values = [round(mean(found, key, lv, of), 0 if key in WHOLE else DIGITS.get(key, 2)) for lv in LEVELS]
            out[key] = [int(v) if v == int(v) else v for v in values]
    return out


def tables(found):
    lines = ["_Generated by `tools/design/loot_sim.py`. Do not edit by hand._", "",
             f"The average of {len(found[('mage', 60)])} simulated heroes of each class, Warrior / Ranger / Mage:", "",
             "| At level | Items with the main attribute | Items with Stamina | Main attribute from gear | Stamina from gear "
             "| Weapon, of an on-level one | Life regen from gear, % of life a second | Life on hit from gear, % of life an attack |",
             "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for level in (8, 15, 23, 30, 45, 60):
        cells = [str(level)]
        for key, form in (("attribute_items", "{:.1f}"), ("stamina_items", "{:.1f}"), ("gear_attribute", "{:.0f}"),
                          ("gear_stamina", "{:.0f}"), ("weapon", "{:.0%}"), ("life_regen_pct", "{:.2f}"),
                          ("life_on_hit_pct", "{:.2f}")):
            cells.append(" / ".join(form.format(mean(found, key, level, (c,))) for c in CLASSES))
        lines.append("| " + " | ".join(cells) + " |")
    lines += ["", "Luck between heroes at level 60, worst 1 in 10 against best 1 in 10:", "",
              "| Class | Weapon | Main attribute | Stamina | Own defence, in reference hits |", "| --- | --- | --- | --- | --- |"]
    for cls, row in CLASSES.items():
        cells = [cls.capitalize()]
        for key, form in (("weapon", "{:.0%}"), ("main_attribute", "{:.0f}"), ("stamina", "{:.0f}"), (row[3], "{:.1f}")):
            tens = statistics.quantiles([s[key] for s in found[(cls, 60)]], n=10)
            cells.append(f"{form.format(tens[0])} to {form.format(tens[-1])}")
        lines.append("| " + " | ".join(cells) + " |")
    lines += ["", "How much longer a hero lasts in his act's usual pack with the best life regen roll on all six places that can "
              "have it, against none, Warrior / Ranger / Mage (median):", "",
              "| Level | Stands still | Moves, avoids half of the blows |", "| --- | --- | --- |"]
    for level in (8, 23, 38, 53):
        cells = [" / ".join(f"+{statistics.median(s[f'regen_set_{share}'] for s in found[(c, level)]):.0f}%" for c in CLASSES)
                 for share in REGEN_AVOIDED]
        lines.append(f"| {level} | " + " | ".join(cells) + " |")
    lines += ["", "The same with the best life on hit roll on all four places that can have it (weapon, gloves, two rings), "
              "basic attacks only, Warrior / Ranger / Mage (median):", "",
              "| Level | Stands still | Moves, avoids half of the blows |", "| --- | --- | --- |"]
    for level in (8, 23, 38, 53):
        cells = [" / ".join(f"+{statistics.median(s[f'on_hit_set_{share}'] for s in found[(c, level)]):.0f}%" for c in CLASSES)
                 for share in REGEN_AVOIDED]
        lines.append(f"| {level} | " + " | ".join(cells) + " |")
    return "\n".join(lines)


def updated(found):
    """(fundamentals.json, doc 04) as they should read."""
    data, doc = RULES_FILE.read_text(), DOC.read_text()
    head, hero = data.split('"expected_hero": {')
    for key, values in rows(found).items():
        hero = re.sub(rf'"{key}": \[.*?\]', f'"{key}": {json.dumps(values)}', hero, count=1)
    before, rest = doc.split(MARK[0])
    return head + '"expected_hero": {' + hero, before + MARK[0] + "\n" + tables(found) + "\n" + MARK[1] + rest.split(MARK[1])[1]


def main():
    if RULES["expected_hero"]["levels"] != LEVELS:
        raise SystemExit(f"expected_hero.levels must be {LEVELS}")
    found = simulate()
    data, doc = updated(found)
    if "--write" in sys.argv:
        RULES_FILE.write_text(data)
        DOC.write_text(doc)
        print("Written. Now run simulate.gd and skill_sim.py with --write, and compare status_sim.gd with spec 0009.")
    elif "--check" in sys.argv:
        stale = [p.name for p, text in ((RULES_FILE, data), (DOC, doc)) if p.read_text() != text]
        if stale:
            raise SystemExit(f"Out of date: {', '.join(stale)}. Run tools/design/loot_sim.py --write")
        print("The average hero is up to date.")
    else:
        for key, values in rows(found).items():
            print(f"{key:22}", *(f"{v:7}" for v in values), "\n" + " " * 22, *(f"{v:7}" for v in RULES["expected_hero"][key]))
        print("\n" + tables(found))


if __name__ == "__main__":
    main()
