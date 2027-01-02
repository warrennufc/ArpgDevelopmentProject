#!/usr/bin/env python3
"""How a boss fight goes: the Wrack Mother against the average hero (spec 0018).

    python3 tools/design/boss_fight.py           prints every table (about 25 s)
    python3 tools/design/boss_fight.py --write   puts them into the spec
    python3 tools/design/boss_fight.py --check   fails when the spec's tables are out of date

Life, hits, the average hero and two of the avoid rates are read from data/balance/fundamentals.json, and the hero's walk
from scripts/player/player.gd. ATTACKS and RULES are decided here (PROPOSED, spec 0018) until Gameplay moves them to a data
file. Everything about how well people play that fundamentals.json does not say is an ASSUMPTION and stands in ASSUMED.

The hero is a port of build_hero() in tools/design/fundamentals/simulate.gd; test_boss_fight.py holds it to the tables of doc
04. Not in the model: places and walls, single skills, the slow of the Net, damage types other than Physical, helpers, and (but for
one row of the sensitivity table) Stagger.
"""
import functools
import json
import math
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = ROOT / "docs" / "design" / "specs" / "0018-boss-fights.md"
BLOCKS = ("attacks", "fight", "tries", "wrong", "acts")
T = json.loads((ROOT / "data" / "balance" / "fundamentals.json").read_text())
ZONE = json.loads((ROOT / "data" / "world" / "levels" / "act1" / "wrack_mothers_lair.json").read_text())
CLASSES = ("warrior", "ranger", "mage")
MOVING = T["hard_pack"]["moving_hero"]
ACT = "1"
SEED = 20270102
FIGHTS = 1000  # a cell: a share near a third is then good to about 1.5 points

# --- Decided by spec 0018 (PROPOSED) ---------------------------------------------------------------
RULES = {
    "first_blow_after": 2.0,  # s from the start of the fight to her first warning
    "phase_at": 0.5,  # share of her life
    "phase_change": 2.5,  # s without an attack; damage still lands
    "blow_gap": 1.0,  # s between two of her blows, at least
    "body_radius": 2.5,  # m
}
LEAST_WARNING = {"light": 1.2, "heavy": 1.4}
RUN_SPEED = 14.0  # m/s, the Keel Run, from its first tick until her middle is where he stood
# shape: (kind, metres...). out: how far the hero's middle has to go, at most, from where he stands when it starts.
# fits: (from, to) metres between their middles. times: of the boss's hit. after: what follows at once in phase 2.
# front: she must have turned to him first. The Keel Run's blow comes later the farther he is: see contact().
ATTACKS = {
    "Low Claw": dict(weight="light", fits=(0, 5.5), shape=("arc", 5.5, 120), out=2.6, times=0.8, warn=1.2, rest=0.6,
                     cooldown=0.0, phase=1, front=True, after="High Claw"),
    "High Claw": dict(weight="heavy", fits=(0, 6), shape=("circle", 2.5), out=2.5, times=1.6, warn=1.4, rest=1.0,
                      cooldown=4.0, phase=1, front=True),
    "Hull Drop": dict(weight="heavy", fits=(0, 6), shape=("circle", 6.0), out=3.1, times=1.7, warn=1.6, rest=2.0,
                      cooldown=10.0, phase=1, front=False),
    "Net": dict(weight="light", fits=(6, math.inf), shape=("circle", 2.0), out=2.0, times=0.8, warn=1.2, rest=0.6,
                cooldown=3.5, phase=1, front=True, after="Keel Run"),
    "Keel Run": dict(weight="heavy", fits=(6, math.inf), shape=("lane", 5.5), out=2.75, times=1.7, warn=1.6, rest=2.0,
                     cooldown=7.0, phase=1, front=True),
    "Oars": dict(weight="heavy", fits=(0, 14), shape=("spokes", 8, 1.0, 14.0), out=0.5, times=1.6, warn=1.4, rest=1.0,
                 cooldown=9.0, phase=2, front=False),
}
ASSUMED = {
    "reaction": 0.35,  # s, spec 0007's average player
    "distance": {"near": 4.0, "far": 12.0},  # m between their middles; a bow reaches 14.5, a staff 12.5
    "turn": {"near": 0.4, "far": 0.2, "after Keel Run": 1.0},  # s to face him: 45, 30 and 100 degrees off, less 10
    "new": {"attacks": 0.60},  # his avoid rates are the clumsy hero's of fundamentals.json
    "good": {"attacks": 0.85, "light": 0.85, "heavy": 0.92},
    "learns_a_try": 0.05,  # of heavy blows avoided and of time attacking, up to the average player's
    "stagger_every": {"warrior": 11.0, "ranger": 20.0, "mage": None},  # s, Sparth, bow and staff (spells) in spec 0009
}
PLAYS = ("stands", "new", "average", "good")


