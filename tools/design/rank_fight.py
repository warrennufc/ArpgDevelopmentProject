#!/usr/bin/env python3
"""Magic and rare enemies: the numbers behind spec 0019.

    python3 tools/design/rank_fight.py           prints the tables (about 30 s)
    python3 tools/design/rank_fight.py --write   puts them into the spec
    python3 tools/design/rank_fight.py --check   fails when the spec's tables are out of date

The hero is the average one of doc 04 and skill_sim.py: his defences come from skill_sim's Report.defences(), his weapon,
attributes and `skill` row from fundamentals.json through skill_data.expected(). What Armoured, Nimble and Resistant take
off his damage is the mean of the twelve builds in skill_fight.py. Life, damage and blow times of the enemies, and how
much a moving hero avoids, are read from fundamentals.json. Only RULES and TRAITS below are decided here (PROPOSED, spec
0019). What nobody has measured stands in ASSUMED, and a table shows how much hangs on it.

Everybody is in reach at once, as in doc 04: no walking up, no bodies in the way, no crowd control. A trait's gift to the
hero that needs a skilled answer (a big skill kept for the ebb, or for the pause after an overrun) is left out.
"""
import functools
import itertools
import json
import math
import random
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_sim
import skill_sim as sim
from skill_data import REFERENCE, expected, load
from skill_fight import Fight
from skill_rules import (ELEMENTAL, HARD_PACK, HIT_SLOPE, REFILL, REFILL_AFTER, REGEN, ROLES, RULES as GAME, UNHIT,
                         UNHIT_REGEN)

ROOT = loot_sim.ROOT
SPEC = ROOT / "docs" / "design" / "specs" / "0019-magic-and-rare-enemies.md"
DOC_04 = ROOT / "docs" / "design" / "fundamentals" / "04-balance-targets.md"
BESTIARY = ROOT / "docs" / "design" / "creatures" / "bestiary.md"
MARK = ("<!-- ranks:start -->", "<!-- ranks:end -->")
CLASSES, ACTS = ("warrior", "ranger", "mage"), ("1", "2", "3", "4")
LEVEL = {act: level for level, act in sim.ACTS.items()}
RANKS, LINE = GAME["mobs"]["ranks"], GAME["mobs"]["telegraph_above_pct_of_base_life"]
SEED = 20270102
RANK_NAMES = ("normal", "magic", "rare")

# --- Decided by spec 0019 (PROPOSED) ---------------------------------------------------------------

