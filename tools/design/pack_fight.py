#!/usr/bin/env python3
"""Packs and warnings: the numbers behind spec 0015.

    python3 tools/design/pack_fight.py             prints every table, all acts (about 2 minutes on two processors)
    python3 tools/design/pack_fight.py --validate  compares the model with the generated tables of doc 04 (30 s)
    python3 tools/design/pack_fight.py --write     puts the short tables into the spec
    python3 tools/design/pack_fight.py --check     fails when the spec's tables are out of date

The fight is a port of tools/design/fundamentals/simulate.gd, swing by swing, with the same hero, mobs and avoid rates.
On top of it stand three things doc 04 leaves out: how many bodies fit round the hero, which of them one attack
reaches (from the attack's own shape), and the gap between two wind-ups (spec 0007 rule 6). Life, damage, XP, avoid
rates, the chaser and the attack shapes are read from the game's data. Only RECIPES, BODY and TELL are decided here
(PROPOSED, spec 0015).

Not in the model: walls, walking up to the pack, bodies that block the way, heals and buffs of single skills, damage
over time, supports' tricks. Every attack does the average hero's average hit, as in doc 04.
"""
import functools
import json
import math
import os
import random
import re
import sys
from multiprocessing import Pool
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import skill_data
from blow_timing import number

SPEC = ROOT / "docs" / "design" / "specs" / "0015-packs-and-warnings.md"
DOC_04 = ROOT / "docs" / "design" / "fundamentals" / "04-balance-targets.md"
BESTIARY = ROOT / "docs" / "design" / "creatures" / "bestiary.md"
MARK = ("<!-- packs:start -->", "<!-- packs:end -->")
T = json.loads((ROOT / "data" / "balance" / "fundamentals.json").read_text())
ROLES, RANKS = T["mobs"]["roles"], T["mobs"]["ranks"]
CLASSES, ACTS = ("warrior", "ranger", "mage"), ("1", "2", "3", "4")
HEAVY = ("bruiser", "boss")
# The axe's seconds to contact and after it until 1 January 2027, for the "before" rows of levers() only.
OLD_AXE = {"windup_seconds": 0.40, "recovery_seconds": 0.45}
SEED = 20270101
ALL = 99
PROCESSES = min(4, len(os.sched_getaffinity(0)))  # the seeds are per job, so their number changes nothing


def resource(path):
    """The plain `name = number` lines of a .tres file."""
    text = (ROOT / path).read_text()
    return {k: float(v) for k, v in re.findall(r"^(\w+) = (-?[\d.]+)$", text, re.M)}


CHASER = resource("data/enemies/chaser.tres")
BASIC = {"warrior": resource("data/skills/warrior_axe_basic.tres"),
         "ranger": resource("data/skills/ranger_bow_basic.tres"),
         "mage": resource("data/skills/mage_staff_basic.tres")}
CORE = {"warrior": "sundering_strike", "ranger": "blast_shot", "mage": "fireball"}
CORE_BURST = {c: resource(f"data/skills/{s}.tres")["splash_radius"] for c, s in CORE.items()}
CORE_COOLDOWN = {c: skill_data.load()[c]["acts"][s]["cd"] for c, s in CORE.items()}


def body_radius(scene):
    text = (ROOT / "scenes" / "world" / "mobs" / scene).read_text()
    return float(re.search(r"^radius = ([\d.]+)", text, re.M).group(1))


# --- Decided by spec 0015 -----------------------------------------------------

# role: body radius, distance between middles when it strikes. Chaser and crab are the game's; the crab stands for
# every bruiser (spec 0006 measures it at 1.9 m). Swarmer and ranged are PROPOSED.
BODY = {"swarmer": (0.3, 1.2), "chaser": (body_radius("melee_chaser.tscn"), CHASER["attack_range"]),
        "ranged": (0.4, 6.0), "bruiser": (body_radius("shellback_crab_mob.tscn"), 1.9)}
# role: wind-up in seconds, and whether a red ring shows. Chaser: spec 0007. Bruiser: the crab of spec 0006.
TELL = {"swarmer": (0.6, False), "chaser": (CHASER["windup_time"], True), "ranged": (0.9, True),
        "bruiser": (0.9, True)}
HEAVY_GAP = 0.7  # seconds between two heavy blows
# A hard pack's bruisers have this much more life; they pay the usual XP.
HARD_BRUISER_LIFE = T["hard_pack"]["bruiser_life_multiplier"]
MORE_LIFE = f"{100 * HARD_BRUISER_LIFE - 100:.0f}% more life"
REACTION = {"sharp": 0.25, "average": 0.35}  # spec 0007
# Spec 0001, read from the game: run speed, push, and the share of the push left at full speed.
HERO_SPEED, HERO_SPEED_UP, HERO_EASE = (number("scripts/player/player.gd", name)
                                        for name in ("move_speed", "acceleration", "acceleration_ease"))

# recipe: act -> roles; "rare" is a rare chaser. Weight: how many of them stand among the packs of one MIX.
RECIPES = {
    "Swarm": {"1": dict(swarmer=10), "2": dict(swarmer=10, chaser=1, bruiser=1), "3": dict(swarmer=10),
              "4": dict(swarmer=10)},
    "Line": {"1": dict(swarmer=5, chaser=2), "2": dict(swarmer=5, chaser=3, bruiser=1), "3": dict(swarmer=5, chaser=2),
             "4": dict(swarmer=5, chaser=2)},
    "Guarded": {"1": dict(swarmer=4, bruiser=1), "2": dict(swarmer=7, bruiser=2),
                "3": dict(swarmer=4, bruiser=1), "4": dict(swarmer=4, bruiser=1)},
    "Shooters": {"2": dict(swarmer=5, chaser=4, ranged=2),
                 "3": dict(swarmer=6, ranged=2), "4": dict(swarmer=6, ranged=2)},
    "Hard": {a: {"chaser": p["attackers"] - p["bruisers"], "hard bruiser": p["bruisers"]}  # as M approved it
             for a, p in T["hard_pack"]["acts"].items()},
    "Rare": {"1": dict(swarmer=5, rare=1), "2": dict(swarmer=10, rare=1), "3": dict(swarmer=5, rare=1),
             "4": dict(swarmer=5, rare=1)},
}
ORDINARY = ("Swarm", "Line", "Guarded", "Shooters")  # act 1 has one shooter, a stranded octopus: no Shooters there
HARD_SHARE = 0.1  # hard packs for each other pack; how many is World & Levels' call