# --- The average hero, as in simulate.gd -------------------------------------------------------------
def boss_level(act=ACT):
    """An act's boss has the act's last level, as loot_sim.py drops its items."""
    return T["acts"][act]["levels"][1]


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


def boss_life(level):
    m = T["mobs"]
    bend, end = m["life_slope_change_level"], T["levelling"]["story_end_level"]
    extra = m["life_extra_per_level"] * (min(level, bend) - 1)
    extra += m["life_extra_per_level_late"] * max(0, min(level, end) - bend)
    growth = T["reference_hit"]["growth_per_level"] ** (level - 1)
    return m["life_at_level_1"] * growth * (1 + extra) * m["roles"]["boss"]["life"] * m["ranks"]["boss"]["life"]


def boss_hit(level):
    m = T["mobs"]
    return reference_hit(level) * (1 + m["damage_extra_per_level"] * (level - 1)) * m["roles"]["boss"]["damage"]


@functools.cache
def build_hero(cls, level):
    main, hit = expected("main_attribute", level), reference_hit(level)
    life = T["life"]["base_in_reference_hits"] * hit
    life *= 1 + T["attributes"]["life_pct_per_stamina"] * expected("stamina", level) / 100
    bonus = T["attributes"]["damage_pct_per_main_attribute"] * main
    bonus += expected("mage_spell_damage_pct", level) if cls == "mage" else 0
    attack = T["basic_attacks"][cls]
    speed = 1 + min(expected("speed_pct", level), T["offence"]["attack_speed_cap_pct"]) / 100
    scale = expected("weapon", level) * hit / reference_hit(1) * expected("skill", level) * (1 + bonus / 100)
    time = (attack["windup_seconds"] + attack["recovery_seconds"]) / speed
    guard = hit * (1 + T["attributes"]["defence_pct_per_attribute"] * main / 100)
    d = T["defences"]
    return {
        "class": cls, "life": life, "low": attack["damage"][0] * scale, "high": attack["damage"][1] * scale,
        "crit": expected("crit_chance_pct", level) / 100, "crit_damage": expected("crit_damage_pct", level) / 100,
        "windup": attack["windup_seconds"] / speed, "time": time,
        "armor": expected("armor", level) * guard if cls == "warrior" else 0.0,
        "dodge": curve(expected("dodge", level) * guard, d["dodge_k_per_reference_hit"] * hit) if cls == "ranger" else 0.0,
        "barrier": min(expected("mana_barrier", level) * guard, life * d["mana_barrier_cap_pct_of_life"] / 100)
        if cls == "mage" else 0.0,
        "regen": life * (T["life"]["regen_pct_per_second"] + expected("life_regen_pct", level)) / 100,
        "on_hit": life * expected("life_on_hit_pct", level) / 100
        * min(1.0, time * T["life"]["on_hit_heals_per_second_max"]),
    }