RULES = {
    "traits": {"magic": {"1": 1, "2": 1, "3": 1, "4": 1}, "rare": {"1": 1, "2": 2, "3": 2, "4": 2}},
    "roles": {"magic": ("chaser", "ranged", "bruiser"), "rare": ("chaser", "ranged")},
    "size": {"normal": 1.0, "magic": 1.1, "rare": 1.25},
    "warning_seconds": {"normal": 0.6, "magic": 0.6, "magic over the line": 0.7, "magic, always": 0.7, "rare": 0.7},
    "always warn longer": ("steeped", "overrunning"),  # also magic ones below the line
    # What a pair may do to a plain rare: seconds to kill, hurt a second, and both together (hurt in the whole fight).
    "limit": {"life": 1.6, "danger": 1.35, "threat": 1.75},
    "pack_won_pct": GAME["targets"]["hard_pack_moving_win_pct_min_by_mobs_hit"]["3"],  # at least, as doc 04 asks of hard packs
    # Packs, for spec 0015, which owns recipes. Its Rare row has ten swarmers in act 2; this spec asks for seven.
    "magic pack": {a: dict(swarmer=7 if a == "2" else 5, magic=2) for a in ACTS},
    "rare pack": {a: dict(swarmer=7 if a == "2" else 5, rare=1) for a in ACTS},
}
RARE_ACT_2_OF_0015 = dict(swarmer=10, rare=1)
# family: one trait of each at most. act: the first it is seen in. never: partners of another family it may not have.
TRAITS = {
    "armoured": {"family": "hide", "act": 2, "roles": ("chaser", "bruiser"), "never": ("steeped", "ebbing", "galebound")},
    "nimble": {"family": "hide", "act": 1, "roles": ("chaser", "ranged"), "never": ()},
    "veiled": {"family": "hide", "act": 1, "roles": ("chaser", "ranged", "bruiser"), "never": ()},
    "resistant": {"family": "hide", "act": 2, "roles": ("chaser", "ranged", "bruiser"), "never": ("steeped",)},
    "duskhide": {"family": "hide", "act": 3, "roles": ("chaser", "bruiser"), "never": ("galebound",)},
    "steeped": {"family": "blow", "act": 2, "roles": ("chaser", "ranged", "bruiser"),
                "never": ("armoured", "resistant", "overrunning")},
    "twice_falling": {"family": "blow", "act": 1, "roles": ("chaser", "ranged"), "never": ()},
    "ebbing": {"family": "way", "act": 1, "roles": ("chaser", "ranged", "bruiser"), "never": ("armoured",)},
    "galebound": {"family": "way", "act": 2, "roles": ("chaser", "ranged", "bruiser"),
                  "never": ("armoured", "duskhide")},
    "overrunning": {"family": "way", "act": 3, "roles": ("chaser",), "never": ("steeped",)},
}
NUMBERS = {
    "armour_hits": 4,  # skills README; skill_fight.py counts the same four
    "resisted": {"warrior": (), "ranger": ("fire", "chaos"), "mage": ("fire", "frost", "lightning")},  # by class
    "veil_share": 0.30, "veil_after": 4.0,  # skills README
    "dark_from_m": 3.5, "dark_taken": 0.65,
    "flood_seconds": 5.0, "ebb_seconds": 3.0, "flood_taken": 0.6, "ebb_taken": 1.3, "flood_speed": 1.2, "ebb_speed": 0.8,
    "wind_seconds": 8.0, "wind_turn_seconds": 1.0, "into_wind_taken": 0.6,
    "second_after": {"chaser": 0.7, "ranged": 0.9}, "second_damage": 1.0,
    "steeped_share": 0.5, "steeped_damage": 1.10, "chill_steps": 1, "element": {"2": "frost", "3": "chaos", "4": "lightning"},
    "run_speed": 5.5, "run_brake": 8.0, "open_seconds": 0.8,
}
ASSUMED = {
    "in_the_dark": {"warrior": 0.05, "ranger": 0.4, "mage": 0.3},  # share of his hits from beyond dark_from_m
    "round_the_wind": {"warrior": 2.0, "ranger": 3.5, "mage": 3.0},  # seconds a moving hero needs to be on the good side
    "overrun_avoid_lost": {"warrior": 0.0, "ranger": 0.1, "mage": 0.1},  # swings he no longer avoids by keeping away
    "back_in_the_circle": {"warrior": 0.15, "ranger": 0.05, "mage": 0.05},  # he steps back in before the second blow
}
# Spec 0001: the hero's run, his push, and the share of the push left at full speed.
WALK = {"speed": 6.0, "push": 30.0, "ease": 0.35}
# data/enemies/chaser.tres
CHASER = {k: float(v) for k, v in re.findall(r"^(\w+) = (-?[\d.]+)$",
                                              (ROOT / "data" / "enemies" / "chaser.tres").read_text(), re.M)}


# --- The average hero -------------------------------------------------------------------------------


@functools.lru_cache(maxsize=None)
def report():
    return sim.Report(load())


@functools.lru_cache(maxsize=None)
def hide_share(trait, cls, act):
    """Share of his damage that is left: the mean of his class's builds, and the worst build's."""
    found = []
    for name, owner in report().names():
        if owner == cls:
            build = sim.build_at(report().data, cls, name, LEVEL[act])
            found.append(Fight(report().data, build, foe=trait).run().dps / Fight(report().data, build).run().dps)
    return sum(found) / len(found), min(found)