# --- The formulas of combat_math.gd -------------------------------------------


def reference_hit(level):
    return T["reference_hit"]["at_level_1"] * T["reference_hit"]["growth_per_level"] ** (level - 1)


def curve(rating, k):
    return T["defences"]["curve_cap_pct"] / 100 * rating / (rating + k) if rating > 0 else 0.0


def expected(key, level):
    levels, values = T["expected_hero"]["levels"], T["expected_hero"][key]
    for i in range(1, len(levels)):
        if level <= levels[i]:
            share = (level - levels[i - 1]) / (levels[i] - levels[i - 1])
            return values[i - 1] + share * (values[i] - values[i - 1])
    return values[-1]


def mob_life(level, role, rank="normal"):
    m = T["mobs"]
    bend, end = m["life_slope_change_level"], T["levelling"]["story_end_level"]
    extra = m["life_extra_per_level"] * (min(level, bend) - 1)
    extra += m["life_extra_per_level_late"] * max(0, min(level, end) - bend)
    extra += m["life_extra_per_level_after_60"] * max(0, level - end)
    growth = T["reference_hit"]["growth_per_level"] ** (level - 1)
    return m["life_at_level_1"] * growth * (1 + extra) * ROLES[role]["life"] * RANKS[rank]["life"]


def mob_hit(level, role, rank="normal"):
    slope = 1 + T["mobs"]["damage_extra_per_level"] * (level - 1)
    return reference_hit(level) * slope * ROLES[role]["damage"] * RANKS[rank]["damage"]


def middle_level(act):
    return math.ceil(sum(T["acts"][act]["levels"]) / 2)


def build_hero(cls, level, play="stands", old_axe=False):
    """The average hero of doc 04. play: stands, moves or clumsy (hard_pack.moving_hero)."""
    start, h = T["attributes"]["start_value"], reference_hit(level)
    main = expected("main_attribute", level)
    life = T["life"]["base_in_reference_hits"] * h
    life *= 1 + T["attributes"]["life_pct_per_stamina"] * expected("stamina", level) / 100
    bonus = T["attributes"]["damage_pct_per_main_attribute"] * main
    bonus += expected("mage_spell_damage_pct", level) if cls == "mage" else 0
    speed = 1 + min(expected("speed_pct", level), T["offence"]["attack_speed_cap_pct"]) / 100
    attack = dict(T["basic_attacks"][cls], **(OLD_AXE if cls == "warrior" and old_axe else {}))
    weapon = expected("weapon", level) * h / reference_hit(1)
    scale = weapon * expected("skill", level) * (1 + bonus / 100)
    time = (attack["windup_seconds"] + attack["recovery_seconds"]) / speed
    guard = h * (1 + T["attributes"]["defence_pct_per_attribute"] * main / 100)
    barrier = min(expected("mana_barrier", level) * guard, life * T["defences"]["mana_barrier_cap_pct_of_life"] / 100)
    hero = {
        "class": cls, "level": level, "life": life, "low": attack["damage"][0] * scale,
        "high": attack["damage"][1] * scale, "crit": expected("crit_chance_pct", level) / 100,
        "crit_damage": expected("crit_damage_pct", level) / 100, "windup": attack["windup_seconds"] / speed,
        "time": time, "armor": expected("armor", level) * guard if cls == "warrior" else 0.0,
        "dodge": curve(expected("dodge", level) * guard if cls == "ranger" else 0.0,
                       T["defences"]["dodge_k_per_reference_hit"] * h),
        "barrier": barrier if cls == "mage" else 0.0, "resist": expected("resistance_pct", level) / 100,
        "regen": life * (T["life"]["regen_pct_per_second"] + expected("life_regen_pct", level)) / 100,
        "on_hit": life * expected("life_on_hit_pct", level) / 100
        * min(1.0, time * T["life"]["on_hit_heals_per_second_max"]),
        "swings_avoided": 0.0, "slams_avoided": 0.0,
    }
    if play != "stands":
        moving = T["hard_pack"]["moving_hero"]
        hero["time"] /= moving["attacking_time_pct"] / 100
        hero["swings_avoided"] = moving["swings_avoided_pct"][cls] / 100
        if play.startswith("hemmed"):  # "hemmed 20": swarmers closed round him, he steps out of only 20% of theirs
            hero["swarm_avoided"] = float(play.split()[1]) / 100
        hero["slams_avoided"] = moving["clumsy_slams_avoided_pct" if play == "clumsy" else "slams_avoided_pct"] / 100
    return hero


# --- Room round the hero, and what one attack reaches ---------------------------


def slot_degrees(role):
    """The part of the circle round the hero one body takes, with half of spec 0007's free gap on each side."""
    radius, stand = BODY[role]
    return 2 * math.degrees(math.asin((radius + CHASER["block_gap"] / 2) / stand))