def play(name, cls):
    """What a player of this kind does: share of time he attacks, share of light and heavy blows he avoids."""
    if name == "stands":
        return {"attacks": 1.0, "light": 0.0, "heavy": 0.0}
    light = MOVING["swings_avoided_pct"][cls] / 100
    if name == "new":
        return {**ASSUMED["new"], "light": light, "heavy": MOVING["clumsy_slams_avoided_pct"] / 100}
    if name == "average":
        return {"attacks": MOVING["attacking_time_pct"] / 100, "light": light, "heavy": MOVING["slams_avoided_pct"] / 100}
    return dict(ASSUMED["good"])


# --- What the boss does --------------------------------------------------------------------------------
def contact(name, distance):
    """Seconds from the end of the warning to (the blow, the start of her rest)."""
    if name != "Keel Run":
        return 0.0, 0.0
    return (distance - RULES["body_radius"]) / RUN_SPEED, distance / RUN_SPEED


def turns(ranged, phase_two_from=math.inf, attacks=None, rules=RULES, still=False, until=900.0):
    """Her attacks one after another: (name, start of the warning, moment of the blow, end of its rest).

    Of the attacks that fit and are ready she takes the one whose last use is longest ago; ties in the table's order. A
    melee hero is always near. A ranged hero is far, except for the attack after a Keel Run, which ends where he stood.
    phase_two_from: a function of the time, or a moment. still: he never moves, so she never has to turn."""
    attacks = attacks or ATTACKS
    two = phase_two_from if callable(phase_two_from) else lambda t: t >= phase_two_from
    now, used, changed, follow, last = rules["first_blow_after"], {}, False, None, None

    def place(after):
        return "near" if not ranged or after == "Keel Run" else "far"

    def fits(name, where):
        low, high = attacks[name]["fits"]
        return low <= ASSUMED["distance"][where] <= high and (attacks[name]["phase"] == 1 or changed)
    while now < until:  # asked again only when her last rest is over, so `two` sees her life at that moment
        if not changed and two(now):
            changed, follow = True, None
            now += rules["phase_change"]
        elif last and not follow and not still:
            now += ASSUMED["turn"]["after Keel Run" if last == "Keel Run" else place(last)]
        where = place(last)
        name = follow
        while not name:
            fit = [n for n in attacks if fits(n, where)]
            ready = [n for n in fit if n not in used or now >= used[n] + attacks[n]["cooldown"] - 1e-9]
            if ready:
                name = min(ready, key=lambda n: used.get(n, -1.0))
            else:  # she walks after him until something is ready
                now = min(used[n] + attacks[n]["cooldown"] for n in fit)
        a = attacks[name]
        used[name] = now
        hits, stops = contact(name, ASSUMED["distance"][where])
        blow, end = now + a["warn"] + hits, now + a["warn"] + stops + a["rest"]
        follow = a.get("after") if changed else None
        if follow and fits(follow, place(name)) and blow >= used.get(follow, -99.0) + attacks[follow]["cooldown"] - 1e-9:
            end = blow  # a pair: the next warning starts as this blow lands
        else:
            follow = None
        yield name, now, blow, end
        now, last = end, name