@functools.lru_cache(maxsize=None)
def hero(cls, act):
    """Life and hits in reference hits of the level, as skill_sim counts them; damage in points, as doc 04 does."""
    level = LEVEL[act]
    build = {"class": cls, "setup": REFERENCE[cls], "level": level, "build": "", "bar": [], "points": {}}
    d = report().defences(build, level, "average", act, False)
    attack = GAME["basic_attacks"][cls]
    bonus = GAME["attributes"]["damage_pct_per_main_attribute"] * expected("attribute", level)
    bonus += expected("spell", level) if cls == "mage" else 0
    scale = expected("weapon", level) * GAME["reference_hit"]["growth_per_level"] ** (level - 1)
    scale *= expected("skill", level) * (1 + bonus / 100)
    speed = 1 + expected("speed", level) / 100
    time = (attack["windup_seconds"] + attack["recovery_seconds"]) / speed
    return {"class": cls, "act": act, "level": level, "d": d, "low": attack["damage"][0] * scale,
            "high": attack["damage"][1] * scale, "crit": expected("crit_chance", level) / 100,
            "crit_damage": expected("crit_damage", level) / 100, "windup": attack["windup_seconds"] / speed, "time": time,
            "regen": d["life"] * (REGEN + expected("regen", level) / 100),
            "on_hit": d["life"] * expected("on_hit", level) / 100 * min(1, time * sim.ON_HIT_A_SECOND)}


def basic_hit(cls, level):
    """The average basic hit of the expected hero, bonuses in, skills and crits out."""
    bonus = GAME["attributes"]["damage_pct_per_main_attribute"] * expected("attribute", level)
    bonus += expected("spell", level) if cls == "mage" else 0
    weapon = sum(GAME["basic_attacks"][cls]["damage"]) / 2 * expected("weapon", level)
    return weapon * GAME["reference_hit"]["growth_per_level"] ** (level - 1) * (1 + bonus / 100)


def armour(cls, level):
    """Armor points of an Armoured enemy: fixed by the zone's level, never by what the hero really wears."""
    return NUMBERS["armour_hits"] * basic_hit(cls, level)


def armour_takes(cls, level, hit):
    """Share an Armoured enemy takes off one Physical hit of this size (fundamentals 01)."""
    rating, rules = armour(cls, level), GAME["defences"]
    return rules["curve_cap_pct"] / 100 * rating / (rating + rules["armor_k_per_hit"] * hit)


# --- The fight --------------------------------------------------------------------------------------


def foe(act, role, rank, traits, rng):
    """One enemy. Its hit is in reference hits, its life in points."""
    row, life = ROLES[role], sim.mob_life(LEVEL[act]) * ROLES[role]["life"] * RANKS[rank]["life"]
    return {"role": role, "life": life, "full": life, "traits": traits, "every": row["attack_interval"],
            "hit": (1 + HIT_SLOPE * (LEVEL[act] - 1)) * row["damage"] * RANKS[rank]["damage"],
            "next": rng.random() * row["attack_interval"], "second": False, "was_out": False, "heavy": role == "bruiser",
            "taken": row["physical_taken_pct"] / 100, "veil": NUMBERS["veil_share"] * life if "veiled" in traits else 0.0,
            "hit_at": 0.0, "tide": rng.random() * 8, "wind": {}}


def left_of(h, mob, now, stands, rng):
    """Share of one of his hits that gets through the traits."""
    n, a, cls, share = NUMBERS, ASSUMED, h["class"], mob["taken"]
    for trait in mob["traits"]:
        if trait in ("armoured", "nimble", "resistant"):
            share *= hide_share(trait, cls, h["act"])[0]
        elif trait == "duskhide" and rng.random() < a["in_the_dark"][cls]:
            share *= n["dark_taken"]
        elif trait == "ebbing":
            flood = (now + mob["tide"]) % (n["flood_seconds"] + n["ebb_seconds"]) < n["flood_seconds"]
            share *= n["flood_taken"] if flood else n["ebb_taken"]
        elif trait == "galebound":  # after each turn he stands on the wrong side half of the time
            turn, since = divmod(now + mob["tide"], n["wind_seconds"])
            wrong = mob["wind"].setdefault(turn, rng.random() < 0.5)
            if wrong and (stands or since < a["round_the_wind"][cls]):
                share *= n["into_wind_taken"]
    return share