def place(mobs, rng):
    """The pack comes from one side and closes round him, side by side. Who finds no room waits one step behind.
    Swarmers give way (spec 0015): bruisers and chasers get their places first."""
    near = [m for m in mobs if m["role"] != "ranged"]
    rng.shuffle(near)
    near.sort(key=lambda m: m["role"] == "swarmer")
    used = 0.0
    for mob in near:
        width = slot_degrees(mob["role"])
        if used + width <= 360:
            mob["angle"], mob["far"], mob["waits"] = used + width / 2, BODY[mob["role"]][1], False
            used += width
        else:
            mob["angle"], mob["far"], mob["waits"] = rng.uniform(0, 360), BODY[mob["role"]][1] + 0.9, True
    shooters = [m for m in mobs if m["role"] == "ranged"]
    for i, mob in enumerate(shooters):
        mob["angle"], mob["far"], mob["waits"] = used / 2 + 25 * (i - (len(shooters) - 1) / 2), BODY["ranged"][1], False
    for mob in mobs:
        a = math.radians(mob["angle"])
        mob["x"], mob["y"], mob["r"] = mob["far"] * math.cos(a), mob["far"] * math.sin(a), BODY[mob["role"]][0]


def reached(cls, core, mobs, aim):
    """[(mob, share of the hit)] for one attack aimed at `aim`, from the attack's own shape."""
    def burst(radius, share):
        return [(m, 1.0 if m is aim else share) for m in mobs
                if m is aim or math.hypot(m["x"] - aim["x"], m["y"] - aim["y"]) <= radius + m["r"]]
    if core:
        return burst(CORE_BURST[cls], 1.0)
    if cls == "mage":
        return burst(BASIC[cls]["burst_radius"], BASIC[cls]["burst_damage_fraction"])
    if cls == "ranger":
        return [(aim, 1.0)]
    out = []
    for m in mobs:
        off = abs((m["angle"] - aim["angle"] + 180) % 360 - 180) - math.degrees(math.asin(m["r"] / m["far"]))
        if m["far"] - m["r"] <= BASIC[cls]["attack_range"] and off <= BASIC[cls]["arc_degrees"] / 2:
            out.append((m, 1.0))
    return out


def best_attack(cls, core, mobs):
    """Aim where the attack deals most, the first of the list on a tie. The axe can't reach shooters from the ring."""
    pool = mobs
    if cls == "warrior":
        pool = [m for m in mobs if m["role"] != "ranged"]
        if not pool:
            return [(mobs[0], 1.0)]
    if cls == "ranger" and not core:
        return [(pool[0], 1.0)]
    best, value = None, -1.0
    for aim in pool:
        hits = reached(cls, core, pool, aim)
        worth = sum(min(share, m["life"] / m["full"] + 0.25) for m, share in hits)
        if worth > value + 1e-9:
            best, value = hits, worth
    return best


# --- One fight ------------------------------------------------------------------


def make_mob(level, role, rank, rng):
    interval = ROLES[role]["attack_interval"]
    life = mob_life(level, role, rank)
    return {"role": role, "life": life, "full": life, "hit": mob_hit(level, role, rank), "interval": interval,
            "next": rng.random() * interval, "start": None, "blow": None,
            "taken": ROLES[role]["physical_taken_pct"] / 100, "heavy": role in HEAVY, "waits": False}


def make_pack(roles, level, rng):
    """roles: {role or "rare": count}. The ones that hurt most for their life come first: he kills them first."""
    order = ("swarmer", "chaser", "ranged", "rare", "bruiser", "hard bruiser")
    out = []
    for role in order:
        for _ in range(roles.get(role, 0)):
            kind = ("chaser", "rare") if role == "rare" else (role.replace("hard ", ""), "normal")
            out.append(make_mob(level, *kind, rng))
            if role == "hard bruiser":
                out[-1]["life"] *= HARD_BRUISER_LIFE
                out[-1]["full"] = out[-1]["life"]
    for name, n in roles.items():  # a rare of another role: "rare bruiser"
        if name.startswith("rare "):
            out += [make_mob(level, name[5:], "rare", rng) for _ in range(n)]
    return out


def first_start(mobs, last, heavy_gap):
    """Spec 0015 W2 and W3. Takes whoever would start a wind-up first; ties: chasers and shooters before swarmers, then
    who has waited longest. Its blow is its start plus its warning. If no other blow of its kind lies within the gap it
    starts and holds that moment; else it asks again at the first moment that is free. Returns when it starts."""
    ready = [m for m in mobs if m["blow"] is None and not m["waits"]]
    while ready:
        mob = min(ready, key=lambda m: (m["start"], m["role"] == "swarmer", m["next"]))
        tell, gap = TELL[mob["role"]][0], heavy_gap if mob["heavy"] else CHASER["turn_gap"]
        blow = mob["start"] + tell
        for held in sorted([last[mob["heavy"]]] + [m["blow"] for m in mobs
                                                   if m["blow"] is not None and m["heavy"] == mob["heavy"]]):
            if abs(blow - held) < gap - 1e-9:
                blow = held + gap
        if blow <= mob["start"] + tell + 1e-9:
            return mob
        mob["start"] = blow - tell
    return None


def take_turns(mobs, last, until, heavy_gap):
    """Lets wind-ups start up to the moment `until`, and returns who strikes next (or None) before it."""
    while True:
        for m in mobs:
            if m["start"] is None:
                m["start"] = m["next"] - TELL[m["role"]][0]
        struck = min((m for m in mobs if m["blow"] is not None), key=lambda m: m["blow"], default=None)
        mob = first_start(mobs, last, heavy_gap)
        if mob is None or mob["start"] > min(until, struck["blow"] if struck else math.inf):
            return struck
        mob["blow"] = mob["start"] + TELL[mob["role"]][0]