def fight(hero, how, rng, level, damage=1.0, life=1.0, stagger=None, barrier_wait=None, **boss):
    """One fight. Returns won, seconds, blows landed, attacks she made and her life left."""
    h = hero
    left = boss_life(level) * life
    half, taken = left * RULES["phase_at"], T["mobs"]["roles"]["boss"]["physical_taken_pct"] / 100
    wait = barrier_wait or T["defences"]["mana_barrier_unhit_seconds"]
    hit, d, e = boss_hit(level) * damage, T["defences"], T["life"]
    full, state = left, {"two": False}
    attacks = turns(h["class"] != "warrior", lambda t: state["two"], still=how["heavy"] == 0, **boss)
    me, barrier, meter = h["life"], h["barrier"], rng.random()
    now, hurt_at, strike, step = 0.0, 0.0, h["windup"], h["time"] / how["attacks"]
    blows = made = 0
    name, start, blow, end = next(attacks)
    stagger = (stagger or {}).get(h["class"])
    held = stagger * rng.uniform(0.8, 1.2) if stagger else math.inf
    while True:
        at = min(strike, blow)
        since, delta = now - hurt_at, at - now
        slow = min(max(e["unhit_seconds"] - since, 0.0), delta)
        me = min(h["life"], me + h["regen"] * (slow + e["regen_unhit_multiplier"] * (delta - slow)))
        refill = min(max(since + delta - wait, 0.0), delta) / d["mana_barrier_refill_seconds"]
        barrier = min(h["barrier"], barrier + h["barrier"] * refill)
        now = at
        if strike <= blow:  # a tie is the hero's (doc 02)
            crit = h["crit_damage"] if rng.random() < h["crit"] else 1.0
            left -= rng.uniform(h["low"], h["high"]) * taken * crit
            me = min(h["life"], me + h["on_hit"])
            strike += step
            state["two"] = left <= half
            if left <= 0:
                return dict(won=True, seconds=now, blows=blows, made=made, left=0.0, life=me / h["life"])
            continue
        if name is None:  # her rest is over, and she chooses again
            name, start, blow, end = next(attacks)
            continue
        a = (boss.get("attacks") or ATTACKS)[name]
        broken = start < held <= start + a["warn"]
        while held <= now:
            held += stagger * rng.uniform(0.8, 1.2)  # else it would keep step with her own rhythm
        made += 1
        weight, times = a["weight"], a["times"]
        name, blow = None, end
        if broken or rng.random() < how[weight]:
            continue
        if weight == "light":
            meter += h["dodge"]
            if meter >= 1 - 1e-9:
                meter -= 1
                continue
        part = hit * times
        part *= 1 - curve(h["armor"], d["armor_k_per_hit"] * part)
        soaked = min(barrier, part)
        barrier, me, hurt_at, blows = barrier - soaked, me - part + soaked, now, blows + 1
        if me <= 0:
            return dict(won=False, seconds=now, blows=blows, made=made, left=left / full, life=0.0)


def trial(cls, how, level=None, hero_level=None, fights=FIGHTS, **options):
    """Averages over many fights. how: a name of PLAYS or what play() gives."""
    level = level or boss_level()
    hero, rng = build_hero(cls, hero_level or level), random.Random(SEED)
    how = play(how, cls) if isinstance(how, str) else how
    runs = [fight(hero, how, rng, level, **options) for _ in range(fights)]
    won, lost = [r for r in runs if r["won"]], [r for r in runs if not r["won"]]

    def mean(rows, key):
        return sum(r[key] for r in rows) / len(rows) if rows else math.nan
    return {"win": len(won) / fights, "kill": mean(won, "seconds"), "die": mean(lost, "seconds"),
            "blows": mean(runs, "blows"), "made": mean(runs, "made"), "survives": mean(lost, "blows"), "left": mean(lost, "left"),
            "life": mean(won, "life")}


def nonstop(cls, level, fights=200):
    """Seconds to kill her when nobody strikes back and he never pauses: doc 04's boss target."""
    hero, rng, life = build_hero(cls, level), random.Random(SEED), boss_life(level)
    total, taken = 0.0, T["mobs"]["roles"]["boss"]["physical_taken_pct"] / 100
    for _ in range(fights):
        left, now = life, hero["windup"] - hero["time"]
        while left > 0:
            now += hero["time"]
            crit = hero["crit_damage"] if rng.random() < hero["crit"] else 1.0
            left -= rng.uniform(hero["low"], hero["high"]) * taken * crit
        total += now
    return total / fights


def changed(how, by):
    return {key: min(0.98, max(0.0, value + (by or {}).get(key, 0.0))) for key, value in how.items()}