def fight(h, foes, rng, play="moves", hits=1, immortal=False):
    """Blow by blow until one side is dead. hits: how many enemies each of his attacks reaches, the first in the list."""
    d, moving, cls = h["d"], HARD_PACK["moving_hero"], h["class"]
    stands = play == "stands"
    swings = 0.0 if stands else moving["swings_avoided_pct"][cls] / 100
    slams = 0.0 if stands else moving["clumsy_slams_avoided_pct" if play == "clumsy" else "slams_avoided_pct"] / 100
    period = h["time"] / (1 if stands else moving["attacking_time_pct"] / 100)
    life, barrier, meter = d["life"], d["barrier"], rng.random()
    now, unhit, strike = 0.0, -9.0, h["windup"]
    marks = {"frost": (0, -1.0), "chaos": (0, -1.0), "lightning": (0, -1.0)}  # steps, until
    blows = hurt = 0.0
    element = NUMBERS["element"].get(h["act"])
    foes = list(foes)
    while foes and life > 0 and now < 900:
        mob = min(foes, key=lambda m: m["next"])
        at = min(strike, mob["next"])
        calm = max(0.0, at - max(now, unhit + UNHIT))
        life = min(d["life"], life + h["regen"] * (at - now + calm * (UNHIT_REGEN - 1)))
        barrier = min(d["barrier"], barrier + max(0.0, at - max(now, unhit + REFILL_AFTER)) * d["barrier"] / REFILL)
        now = at
        on = {k: steps if until > now else 0 for k, (steps, until) in marks.items()}
        if strike <= mob["next"]:
            life = min(d["life"], life + h["on_hit"])
            for m in foes[:hits]:
                blow = rng.uniform(h["low"], h["high"]) * (h["crit_damage"] if rng.random() < h["crit"] else 1)
                blow *= left_of(h, m, now, stands, rng) * (0.8 if on["chaos"] else 1)
                if "veiled" in m["traits"] and now - m["hit_at"] >= NUMBERS["veil_after"]:
                    m["veil"] = NUMBERS["veil_share"] * m["full"]
                m["hit_at"], stopped = now, min(m["veil"], blow)
                m["veil"] -= stopped
                m["life"] -= blow - stopped
            foes = [m for m in foes if m["life"] > 0]
            strike += period / (1 - 0.1 * on["frost"])
            continue
        second, mob["second"] = mob["second"], "twice_falling" in mob["traits"] and not mob["second"]
        mob["next"] = now + (NUMBERS["second_after"][mob["role"]] if mob["second"] else mob["every"])
        avoid = slams if mob["heavy"] else swings
        runs = "overrunning" in mob["traits"] and not stands and cls != "warrior"  # the Warrior stays beside it
        if runs:
            avoid -= ASSUMED["overrun_avoid_lost"][cls]
        if second and mob["was_out"] and not stands:  # the circle hasn't moved, so he is out unless he goes back in
            avoid = 1 - ASSUMED["back_in_the_circle"][cls]
        mob["was_out"] = rng.random() < avoid
        if mob["was_out"]:
            mob["next"] += NUMBERS["open_seconds"] if runs and not mob["second"] else 0  # it rests after its last blow
            continue
        meter += 0 if mob["heavy"] else d["dodge"]
        if meter >= 1:
            meter -= 1
            continue
        whole = mob["hit"] * (NUMBERS["second_damage"] if second else 1)
        whole *= NUMBERS["steeped_damage"] if "steeped" in mob["traits"] else 1
        if "steeped" in mob["traits"]:
            share = NUMBERS["steeped_share"]
            part = share * sim.Report.through(d, whole, False, True)
            took = part + (1 - share) * sim.Report.through(d, whole, False, rng.random() < ELEMENTAL[h["act"]])
        else:
            took = sim.Report.through(d, whole, False, rng.random() < ELEMENTAL[h["act"]])
        took *= 1 + GAME["status"]["shock_taken_pct_per_stack"] / 100 * on["lightning"]
        if "steeped" in mob["traits"] and element:
            most = {"frost": NUMBERS["chill_steps"], "chaos": 1, "lightning": GAME["status"]["shock_max_stacks"]}[element]
            seconds = GAME["status"]["shock_duration_seconds"] if element == "lightning" else 4.0  # spec 0009
            marks[element] = (min(most, on[element] + 1), now + seconds)
        soaked = min(barrier, took)
        barrier -= soaked
        life = d["life"] if immortal else life - took + soaked
        hurt, unhit, blows = hurt + took, now, blows + 1
    return {"seconds": now, "won": life > 0, "life": max(0.0, life) / d["life"], "blows": blows, "hurt": hurt / d["life"]}