def fight(hero, mobs, elemental, targets, rng, room=True, heavy_gap=HEAVY_GAP):
    """targets: how many mobs each attack hits (0: none), or None for the attack's own shape.
    room False is doc 04's fight: everybody in reach at once, no gap between wind-ups."""
    h, cls = hero, hero["class"]
    life, barrier, meter = h["life"], h["barrier"], rng.random()
    now, last_hit, strike, core_at = 0.0, 0.0, (h["windup"] if targets != 0 else math.inf), 0.0
    last = {False: -9.0, True: -9.0}
    blows = slams = attacks = hit_count = 0
    count = len(mobs)
    if room:
        place(mobs, rng)
    unhit, refill = T["life"]["unhit_seconds"], T["defences"]["mana_barrier_refill_seconds"]
    dodge_wait, fast = T["defences"]["mana_barrier_unhit_seconds"], T["life"]["regen_unhit_multiplier"]
    k_armor = T["defences"]["armor_k_per_hit"]
    while now < 600 and life > 0 and mobs:
        if room:
            foe = take_turns(mobs, last, strike, heavy_gap)
            foe_at = foe["blow"] if foe else math.inf
        else:
            foe = min(mobs, key=lambda m: m["next"])
            foe_at = foe["next"]
        at = min(strike, foe_at)
        delta, since = at - now, now - last_hit
        slow = min(max(unhit - since, 0.0), delta)
        life = min(h["life"], life + h["regen"] * (slow + fast * (delta - slow)))
        barrier = min(h["barrier"], barrier + h["barrier"] * min(max(since + delta - dodge_wait, 0.0), delta) / refill)
        now = at
        if strike <= foe_at:
            life = min(h["life"], life + h["on_hit"])
            core = targets is None and now >= core_at
            if core:
                core_at = now + CORE_COOLDOWN[cls]
            hits = best_attack(cls, core, mobs) if targets is None else [(m, 1.0) for m in mobs[:targets]]
            attacks += 1
            hit_count += len(hits)
            for mob, share in hits:
                blow = rng.uniform(h["low"], h["high"]) * share * mob["taken"]
                mob["life"] -= blow * (h["crit_damage"] if rng.random() < h["crit"] else 1.0)
            strike += h["time"]
            dead = [m for m in mobs if m["life"] <= 0]
            mobs = [m for m in mobs if m["life"] > 0]
            if room and dead and mobs:
                step_up(dead, mobs, now, rng)
            if targets is None and cls == "warrior" and mobs and all(m["role"] == "ranged" for m in mobs) \
                    and any(m["role"] != "ranged" for m in dead):
                strike += (BODY["ranged"][1] - BASIC[cls]["attack_range"]) / HERO_SPEED  # walks over to the shooters
            continue
        last[foe["heavy"]] = now
        foe.update(next=now + foe["interval"], start=None, blow=None)
        avoided = h["slams_avoided" if foe["heavy"] else "swings_avoided"]
        if foe["role"] == "swarmer":
            avoided = h.get("swarm_avoided", avoided)
        if avoided and rng.random() < avoided:
            continue
        fire = rng.random() * 100 < elemental
        if not foe["heavy"]:
            meter += h["dodge"]
            if meter >= 1.0 - 1e-9:
                meter -= 1.0
                continue
        hit = foe["hit"]
        hit *= 1 - (h["resist"] if fire else curve(h["armor"], k_armor * hit))
        soaked = min(barrier, hit)
        barrier -= soaked
        life -= hit - soaked
        last_hit = now
        blows += 1
        slams += foe["heavy"]
    return {"seconds": now, "won": life > 0, "life": max(0.0, life) / h["life"], "blows": blows, "slams": slams,
            "killed": count - len(mobs), "per_attack": hit_count / max(1, attacks)}


def step_up(dead, mobs, now, rng):
    """Who waited behind takes the free place, half a second later."""
    for gone in dead:
        if gone["role"] == "ranged" or gone["waits"]:
            continue
        waiting = next((m for m in reversed(mobs) if m["waits"]), None)  # the list runs from weak to strong
        if waiting is None:
            return
        waiting.update(waits=False, angle=gone["angle"], far=BODY[waiting["role"]][1],
                       next=now + 0.5 + rng.random() * 0.5 + TELL[waiting["role"]][0], start=None)
        a = math.radians(waiting["angle"])
        waiting["x"], waiting["y"] = waiting["far"] * math.cos(a), waiting["far"] * math.sin(a)
    if all(m["waits"] for m in mobs):
        mobs[0].update(waits=False, next=now + 1.0, start=None)


def hard_tries(act):
    """The hard pack, and the two ways to put a crowd into it."""
    now = RECIPES["Hard"][act]
    return (("decided, with the new life", now),
            ("3 swarmers for 1 chaser", dict(now, swarmer=3, chaser=now["chaser"] - 1)),
            ("3 swarmers more", dict(now, swarmer=3)))


def levers():
    """{name: (change to the pack, settings)} tried on the axe's new timing. The pack is the decided one, plain.
    The last two ask what the first seconds are worth: the model, like doc 04, lets a blow land from the first instant."""
    chosen = dict(bruiser_life=HARD_BRUISER_LIFE)
    return {"The old axe, 0.40 s, no gaps": ({}, dict(old_axe=True, room=False)),
            "Axe 0.25 s, no gaps": ({}, dict(room=False)),
            "The old axe, 0.40 s, W2 and W3": ({}, dict(old_axe=True)), "**Axe 0.25 s, W2 and W3: before**": ({}, {}),
            "W3 at 0.5 s": ({}, dict(heavy_gap=0.5)), "One more chaser": ({"chaser": 1}, {}),
            "First slams in half the time": ({}, dict(first=0.5)),
            f"**Bruiser life x{HARD_BRUISER_LIFE:g}: recommended**": ({}, chosen),
            "Bruiser life x1.1": ({}, dict(bruiser_life=1.1)),
            "Recommended, no blow before a full warning": ({}, dict(chosen, arrive="wound up")),
            "Recommended, every first blow a warning later": ({}, dict(chosen, arrive="late"))}