def tries(cls, learns=None, bent=None, fights=FIGHTS, **options):
    """Chance to win each try of a new player who learns, and the tries he needs on average."""
    learns = ASSUMED["learns_a_try"] if learns is None else learns
    first, best = play("new", cls), play("average", cls)
    chances, still, needs, n = [], 1.0, 0.0, 0
    while still > 0.001 and n < 60:
        how = dict(first)
        for key in ("attacks", "heavy"):
            how[key] = min(first[key] + learns * n, best[key])
        if n < 1 or how != chances[-1][0]:
            win = trial(cls, changed(how, bent), fights=fights, **options)["win"]
        chances.append((how, win))
        needs, still, n = needs + still, still * (1 - win), n + 1
    return [c[1] for c in chances], needs


# --- Getting out -----------------------------------------------------------------------------------------
def player(name):
    return float(re.search(rf"^@export var {name}: float = ([\d.]+)", (ROOT / "scripts/player/player.gd").read_text(), re.MULTILINE)[1])


def walk_out(metres, rate=120):
    """Seconds from standing until he has walked so far, tick by tick (spec 0001)."""
    top, push, ease = player("move_speed"), player("acceleration"), player("acceleration_ease")
    speed = gone = 0.0
    ticks = 0
    while gone < metres:
        speed = min(top, speed + push * (1 - (1 - ease) * speed / top) / rate)
        gone += speed / rate
        ticks += 1
    return ticks / rate


def own_windup(attack):
    """The longest wind-up that can root him when the mark appears: the axe's near her, the bow's or staff's from afar (the
    game's own files, for fundamentals.json still has the axe at 0.40 s)."""
    files = ["warrior_axe_basic"] if attack["fits"][1] <= 6 else ["warrior_axe_basic", "ranger_bow_basic", "mage_staff_basic"]
    return max(float(re.search(r"^windup = ([\d.]+)", (ROOT / f"data/skills/{f}.tres").read_text(), re.MULTILINE)[1])
               for f in files)


def area(shape):
    """Square metres of floor an attack marks, her own body left out where she stands on it."""
    kind, *size = shape
    body = RULES["body_radius"]
    if kind == "arc":
        return math.pi * (size[0] ** 2 - body ** 2) * size[1] / 360
    if kind == "lane":
        rx, _ = arena()["radii"]
        return size[0] * 2 * (rx - body / 2)  # the longest there can be: from rim to rim, hull included
    if kind == "spokes":
        return size[0] * size[1] * (size[2] - body)
    return math.pi * size[0] ** 2


def arena():
    zone = ZONE["boss_arena"]
    return next(c for c in ZONE["clearings"] if c["name"] == zone["clearing"])


def floor_share(shape):
    rx, ry = arena()["radii"]
    return area(shape) / (math.pi * rx * ry)


def pace(ranged, phase):
    """Her blows if nobody avoids any: damage a second over that of doc 04's boss, and the rest windows."""
    rows = list(turns(ranged, 0.0 if phase == 2 else math.inf, until=600.0))
    span = rows[-1][3] - rows[0][1]
    damage = sum(ATTACKS[r[0]]["times"] for r in rows) / span
    ends = [(r[2], r[3]) for r in rows if r[0] in ("Hull Drop", "Keel Run")]
    gaps = [b[2] - a[2] for a, b in zip(rows, rows[1:])]
    return {"share": damage * T["mobs"]["roles"]["boss"]["attack_interval"], "every": span / len(rows),
            "window_every": (ends[-1][0] - ends[0][0]) / (len(ends) - 1), "least_gap": min(gaps),
            "window_gap": max(b[0] - a[0] for a, b in zip(ends, ends[1:]))}


# --- The tables --------------------------------------------------------------------------------------------
def table(head, rows):
    return "\n".join(["| " + " | ".join(map(str, r)) + " |" for r in [head, ["---"] * len(head), *rows]])


def three(values, form="{:.0f}"):
    return " / ".join("-" if math.isnan(v) else form.format(v) for v in values)