@functools.lru_cache(maxsize=None)
def trial(cls, act, pack, traits=(), play="moves", hits=1, immortal=False, trials=150):
    """Averages of many fights. pack: ((role or rank, count), ...); a rank is a chaser of that rank with the traits."""
    rng, h, total = random.Random(SEED), hero(cls, act), {}
    for _ in range(trials):
        foes = []
        for name, count in pack:
            role, rank = ("chaser", name) if name in RANKS else (name, "normal")
            foes += [foe(act, role, rank, traits if rank != "normal" else (), rng) for _ in range(count)]
        for key, value in fight(h, foes, rng, play, hits, immortal).items():
            total[key] = total.get(key, 0) + value
    return {k: v / trials for k, v in total.items()}


ONE_RARE = (("rare", 1),)


def worth(cls, act, traits, trials=400, play="moves"):
    """What the traits make of a plain rare: seconds to kill, hurt a second, hurt in the whole fight."""
    with_them, plain = (trial(cls, act, ONE_RARE, t, play, immortal=True, trials=trials) for t in (traits, ()))
    life, threat = with_them["seconds"] / plain["seconds"], with_them["hurt"] / plain["hurt"]
    return {"life": life, "danger": threat / life, "threat": threat}


def empty(trait, cls):
    """Resistant is an almost empty trait for a Warrior: no skill of his deals an element. He never meets it (rule 7)."""
    return trait == "resistant" and not NUMBERS["resisted"][cls]


def allowed(a, b):
    one, two = TRAITS[a], TRAITS[b]
    return one["family"] != two["family"] and b not in one["never"] and a not in two["never"]


def pairs(act="4", role=None):
    return [(a, b) for a, b in itertools.combinations(TRAITS, 2) if allowed(a, b)
            and max(TRAITS[a]["act"], TRAITS[b]["act"]) <= int(act)
            and (role is None or role in TRAITS[a]["roles"] and role in TRAITS[b]["roles"])]


def worst(traits, trials=400):
    """The highest of each measure over classes and the acts in which the traits can stand on one rare."""
    out = {}
    first = max([TRAITS[t]["act"] for t in traits] + [2 if len(traits) > 1 else 1])
    for act in ACTS[first - 1:]:
        for cls in CLASSES:
            if any(empty(t, cls) for t in traits):
                continue
            for key, value in worth(cls, act, traits, trials).items():
                out[key] = max(out.get(key, (0, "", "")), (value, cls, act))
    return out


def over(found):
    return [k for k, limit in RULES["limit"].items() if found[k][0] > limit + 0.005]


# --- Warnings --------------------------------------------------------------------------------------


def share_of_life(role, rank, level, times=1.0):
    """One blow in % of a hero's base life, before defences (doc 03)."""
    return 100 * (1 + HIT_SLOPE * (level - 1)) * ROLES[role]["damage"] * RANKS[rank]["damage"] * times / GAME["life"][
        "base_in_reference_hits"]


def over_the_line_from(role, rank, times=1.0):
    return next((lv for lv in range(1, 61) if share_of_life(role, rank, lv, times) > LINE + 1e-9), None)


def walk_out(metres, rate=120):
    """Seconds a standing hero needs to walk `metres`, tick by tick with the eased start of spec 0001."""
    speed = gone = 0.0
    ticks = 0
    while gone < metres:
        speed = min(WALK["speed"], speed + WALK["push"] * (1 - (1 - WALK["ease"]) * speed / WALK["speed"]) / rate)
        gone += speed / rate
        ticks += 1
    return ticks / rate