def lever_job(args):
    name, act, play, targets, trials = args
    change, opts = levers()[name]
    pack = T["hard_pack"]["acts"][act]
    roles = {"chaser": pack["attackers"] - pack["bruisers"] + change.get("chaser", 0), "bruiser": pack["bruisers"]}
    level, rng, won = middle_level(act), random.Random(SEED), 0
    hero = build_hero("warrior", level, play, opts.get("old_axe", False))
    for _ in range(trials):
        mobs = make_pack(roles, level, rng)
        for mob in mobs:
            if mob["heavy"]:
                mob["life"] *= opts.get("bruiser_life", 1)
                mob["full"] = mob["life"]
                mob["next"] *= opts.get("first", 1)
            tell = TELL[mob["role"]][0]
            if opts.get("arrive") == "wound up":
                mob["next"] = max(mob["next"], tell)
            elif opts.get("arrive") == "late":
                mob["next"] += tell
        won += fight(hero, mobs, T["acts"][act]["elemental_share_pct"], targets, rng, opts.get("room", True),
                     opts.get("heavy_gap", HEAVY_GAP))["won"]
    return args, 100 * won / trials


def lever_rows(trials=2000):
    jobs = [(name, act, play, targets, trials) for name in levers()
            for play, targets in (("stands", ALL), ("moves", 3), ("clumsy", 3)) for act in ACTS]
    with Pool(PROCESSES) as pool:
        done = dict(pool.map(lever_job, jobs, chunksize=4))
    return [[name] + [" / ".join(f"{done[name, a, play, n, trials]:.0f}" for a in ACTS) + "%"
                      for play, n in (("stands", ALL), ("moves", 3), ("clumsy", 3))] for name in levers()]


@functools.lru_cache(maxsize=None)
def _trial(cls, act, play, roles, targets, trials, room, seed):
    level, rng = middle_level(act), random.Random(seed)
    hero, elemental = build_hero(cls, level, play), T["acts"][act]["elemental_share_pct"]
    total = {}
    wins = 0.0
    for _ in range(trials):
        result = fight(hero, make_pack(dict(roles), level, rng), elemental, targets, rng, room)
        for key, value in result.items():
            total[key] = total.get(key, 0.0) + value
        wins += result["seconds"] if result["won"] else 0.0
    out = {k: v / trials for k, v in total.items()}
    out["clear"] = wins / total["won"] if total["won"] else math.nan  # seconds, fights he wins
    out["kills_per_second"] = total["killed"] / total["seconds"]
    return out


def trial(cls, act, play, roles, targets=None, trials=400, room=True, seed=SEED):
    """Averages over many fights at the act's middle level."""
    return _trial(cls, act, play, tuple(sorted(roles.items())), targets, trials, room, seed)


# --- The packs that stand in the zones today --------------------------------------


def creature_roles():
    """{creature id: (role, is an elite)} from the bestiary. Supports and ambushers have no numbers yet and count as a
    chaser, as in save_gaps.py; rats are small and many, so they are swarmers (bestiary rule 1)."""
    out = {}
    for line in BESTIARY.read_text().splitlines():
        cells = [c.strip() for c in line.split("|")]
        if len(cells) > 3 and re.match(r"(Wildlife|Sluagh|Folklore), ", cells[2]):
            name = cells[1].lower().replace("the ", "").translate(str.maketrans("úéí", "uei", "'’"))
            kind = cells[2].split(", ")[1]
            role = next((r for r in ("swarmer", "chaser", "ranged", "bruiser") if r in kind), "chaser")
            out[re.sub(r"[^a-z]+", "_", name)] = ("neutral" if kind == "neutral" else role, "elite" in kind)
    out["gutter_rats"] = ("swarmer", False)
    return out


def packs_today():
    """[{act, zone, id, tier, roles}] for every pack you fight, bosses and neutral animals left out. A rare or elite
    pack is led by one of its first creature, with the rare row's numbers (spec 0010). A mix is split evenly."""
    roles, out = creature_roles(), []
    for path in sorted((ROOT / "data" / "world" / "levels").glob("act*/*.json")):
        zone = json.loads(path.read_text())
        for pack in zone["packs"]:
            if pack["tier"] in ("neutral", "boss"):
                continue
            names = pack["roster"].split("+")
            if pack["tier"] in ("rare", "elite"):
                rest = names[1:] or names
                members = names[:1] + [rest[i % len(rest)] for i in range(pack["count"] - 1)]
            else:
                members = [names[i % len(names)] for i in range(pack["count"])]
            count = {}
            for i, name in enumerate(members):
                role = roles[name][0]
                if role == "neutral":
                    continue
                if i == 0 and pack["tier"] in ("rare", "elite"):
                    role = "rare" if role == "chaser" else "rare " + role
                count[role] = count.get(role, 0) + 1
            out.append({"act": str(zone["act"]), "zone": path.stem, "id": pack["id"], "tier": pack["tier"],
                        "roles": count})
    return out


def worth(roles, what="life"):
    """A pack in chasers: its life or its XP over those of one normal chaser."""
    total = 0.0
    for role, n in roles.items():
        if role == "hard bruiser":
            n, role = n * (HARD_BRUISER_LIFE if what == "life" else 1), "bruiser"
        rank = "rare" if role.startswith("rare") else "normal"
        role = {"rare": "chaser"}.get(role, role.replace("rare ", ""))
        total += n * ROLES[role][what] * RANKS[rank][what]
    return total


def bodies(roles):
    return sum(roles.values())