def words(shape):
    kind, *s = shape
    return {"arc": lambda: f"{s[1]}° in front, {s[0]} m from her middle", "circle": lambda: f"Circle, radius {s[0]} m",
            "lane": lambda: f"Lane, {s[0]} m wide, to {RULES['body_radius']} m past where he stood",
            "spokes": lambda: f"{s[0]} lines from her, {s[1]:.0f} m wide, {s[2]:.0f} m long"}[kind]()


def distance(fits):
    low, high = fits
    return f"{low} m or more" if high == math.inf else f"up to {high} m"


def attack_tables():
    hit, react = boss_hit(boss_level()), ASSUMED["reaction"]
    base = T["life"]["base_in_reference_hits"] * reference_hit(boss_level())
    rows = [[n, a["weight"].capitalize(), words(a["shape"]), distance(a["fits"]), f"{a['warn']:.1f}", f"{a['rest']:.1f}",
             f"{a['cooldown']:.1f}", f"{a['times']:.1f}x = {a['times'] * hit:.0f}", "2" if a["phase"] == 2 else "1, 2"]
            for n, a in ATTACKS.items()]
    out = [table(["Attack", "Weight", "Shape", "Hero from her middle", "Wind-up, s", "Rest, s", "Cooldown, s", "Damage", "Phase"],
                 rows), "",
           f"1.0x is the boss's hit of level {boss_level()}, {hit:.1f} before defences. The blow lands as the wind-up ends. Only "
           f"the Keel Run's comes later, by (distance - {RULES['body_radius']}) / {RUN_SPEED:.0f} s: "
           f"{contact('Keel Run', 12)[0]:.2f} s at 12 m.", ""]
    rows = []
    for n, a in ATTACKS.items():
        walk, own = walk_out(a["out"]), own_windup(a)
        rows.append([n, f"{a['out']:.1f} m", f"{walk:.2f} s", f"{a['warn'] - react - walk:.2f} s",
                     f"{a['warn'] - react - own - walk:.2f} s", f"{floor_share(a['shape']):.0%}", f"{a['times'] * hit / base:.0%}"])
    out += [table(["Attack", "Farthest way out", "Walking it", f"Spare after a {react} s reaction", "The same, just rooted in a "
                   "blow of his own", "Share of the arena marked, at most", "Of base life"], rows), ""]
    rows = [[w, p, f"{v['every']:.1f} s", f"{v['share']:.0%}", f"{v['window_every']:.0f} s, {v['window_gap']:.0f} s at most",
             f"{v['least_gap']:.1f} s"]
            for w, r in (("Near, melee", False), ("Far, ranged", True)) for p in (1, 2) for v in [pace(r, p)]]
    return "\n".join(out + [table(["The hero fights", "Phase", "A blow every", "Her damage, of doc 04's boss",
                                   "A rest of 2 s or more every", "Shortest time between two blows"], rows)])


def fight_table():
    level = boss_level()
    low, high = T["targets"]["boss_time_to_kill_seconds"][ACT]
    rows = []
    for name in PLAYS:
        how, r = [play(name, c) for c in CLASSES], [trial(c, name) for c in CLASSES]
        rows.append([{"stands": "Stands still", "new": "New, first try", "average": "Average", "good": "Good"}[name],
                     f"{how[0]['attacks']:.0%}", three([100 * h["light"] for h in how]) + "%", f"{how[0]['heavy']:.0%}",
                     three([x["kill"] for x in r]), three([x["blows"] for x in r], "{:.1f}"), three([x["survives"] for x in r], "{:.1f}"),
                     three([x["die"] for x in r]), three([100 * x["win"] for x in r]) + "%"])
    return "\n".join([
        f"She has {boss_life(level):,.0f} life. Attacked without pause she lasts {three([nonstop(c, level) for c in CLASSES])} s, inside doc "
        f"04's {low} to {high} s. Each cell: Warrior / Ranger / Mage.", "",
        table(["Player", "Attacks", "Light blows avoided", "Heavy avoided", "Seconds to kill, fights won", "Blows taken in a fight",
               "Blows it takes to kill him", "Dies after, s", "Wins"], rows)])