def straight_out(size):
    """From where an enemy of this size stands and strikes, straight back out of its circle."""
    return walk_out(size * (CHASER["strike_ahead"] + CHASER["strike_radius"] - CHASER["attack_range"]))


# --- The zones -------------------------------------------------------------------------------------


def creatures():
    """{creature id: its role in the bestiary}, "elite chaser" and the like kept whole."""
    out = {}
    for line in BESTIARY.read_text().splitlines():
        cells = [c.strip() for c in line.split("|")]
        if len(cells) > 3 and re.match(r"(Wildlife|Sluagh|Folklore), ", cells[2]):
            name = cells[1].lower().replace("the ", "").translate(str.maketrans("úéí", "uei", "'’"))
            out[re.sub(r"[^a-z]+", "_", name)] = cells[2].split(", ")[1]
    return out


def placed():
    """[{act, zone, id, tier, leader's role, roster, count}] of every pack that fights."""
    roles, out = creatures(), []
    for path in sorted((ROOT / "data" / "world" / "levels").glob("act*/*.json")):
        zone = json.loads(path.read_text())
        for pack in zone["packs"]:
            if pack["tier"] != "neutral":
                lead = pack["roster"].split("+")[0]
                out.append({"act": str(zone["act"]), "zone": path.stem, "id": pack["id"], "tier": pack["tier"],
                            "lead": "boss" if pack["tier"] == "boss" else roles[lead], "roster": pack["roster"],
                            "count": pack["count"]})
    return out


def magic_packs_wanted(act):
    """Magic packs that give the share of magic mobs loot_sim.py counts on, if each swaps two normal bodies for one."""
    bodies = sum(p["count"] for p in placed() if p["act"] == act)
    share, each = loot_sim.ASSUMED["mobs"]["magic"], RULES["magic pack"][act]["magic"]
    return share * bodies / (each * (1 + share))  # every magic one takes one body away


# --- Tables ----------------------------------------------------------------------------------------


def table(header, rows):
    lines = ["| " + " | ".join(header) + " |", "|" + " --- |" * len(header)]
    return "\n".join(lines + ["| " + " | ".join(str(c) for c in row) + " |" for row in rows])


def words(trait):
    return trait.replace("_", "-").capitalize()


def each(text, values):
    return " / ".join("none" if v is None else text % v for v in values)


def zone_rows():
    rows = []
    for act in ACTS:
        mine = [p for p in placed() if p["act"] == act]
        rares = [p for p in mine if p["tier"] == "rare"]
        leads = [p["lead"] for p in rares]
        wrong = sum(x not in RULES["roles"]["rare"] for x in leads)
        normal = sum(p["tier"] == "normal" for p in mine)
        other = sum(p["lead"] not in RULES["roles"]["rare"] and any(
            creatures()[name] in RULES["roles"]["rare"] for name in p["roster"].split("+")) for p in rares)
        rows.append([act, sum(p["tier"] == "magic" for p in mine), len(rares),
                     ", ".join(f"{leads.count(x)} {x}" for x in sorted(set(leads))), wrong, other,
                     sum(p["tier"] == "elite" for p in mine), f"{magic_packs_wanted(act):.0f} of {normal}"])
    return rows


def rank_rows(trials=400):
    rows = []
    for act in ACTS:
        def go(rank, key, play="moves", text="%.1f", times=1):
            return each(text, [times * trial(c, act, ((rank, 1),), play=play, immortal=True, trials=trials)[key] for c in CLASSES])
        rows.append([act] + [go(rank, "seconds") for rank in RANK_NAMES] + [go(rank, "blows") for rank in RANK_NAMES]
                    + [go("rare", "seconds", "stands"), go("rare", "hurt", text="%.0f", times=100) + "%"])
    return rows