def swapped(act):
    """What the recipes replace: the normal and rare packs of an act. Elites, ambushers and bosses stay as placed."""
    return [p for p in packs_today() if p["act"] == act and p["tier"] in ("normal", "rare")]


def mix(act):
    """How many packs of each recipe give today's XP of the act's normal and rare packs: as many rares as today, one
    hard pack for every ten others, and the four ordinary kinds in equal parts."""
    today = swapped(act)
    left = sum(worth(p["roles"], "xp") for p in today)
    count = {"Rare": sum(p["tier"] == "rare" for p in today)}
    left -= count["Rare"] * worth(RECIPES["Rare"][act], "xp")
    kinds = ordinary(act)
    usual = sum(worth(RECIPES[k][act], "xp") for k in kinds) / len(kinds)
    hard = worth(RECIPES["Hard"][act], "xp") * HARD_SHARE
    others = (left - hard * count["Rare"]) / (usual + hard)
    count["Hard"] = HARD_SHARE * (others + count["Rare"])
    count.update({kind: others / len(kinds) for kind in kinds})
    return count


def ordinary(act):
    return [k for k in ORDINARY if act in RECIPES[k]]


def xp_placed(act):
    """Kills' worth of XP that stand in the act's zones, bosses included, and what doc 03 needs of the act."""
    levels, rules = T["acts"][act]["levels"], T["levelling"]
    needed = sum(min(rules["kills_first_level"] + rules["kills_added_per_level"] * (lv - 1), rules["kills_plateau"])
                 for lv in range(*levels))
    bosses = sum(p["tier"] == "boss" for f in (ROOT / "data" / "world" / "levels").glob(f"act{act}/*.json")
                 for p in json.loads(f.read_text())["packs"])
    placed = sum(worth(p["roles"], "xp") for p in packs_today() if p["act"] == act)
    return placed + bosses * RANKS["boss"]["xp"] * ROLES["boss"]["xp"], needed


# --- Warnings ---------------------------------------------------------------------


def walk_out(metres, rate=120):
    """Seconds a standing hero needs to walk `metres`, tick by tick with the eased start of spec 0001."""
    speed = gone = 0.0
    ticks = 0
    while gone < metres:
        speed = min(HERO_SPEED, speed + HERO_SPEED_UP * (1 - (1 - HERO_EASE) * speed / HERO_SPEED) / rate)
        gone += speed / rate
        ticks += 1
    return ticks / rate


def warnings(roles, heavy_gap, minutes=200, ring_all=False, seed=SEED):
    """Nobody dies and everybody in reach strikes as often as allowed. Fights of 20 s.
    Live: wind-ups running at the same moment."""
    rng, step = random.Random(seed), 20.0
    rounds = int(minutes * 60 / step)
    rings = heavies = 0.0
    worst_rings = pairs = slams = 0
    for _ in range(rounds):
        mobs = make_pack(roles, 1, rng)
        place(mobs, rng)
        mobs = [m for m in mobs if not m["waits"]]
        last, shown = {False: -9.0, True: -9.0}, []
        while True:
            mob = take_turns(mobs, last, step, heavy_gap)
            if mob is None or mob["blow"] > step:
                break
            at, heavy = mob["blow"], mob["heavy"]
            if heavy:
                slams += 1
                pairs += at - last[True] < HEAVY_GAP - 1e-9
            last[heavy] = at
            tell, ring = TELL[mob["role"]]
            if ring or ring_all:
                shown.append((round(at - tell, 6), round(at, 6)))
                rings += tell
            heavies += tell if heavy else 0
            mob.update(next=at + mob["interval"], start=None, blow=None)
        starts = [(a, 1) for a, _ in shown] + [(b, -1) for _, b in shown]
        live = 0
        for _, change in sorted(starts):
            live += change
            worst_rings = max(worst_rings, live)
    time = rounds * step
    return {"rings": rings / time, "most_rings": worst_rings, "heavy_rings": heavies / time,
            "close_slams": pairs / max(1, slams)}


# --- Tables -----------------------------------------------------------------------


def table(header, rows):
    lines = ["| " + " | ".join(header) + " |", "|" + " --- |" * len(header)]
    return "\n".join(lines + ["| " + " | ".join(str(c) for c in row) + " |" for row in rows])


SHORT = {"swarmer": "S", "chaser": "C", "ranged": "R", "bruiser": "B", "rare": "rare C", "hard bruiser": "B*"}


def spell(roles):
    return " + ".join(f"{roles[r]} {SHORT[r]}" for r in SHORT if roles.get(r))


def _job(args):
    return args, trial(*args[:3], dict(args[3]), *args[4:])


def run_all(jobs):
    """Runs the fights on several processes and keeps the answers for trial()."""
    with Pool(PROCESSES) as pool:
        return dict(pool.imap_unordered(_job, jobs, chunksize=4))


def job(cls, act, play, roles, targets, trials):
    return cls, act, play, tuple(sorted(roles.items())), targets, trials


def cell(results, act, play, roles, targets, trials, text):
    return " / ".join(text(results[job(c, act, play, roles, targets, trials)]) for c in CLASSES)


def too_many_bruisers(act):
    return sum(p["roles"].get("bruiser", 0) + p["roles"].get("rare bruiser", 0) > 2
               for p in packs_today() if p["act"] == act)


def recipe_cell(kind, act):
    roles = RECIPES[kind].get(act)
    return f"{spell(roles)} = {worth(roles):.1f}" if roles else "none"