def tries_table():
    runs = {c: tries(c) for c in CLASSES}
    rows = []
    for c, (wins, needs) in runs.items():
        by_three = 1 - math.prod(1 - w for w in (wins + wins[-1:] * 3)[:3])
        rows.append([c.capitalize(), *(f"{w:.0%}" for w in (wins + wins[-1:] * 4)[:4]), f"{by_three:.0%}", f"{needs:.1f}"])
    return table(["A new player", "Wins try 1", "Try 2", "Try 3", "Try 4", "Has won within three", "Tries on average"], rows)


def wrong_table():
    """The same, each assumption changed by itself."""
    level = boss_level()
    harder = {n: dict(a, times=a["times"] * 1.1) for n, a in ATTACKS.items()}

    def row(name, new=None, bent=None, **options):
        cells = [three([100 * trial(c, changed(play(who, c), bent), **options)["win"] for c in CLASSES]) + "%"
                 for who in ("new", "average")]
        learns = {} if new is None else {"learns": new}
        needs = [tries(c, bent=bent, **learns, **options)[1] for c in CLASSES]
        return [name, *cells, three(needs, "{:.1f}")]
    rows = [row("**As above**"),
            row("Avoids 10 points more of every blow", bent={"light": 0.1, "heavy": 0.1}),
            row("Avoids 10 points fewer", bent={"light": -0.1, "heavy": -0.1}),
            row("Attacks 10 points more of the time", bent={"attacks": 0.1}), row("Attacks 10 points less", bent={"attacks": -0.1}),
            row("Learns nothing from a try", new=0.0),
            row("Comes two levels early", hero_level=level - 2), row("Comes two levels late", hero_level=level + 2),
            row("Every full Stagger bar breaks a wind-up it meets", stagger=ASSUMED["stagger_every"]),
            row("The barrier refills after 12 s without damage, not 4", barrier_wait=12.0),
            row("Her damage +10%", attacks=harder)]
    return table(["What is different", "New, first try, wins", "Average, wins", "Tries a new player needs"], rows)


def acts_table():
    """Her attacks and rhythm with the life and the hit of the other acts' bosses."""
    rows = []
    for act in T["acts"]:
        level = boss_level(act)
        low, high = T["targets"]["boss_time_to_kill_seconds"][act]
        rows.append([f"{act}, level {level}", f"{boss_life(level):,.0f}", f"{boss_hit(level):.0f}",
                     f"{three([nonstop(c, level) for c in CLASSES])} s", f"{low} to {high} s",
                     *(three([100 * trial(c, p, level=level)["win"] for c in CLASSES]) + "%" for p in ("new", "average"))])
    return table(["Act", "Life", "Hit, 1.0x", "Killed without pause in", "Doc 04", "New, first try, wins", "Average, wins"], rows)


def blocks():
    return dict(zip(BLOCKS, (attack_tables(), fight_table(), tries_table(), wrong_table(), acts_table())))


def filled(text, parts):
    for name, body in parts.items():
        start, end = f"<!-- boss:{name} -->", f"<!-- /boss:{name} -->"
        before, rest = text.split(start)
        text = before + start + "\n" + body + "\n" + end + rest.split(end)[1]
    return text


def main():
    parts = blocks()
    if not {"--write", "--check"} & set(sys.argv):
        print("\n\n".join(parts.values()))
        return
    old = SPEC.read_text()
    new = filled(old, parts)
    if "--write" in sys.argv:
        SPEC.write_text(new)
    elif new != old:
        raise SystemExit("Spec 0018's tables are out of date. Run tools/design/boss_fight.py --write")


if __name__ == "__main__":
    main()