def trait_rows(trials=400):
    rows = []
    for trait, row in TRAITS.items():
        found = {(c, p): [worth(c, a, (trait,), trials, p) for a in ACTS[row["act"] - 1:]] for c in CLASSES
                 for p in ("moves", "stands")}
        def unknown(cls, play):  # the model has no running up to him, so it can't tell what a runner does here
            return trait == "overrunning" and (cls == "warrior" or play == "stands")
        rows.append([f"**{words(trait)}**", row["act"]] + [
            " / ".join("not met" if empty(trait, c) else "not modelled" if unknown(c, p) else f"{sum(x[k] for x in found[c, p]) / len(found[c, p]):.2f}"
                       for c in CLASSES)
            for k, p in (("life", "moves"), ("danger", "moves"), ("threat", "moves"), ("threat", "stands"))])
    return rows


def pair_line(trials=400):
    """The three allowed pairs that come closest to the limit of the whole fight."""
    found = sorted(((worst(p, trials), p) for p in pairs()), key=lambda x: -x[0]["threat"][0])[:3]
    return f"**Pairs.** {len(pairs())} are allowed: {len(pairs('2'))} in act 2 and all from act 3. Hurt most in the whole fight: " \
        + ", ".join(f"{words(a)} + {words(b)} {w['threat'][0]:.2f} ({w['threat'][1].capitalize()}, act {w['threat'][2]})"
                    for w, (a, b) in found) + "."


def forbidden_line(trials=400):
    """The refused pairs, and the limits they break."""
    out = []
    names = {"life": "seconds to kill", "danger": "hurt a second", "threat": "whole fight"}
    for a, b in itertools.combinations(TRAITS, 2):
        if TRAITS[a]["family"] != TRAITS[b]["family"] and not allowed(a, b):
            w = worst((a, b), trials)
            broken = " and ".join(f"{names[k]} {w[k][0]:.2f}" for k in over(w)) or "no limit, refused by hand"
            out.append(f"{words(a)} + {words(b)} ({broken})")
    return "Refused: " + ", ".join(out) + "."


def sets(act, size):
    """Every set of traits a chaser of that rank can have in this act."""
    return [(t,) for t in TRAITS if TRAITS[t]["act"] <= int(act) and "chaser" in TRAITS[t]["roles"]] if size == 1 \
        else pairs(act, "chaser")


@functools.lru_cache(maxsize=None)
def pack_wins(act, pack, traits, play, trials=150):
    """Share of fights won in % for each class; an empty trait doesn't count for him."""
    return tuple(100 * trial(c, act, pack, tuple(t for t in traits if not empty(t, c)), play, 99 if play == "stands" else 3,
                             False, trials)["won"] for c in CLASSES)


def pack_rows(trials=150):
    rows = []
    for act in ACTS:
        pack, choices = tuple(RULES["rare pack"][act].items()), sets(act, RULES["traits"]["rare"][act])
        stands = [pack_wins(act, pack, s, "stands", trials) for s in choices]
        moves = {s: pack_wins(act, pack, s, "moves", trials) for s in choices}
        hard = min(choices, key=lambda s: (min(moves[s]), sum(moves[s])))
        seconds = [trial(c, act, pack, (), "moves", 3, False, trials)["seconds"] for c in CLASSES]
        rows.append([act, each("%.0f", seconds)] + [each("%.0f", x) + "%" for x in (
            pack_wins(act, pack, (), "stands", trials), [sum(x[i] for x in stands) / len(stands) for i in range(3)],
            pack_wins(act, pack, (), "moves", trials), moves[hard])] + [" + ".join(words(t) for t in hard)])
    return rows


def magic_line(trials=150):
    """The worst a magic pack does, over its traits and the acts."""
    low = {play: min(min(pack_wins(act, tuple(RULES["magic pack"][act].items()), s, play, trials))
                     for act in ACTS for s in sets(act, 1)) for play in ("stands", "moves")}
    return (f"Magic packs, over every trait, act and class: who moves wins {low['moves']:.0f}% or more, who stands and hits "
            f"all {low['stands']:.0f}% or more.")


def act_2_line(trials=150):
    """What spec 0015's ten swarmers would do to the pairs of act 2."""
    pack = tuple(RARE_ACT_2_OF_0015.items())
    found = [pack_wins("2", pack, s, "moves", trials)[0] for s in pairs("2", "chaser")]
    return (f"With spec 0015's ten swarmers in act 2, the moving Warrior wins less than {RULES['pack_won_pct']:.0f}% of the "
            f"fights with {sum(v < RULES['pack_won_pct'] for v in found)} of the {len(found)} pairs, and {min(found):.0f}% at "
            "worst.")