def today_rows():
    rows = []
    for act in ACTS:
        today = swapped(act)
        n = len(today)
        count = {}
        for p in today:
            for role, k in p["roles"].items():
                role = role.replace("rare ", "") if role != "rare" else "chaser"
                count[role] = count.get(role, 0) + k
        all_bodies = sum(count.values())
        rows.append([act, n, f"{all_bodies / n:.1f}", f"{sum(worth(p['roles']) for p in today) / n:.1f}"]
                    + [f"{100 * count.get(r, 0) / all_bodies:.0f}%" for r in ("swarmer", "chaser", "ranged", "bruiser")]
                    + [too_many_bruisers(act)])
    return rows


HARD_TESTS = (("stands", ALL), ("moves", 3), ("clumsy", 3), ("stands", None), ("moves", None))


def old_time(done, act, cls, per_pack):
    return sum(done[job(cls, act, "moves", p["roles"], None, per_pack)]["seconds"] for p in swapped(act))


def new_time(done, act, cls, count, trials):
    return sum(n * done[job(cls, act, "moves", RECIPES[k][act], None, trials)]["seconds"] for k, n in count.items())


def build_report(short=False, trials=300, hard_trials=1000):
    hard_acts = ("2",) if short else ACTS
    jobs = set()

    def shown(act, kind):
        return not short or kind == "Swarm" or act == "2"

    per_pack = 12
    for act in ACTS:
        for cls in CLASSES:
            for p in swapped(act):
                jobs.add(job(cls, act, "moves", p["roles"], None, per_pack))
            for kind in RECIPES:
                if act not in RECIPES[kind]:
                    continue
                roles = RECIPES[kind][act]
                for play in ("stands", "moves", "hemmed 20", "hemmed 0") if shown(act, kind) else ("moves",):
                    jobs.add(job(cls, act, play, roles, None, trials))
            for _, roles in hard_tries(act) if act in hard_acts else ():
                for play, targets in HARD_TESTS:
                    jobs.add(job(cls, act, play, roles, targets, hard_trials))
    done = run_all(sorted(jobs, key=str))
    parts = ["_Generated by `tools/design/pack_fight.py`. Do not edit by hand._",
             "**Today's normal and rare packs,** read from the zones:",
             table(["Act", "Packs", "Bodies a pack", "Life, in chasers", "Swarmers", "Chasers", "Ranged", "Bruisers",
                    "With 3+ bruisers, all kinds"], today_rows())]
    rows = []
    for kind in RECIPES:
        rows.append([f"**{kind}**"] + [recipe_cell(kind, a) for a in ("1", "2", "3")])
    placed = [xp_placed(a) for a in ACTS]
    parts.append("XP in the built zones, of doc 03's need, in chasers: "
                 + ", ".join(f"act {a} {have:.0f} of {need:.0f}" for a, (have, need) in zip(ACTS, placed)) + ".")
    parts += ["**Recipes.** S swarmer, C chaser, R ranged, B bruiser; B* a hard pack's bruiser, "
              f"{MORE_LIFE}; after the = life in chasers:",
              table(["Kind", "Act 1", "Act 2", "Acts 3 and 4"], rows)]
    rows = []
    for act in ACTS:
        today, new = swapped(act), mix(act)
        life = sum(worth(p["roles"]) for p in today)
        now_bodies = sum(bodies(p["roles"]) for p in today)
        new_bodies = sum(n * bodies(RECIPES[k][act]) for k, n in new.items())
        metres, mobs = (sum(x) for x in zip(*ways()[act]))
        rows.append([act, f"{len(today)} to {sum(new.values()):.0f}", f"{new['Hard']:.0f}",
                     f"{now_bodies / len(today):.1f} to {new_bodies / sum(new.values()):.1f}",
                     f"{round(100 * (sum(n * worth(RECIPES[k][act]) for k, n in new.items()) / life - 1)):+d}%",
                     f"{100 * mobs / metres:.0f} to {100 * (mobs + new_bodies - now_bodies) / metres:.0f}",
                     " / ".join("%+.0f%%" % (100 * new_time(done, act, c, new, trials)
                                             / old_time(done, act, c, per_pack) - 100) for c in CLASSES)])
    parts += ["**The same XP, swapped act by act:**",
              table(["Act", "Packs", "Of them hard", "Bodies a pack", "Life in all", "Mobs per 100 m",
                     "Time spent fighting"], rows)]
    rows = []
    for act in ("1",) if short else ACTS:
        today = swapped(act)
        kinds = [(k, [RECIPES[k][act]]) for k in RECIPES if act in RECIPES[k] and not (short and k == "Rare")]
        for name, packs in [("Today, average", [p["roles"] for p in today])] + kinds:
            count = per_pack if name.startswith("Today") else trials

            def mean(cls, key):
                results = [done[job(cls, act, "moves", r, None, count)] for r in packs]
                if key == "kills_per_second":
                    return sum(x["killed"] for x in results) / sum(x["seconds"] for x in results)
                values = [x[key] for x in results if not math.isnan(x[key])]  # packs he never beats have no clear time
                return sum(values) / len(values)

            columns = (("clear", 1, "%.0f"), ("kills_per_second", 1, "%.1f"), ("per_attack", 1, "%.1f"),
                       ("blows", 1, "%.0f"), ("won", 100, "%.0f%%"))
            rows.append([act, name] + [" / ".join(text % (mean(c, key) * scale) for c in CLASSES)
                                       for key, scale, text in columns])
    parts += ["**An average moving hero, with what his attacks really reach** (Warrior / Ranger / Mage):",
              table(["Act", "Pack", "Seconds to clear", "Kills a second", "Enemies an attack", "Blows taken", "Wins"],
                    rows)]
    rows = []
    for act in ACTS:
        for kind in filter(lambda k: shown(act, k), ordinary(act)):
            roles = RECIPES[kind][act]
            count = [cell(done, act, play, roles, None, trials, lambda x: "%.0f" % (100 * x["won"])) + "%"
                     for play in ("stands", "moves", "hemmed 20", "hemmed 0")]
            left = cell(done, act, "stands", roles, None, trials, lambda x: "%.0f" % (100 * x["life"])) + "%"
            rows.append([act, kind, count[0], left] + count[1:])
    parts += ["**Ordinary packs, share of fights won with own reach** (Warrior / Ranger / Mage). Hemmed in: he steps "
              "out of only 20%, or none, of the swarmers' blows:",
              table(["Act", "Pack", "Stands", "Life left, stands", "Moves", "Hemmed in, 20%", "Hemmed in, 0%"], rows)]
    parts += ["**The Warrior and the hard pack, acts 1 / 2 / 3 / 4** (share of fights won, 2,000 each):",
              table(["Change", "Stands, hits all: 10% at most", "Moves, hits 3: 85% at least",
                     "Clumsy, hits 3: 65% at least"], lever_rows())]
    rows = []

    def won(result):
        return "%.0f%%" % (100 * result["won"])

    for act in hard_acts:
        for name, roles in hard_tries(act):
            tests = [x for x in HARD_TESTS if not (short and x == ("stands", None))]
            rows.append([act, f"{name}: {spell(roles)}"] + [cell(done, act, p, roles, n, hard_trials, won)
                                                          for p, n in tests])
    limits = T["targets"]
    parts += ["**Hard packs against doc 04's limits** (Warrior / Ranger / Mage, share of fights won):",
              table(["Act", "Pack", f"Stands, hits all: {limits['hard_pack_standing_win_pct_max']:.0f}% at most",
                     f"Moves, hits 3: {limits['hard_pack_moving_win_pct_min_by_mobs_hit']['3']:.0f}% at least",
                     f"Clumsy, hits 3: {limits['hard_pack_clumsy_win_pct_min']:.0f}% at least",
                     *([] if short else ["Stands, own reach"]), "Moves, own reach"], rows)]
    rows = []
    for name, roles in (("Hard, acts 2 to 4", RECIPES["Hard"]["2"]), ("Guarded, act 2", RECIPES["Guarded"]["2"]),
                        ("Shooters, act 2", RECIPES["Shooters"]["2"]),
                        ("Swarm, act 1", RECIPES["Swarm"]["1"])):
        free, kept, every = warnings(roles, 0.0), warnings(roles, HEAVY_GAP), warnings(roles, HEAVY_GAP, ring_all=True)
        rows.append([name, f"{kept['rings']:.1f}, {kept['most_rings']}", f"{every['rings']:.1f}, {every['most_rings']}"]
                    + [f"{100 * x['close_slams']:.0f}%" if "ruiser" in str(roles) else "none" for x in (free, kept)])
    parts += ["**Red rings alive at once round a hero who stands** (average, most):",
              table(["Pack", "Swarmers without a ring", "Swarmers with one",
                     f"Slams within {HEAVY_GAP} s of the last: heavies exempt", "Heavies spaced"], rows)]
    return "\n\n".join(parts)