def hardest_build_line():
    low, act = min((hide_share("armoured", "ranger", a)[1], a) for a in ACTS[1:])
    return f"One build stands out: Armoured leaves the worst Ranger build {low:.0%} of its damage in act {act}."


def sensitivity_rows(trials=400):
    """Each assumption, pushed both ways, and the trait it carries."""
    cases = (("in_the_dark", "Share of his hits from beyond 3.5 m: half, twice", "duskhide", (0.5, 2)),
             ("round_the_wind", "Time to get round the wind: half, twice", "galebound", (0.5, 2)),
             ("overrun_avoid_lost", "Swings a runner lands on ranged heroes: 0, 20 points more, not 10", "overrunning", (0, 2)),
             ("back_in_the_circle", "Steps back into the circle: never, 3 times as often", "twice_falling", (0, 3)))
    rows = []
    for key, text, trait, factors in cases:
        cells, keep = [], ASSUMED[key]
        for factor in (1,) + factors:
            ASSUMED[key] = {c: v * factor for c, v in keep.items()}
            trial.cache_clear()
            alone = [worth(c, "4", (trait,), trials)["threat"] for c in CLASSES]
            top = max(worst(p, 100)["threat"][0] for p in pairs() if trait in p)
            cells += [each("%.2f", alone) + f"; {top:.2f}"]
        ASSUMED[key] = keep
        trial.cache_clear()
        rows.append([text, words(trait)] + cells)
    return rows


def build_report():
    parts = ["_Generated by `tools/design/rank_fight.py`. Do not edit by hand._",
             "**What the built zones place today:**",
             table(["Act", "Magic packs", "Rare packs", "Led by", "Led by a role rule 2 refuses", "Of these, another in the "
                    "pack can lead", "Elites", "Normal packs to make magic"], zone_rows()),
             "**One chaser of each rank, no trait** (Warrior / Ranger / Mage). He moves, but for the column \"standing\". Hurt: "
             "before healing, in % of his life:",
             table(["Act", "Seconds to kill: normal", "Magic", "Rare", "Blows taken: normal", "Magic", "Rare",
                    "Rare: seconds, standing", "Rare: hurt"], rank_rows()),
             "**What each trait does to a rare,** 1.00 = a rare without traits, mean of the acts it is met in "
             "(Warrior / Ranger / Mage):",
             table(["Trait", "From act", "Seconds to kill, moving", "Hurt a second, moving", "Hurt in the whole fight, moving",
                    "Whole fight, standing"], trait_rows()),
             hardest_build_line() + "\n\n" + pair_line() + " " + forbidden_line(),
             "**Rare packs,** share of fights won (Warrior / Ranger / Mage):",
             table(["Act", "Seconds, moving, plain", "Stands, hits all: plain", "Stands: mean of all trait sets",
                    "Moves, hits 3: plain", "Moves: hardest set", "Hardest set"], pack_rows()),
             magic_line() + " " + act_2_line(),
             "**If an assumption is wrong:** hurt in the whole fight in act 4 (Warrior / Ranger / Mage), then the worst "
             "allowed pair with this trait, which may reach 1.75:",
             table(["Assumption", "Trait", "As assumed", "Lower", "Higher"], sensitivity_rows())]
    return "\n\n".join(parts)


def main():
    mode = (sys.argv[1:] or [""])[0]
    block = build_report()
    if not mode:
        print(block)
        return 0
    text = SPEC.read_text()
    before, rest = text.split(MARK[0])
    fresh = f"{before}{MARK[0]}\n{block}\n{MARK[1]}{rest.split(MARK[1])[1]}"
    if mode == "--write":
        SPEC.write_text(fresh)
        return 0
    if mode == "--check" and fresh != text:
        print("FAIL the tables of spec 0019 are out of date: run rank_fight.py --write")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