@functools.lru_cache(maxsize=None)
def ways():
    """{act: [(metres of route, mobs on it)]} for the fighting zones, measured as zone_plan.py does."""
    sys.path.insert(0, str(ROOT / "tools" / "world" / "levels"))
    import zone_plan
    out = {}
    for path in sorted((ROOT / "data" / "world" / "levels").glob("act*/*.json")):
        zone = json.loads(path.read_text())
        if not zone["packs"]:
            continue
        floor = zone_plan.masks(zone)[5]
        start, end = (zone_plan.cell_of(zone, zone["markers"][k]) for k in ("player_spawn", "exit"))
        metres = zone_plan.geodesic(floor, start)[end] * zone["cell"]
        out.setdefault(str(zone["act"]), []).append((metres, sum(p["count"] for p in zone["packs"])))
    return out


def validate(trials=3000):
    """The model in doc 04's own setting (everybody in reach, no gaps) against doc 04's generated tables.
    Returns [(row, column, doc, here)] in percentage points of fights won."""
    text = DOC_04.read_text()
    block = text.split("### Trading blows with a harder pack")[1].split("###")[0]
    columns = (("stands", 1), ("stands", 2), ("stands", 4), ("stands", ALL), ("moves", 1), ("moves", 2), ("moves", 3),
               ("clumsy", 3))
    out = []
    for line in re.findall(r"^\| \d \(level.*$", block, re.M):
        cells = [c.strip() for c in line.strip("| ").split("|")]
        act, cls = cells[0][0], cells[1].lower()
        for (play, targets), value in zip(columns, cells[2:]):
            here = trial(cls, act, play, RECIPES["Hard"][act], targets, trials, room=False)
            out.append((f"act {act} {cls}", f"{play}, hits {targets}", float(value.split("%")[0]), 100 * here["won"]))
    return out


def main():
    if "--validate" in sys.argv:
        rows = validate()
        off = [abs(a - b) for *_, a, b in rows]
        print(table(["Row", "Column", "Doc 04", "Here"], [(r, c, f"{a:.0f}%", f"{b:.1f}%") for r, c, a, b in rows]))
        print(f"{len(rows)} cells: off by {sum(off) / len(off):.1f} points on average, {max(off):.1f} at most")
        return 0
    short = "--write" in sys.argv or "--check" in sys.argv
    block = build_report(short)
    if short:
        old = SPEC.read_text()
        before, rest = old.split(MARK[0])
        new = before + MARK[0] + "\n" + block + "\n" + MARK[1] + rest.split(MARK[1])[1]
        if "--check" in sys.argv:
            print("The spec's tables match." if new == old else "Out of date: run pack_fight.py --write.")
            return int(new != old)
        SPEC.write_text(new)
    print(block)
    return 0


if __name__ == "__main__":
    sys.exit(main())
