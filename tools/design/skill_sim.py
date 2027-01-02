#!/usr/bin/env python3
"""Checks and simulates the skill trees in docs/design/skills/ (see README.md there).

    python3 tools/design/skill_sim.py --check     rules, builds, wording, and that balance.md is up to date,
                                                  with the hand-written tables listed in check_hand()
    python3 tools/design/skill_sim.py --report    the tables of balance.md
    python3 tools/design/skill_sim.py --write     --report, written between balance.md's markers

Every number of a skill comes from the sim tables in the class files. Assumptions made here:

Fight. Nothing moves and everybody attacks all the time. Expected values, no dice. The boss is one
  target; the pack is five standing together; "sustained" enemies never die. Kill times have real
  life totals; there, capstones and buffs without damage are saved, Momentum and Steady Aim start at
  zero, a dying enemy passes its Ignite on, and nobody has to walk up to the pack first.
Rotation. Greedy: buffs whenever ready, then the ready skill with most damage per second of casting,
  if it beats the basic attack. The cooldown starts on the press. A landed basic takes 0.25 s off all
  cooldowns. No recovery is cancelled ("recovery cancelled" in the sensitivity table does).
Gear. "Average" is expected_hero of PR #149 (skill_rules.py reads it): weapon, main attribute, crit, speed and the
  Mage's spell damage. Its attribute row already holds the 0.5 a spent skill point gives. "Great", level 60 only,
  is spec 0005's good-rare weapon, five mid rolls and those skill points, with the average crit, speed and spell
  damage. Hand axe, skeans and wand grow like the two-handed weapons. No cooldown recovery or skill level from gear.
Builds. At a level without a written build: the points of the next lower written build, in the order they are
  listed, then those of the next higher one. check_build must accept the result.
Ratio. Damage per second of the full rotation on one target for 120 s, over that of #149's plain basic attack: the
  class's two-handed weapon, same level, gear quality and attributes, no tree, no Momentum or Steady Aim. The own
  ratio divides by basics of the same hero instead: same weapon, passives, Momentum and Steady Aim, empty bar.
Effects. A buff that sits on a skill works for its real duration after each cast, only if the skill
  is on the bar; Red Harvest counts 85% for its climb. Bosses count as Staggered 8% of the time for
  Fear Feeds. A passive uses the uptime in its row; it is dropped if the weapon or the skills it
  needs are missing. Rows listed in SIMULATED are worked out from the fight instead.
Momentum. Simulated stacks, lost after 2 s without a melee hit, times 0.9 for forced breaks. Rooted Oak counts a hit
  taken or blocked every 2.5 s on a boss, 1.6 s on one mob and 1 s in a pack.
One skill at a time. Blood Up lights when a hit lands at five Momentum, waits 3 s for the next damaging skill, capstones
  excepted, and lights again 8 s later at the earliest. Nobody holds a big skill back for it or for Called Stroke.
Song of the Fallen Legion. One cut 0.4 s after the first weapon hit in each second, one more for each other shout.
Sundering Strike. Half a target more from rank 3, its second circle.
Steady Aim. 70% of its 30 points on a boss, 50% on a pack; Beacon Arrow's crit damage follows it.
Damage over time. One of a kind per enemy, the one with most damage left stays; source bonuses fixed when applied.
Mage. Ignite, Chill, Freeze, Shock, Shatter, Overload, Whin Fire, Cold Patience simulated per enemy
  with mage.md's rules; Hoar Ring Freezes 0.4 s after contact. Fireball rank 3 hits 4 when it strikes a burning or
  Frozen enemy. From each enemy it starts on, a Shatter or Whin Fire reaches 3 of the pack, an
  Overload 4. Holding Fireball for a boss's Freeze, stoking Pyre, Rime Ward's break, Cauterize's flare and
  Barrier-break Chills are left out.
Traps. An enemy sets them off 2.0 s after the throw (Keg) or 1.0 s. With Fowler's Line the hero shoots
  the Keg as often as its row says and pays 0.35 s for it. Wrecker's Gambit gets 4 blasts.
Pack. A skill hits "targets" of the five; wand + focus hits 10% fewer with circles (its radius is 15%
  smaller, its casts 15% shorter). Basics hit: Sparth 2.67 enemies, hand axe 2, skeans 1.6, staff 1 + 0.75 in
  burst damage, bow and wand 1. Hold the Line blocks two hits on a boss, three in a pack.
Special enemies. Armour takes 40% off a 100% SP hit (as on the cards), so small hits lose more.
Survival. Hits of an on-level chaser, one a second for 20 s, all Physical or with act 4's share of elemental hits; no
  moving, no class dodge or regen. Average gear is expected_hero; great gear is 0005's good-rare ratings x what 59
  skill points add. The targe gives Block and no Armor (M, 26 Dec 2026). The focus holds a chest piece's rating: 1.2
  hits, 41% of the average hero's own; a good-rare one is 27% of a good-rare kit (0005's generator, band 6). The targe's
  old Armor, 47 and 28%, is only a comparison. 26 block points. Half of a pack's
  hits come from the front, where Block works; a sure block waits for the next one that does. Table uptimes for tree defences; one full Barrier.
Standing in a pack. The same toughness with life regen, against chasers that swing until the fight model kills them.
  Life regen is the 1% plus the average hero's gear, and his life on hit heals once for every attack. Skills hit five enemies at most, and a defence works at its table uptime from the first second.
Harder pack. #149's hard_pack: chasers and two bruisers, chasers killed first. Buffs and capstones start ready and are used,
  unlike in a normal pack: this is the fight they are for. The hero's damage is an average, as above;
  the mobs' swings, dodges, blocks and elements are rolled. A moving hero attacks and avoids swings as #149 assumes;
  cooldowns and damage over time run on between attacks. Slams ignore Dodge. Freeze, Stagger, Root and slows hold back
  no swing, the class dodge is only in the avoided share, and Steady Aim and Momentum keep the values above.
"""
import ast
import random
import re
import sys
from pathlib import Path

from loot_sim import best_roll
from skill_data import CLASSES, DOCS, POINT, REFERENCE, SETUP, WEAPON, WINDOW, expected, load
from skill_fight import Fight
from skill_rules import (ATTACKERS, BANDS, BOSS_LIFE, ELEMENTAL, HARD_PACK, HERO, HERO_LEVELS, HIT_SLOPE, LIFE_BEND,
                         LIFE_SLOPE, REFILL, REFILL_AFTER, REGEN, ROLES, RULES, SWING, UNHIT, UNHIT_REGEN)

LEVELS = (10, 30, 60, 100)
BUDGET_TIME = {"bulwark": 0.60, "rogue": 0.40, "ranger": 0.65, "hunter": 0.65, "saboteur": 0.65, "warrior": 0.85,
               "ravager": 0.85, "warcry": 0.85, "mage": 0.70, "fire": 0.70, "frost": 0.70, "storm": 0.70}
# Skills allowed outside the 15% tolerance, with the reason. None at the moment; the check refuses any other.
EXCUSED = {}
STATS = set("inc_damage more_damage crit_chance crit_damage speed cdr inc_dot taken reaction armor_pct dodge_pct "
            "barrier_pct block life_pct dr regen heal utility".split())
CAPS = {"inc_damage": 60, "crit_chance": 10, "speed": 15, "cdr": 15, "more_damage": 20, "dr": 25}
LEADS = {"Gatekeeper": "Bulwark", "Reaper": "Ravager", "Muster": "Warcry", "Shield and Drum": "Bulwark + Warcry",
         "lane_warden": "Hunter", "in_and_out": "Rogue", "powder_and_wire": "Saboteur", "bog_thief": "Rogue + Saboteur",
         "long_burn": "Fire", "icebreaker": "Frost", "stormglass": "Storm", "flint_and_steel": "Fire + Storm"}
# Spec 0005's good-rare kits, in reference hits: Armor (67% of a reference hit), Dodge (61% at 0005's K of 5), Barrier.
GREAT = {"armor": 14.6, "dodge": 10.5, "barrier": 12.0}
# What the setup carries, and how much its off-hand adds to the class defence in average gear. The targe's share is its
# old Armor, which M took away: defences() leaves it out unless `targe` says otherwise.
OWN = {"sparth": ("armor", 1), "axe_targe": ("armor", 1.47), "bow": ("dodge", 1), "skeans": ("dodge", 1),
       "staff": ("barrier", 1), "wand_focus": ("barrier", 1.41)}
GREAT_OFFHAND = {"axe_targe": 1.28, "wand_focus": 1.27}
BLOCK_POINTS = 26  # a band 6 targe, spec 0005: 20 + band
# Share of a pack's hits that land in the targe's front 120 degrees. ASSUMPTION: three to five chasers evenly round the hero
# give 20 to 33%, the same chasers side by side in front of him 60 to 100%. A doorway is 100%.
FRONT = 0.5
KEPT = 1 - RULES["defences"]["block_damage_removed_pct"] / 100
ACTS = {8: "1", 23: "2", 38: "3", 53: "4"}  # middle level of each act, #149
FULL = {"opts": {"spell": 2}.items()}  # spell damage on Mage gear as it was before #155 halved it, to show why
ONE_SKILL = {"blood_up", "called_stroke", "smoke_and_shadow", "first_frost"}  # bonuses that reach one skill, or basics only
# Words of the simulation's code that are not talents; any other lower-case word there must be an id of a class file.
VOCABULARY = set("""actives acts aim all_in armoured at_most average bar basic bleed boss build builds cancel chaos class condition defence design
docs effects great heavy ignite kind level light lightning melee mob moving nimble no_capstone no_momentum overload pack patience
physical points poison ranged resistant rmax self setup shatter skills solo_basic solo_burst stat sun thunder
trap up_boss up_pack walk whin wither""".split())
WORDS = {"inc_damage": "bonus", "inc_dot": "bonus", "inc_skill": "bonus", "taken": "bonus", "more_damage": "multiplier"}
TRIALS = 1000  # fights a cell of the harder-pack table: a share near 90% is then good to about 1 point
MARK = ("<!-- report:start -->", "<!-- report:end -->")


def regen_at(level):
    """Life regen a second as a share of life: the 1% everybody has, plus the average hero's gear."""
    return REGEN + expected("regen", level) / 100


ON_HIT_A_SECOND = RULES["life"]["on_hit_heals_per_second_max"]


def on_hit_at(level, fight):
    """Life on hit a second as a share of life: the average hero's gear, once for every attack of this fight (#335)."""
    return expected("on_hit", level) / 100 * min(ON_HIT_A_SECOND, fight.attacks / max(fight.t, 1e-9))


def mob_life(level):
    """A normal chaser of PR #149."""
    extra = (LIFE_SLOPE[0] * (min(level, LIFE_BEND) - 1) + LIFE_SLOPE[1] * max(0, min(level, 60) - LIFE_BEND) +
             LIFE_SLOPE[2] * max(0, level - 60))
    return 80 * 1.04 ** (level - 1) * (1 + extra)


def build_at(data, cls, name, level):
    """A written build, or a legal one for another level made from its neighbours."""
    acts = data[cls]["acts"]
    mine = sorted((b for b in data[cls]["builds"] if b["build"] == name), key=lambda b: b["level"])
    exact = [b for b in mine if b["level"] == level]
    if exact:
        return exact[0]
    after = next((b for b in mine if b["level"] > level), None)
    if not after:
        return None
    before = [b for b in mine if b["level"] < level][-1:]
    where = {k: (a["tree"], a["tier"]) for k, a in acts.items()}
    where |= {e["id"]: (e["tree"], e["tier"]) for e in data[cls]["effects"] if e["kind"] == "passive"}
    points = {}
    for source in before + [after]:
        for _ in range(3):  # a talent whose tier is still shut waits for the next pass
            for k, n in source["points"].items():
                tree, tier = where[k]
                while points.get(k, 0) < min(n, after["points"].get(k, 0)) and sum(points.values()) < level - 1:
                    below = sum(v for j, v in points.items() if where[j][0] == tree and where[j][1] < tier)
                    if below < 5 * (tier - 1) or (tier == 5 and level < 30):
                        break
                    points[k] = points.get(k, 0) + 1
    known = [k for b in [after] + before for k in b["bar"] if k in points or acts[k]["tier"] == 0]
    bar = list(dict.fromkeys(known + [data_core(data, cls)]))[:5]
    built = dict(after, level=level, points=points, bar=bar)
    wrong = check_build(built, acts, where, CLASSES[cls])
    if wrong:
        raise SystemExit(f"{name} {level}: {wrong}")
    return built


# --- Check --------------------------------------------------------------------------------------
def check(data):
    bad = []
    for cls, trees in CLASSES.items():
        acts, effects = data[cls]["acts"], data[cls]["effects"]
        passives = {e["id"]: (e["tree"], e["tier"]) for e in effects if e["kind"] == "passive"}
        if len(data[cls]["actives"]) != 16 or len(acts) != 16 or len(passives) != 15:
            bad.append(f"{cls}: {len(acts)} actives and {len(passives)} passives, expected 16 and 15")
        for tree in trees:
            layout = sorted(a["tier"] for a in acts.values() if a["tree"] == tree)
            layout += sorted(t for tr, t in passives.values() if tr == tree)
            if layout != [1, 1, 2, 4, 5, 1, 2, 3, 3, 4]:
                bad.append(f"{tree}: tier layout {layout}")
        bad += check_budget(cls, acts) + check_effects(trees, acts, effects)
        bad += check_words(cls, data[cls])
        where = {k: (a["tree"], a["tier"]) for k, a in acts.items()} | passives
        bad += check_shares(cls, data, trees)
        for b in data[cls]["builds"]:
            bad += [f"{b['build']} {b['level']}: {e}" for e in check_build(b, acts, where, trees)]
        for tree in trees:
            if {b["level"] for b in data[cls]["builds"] if LEADS.get(b["build"]) == tree.capitalize()} != set(LEVELS):
                bad.append(f"{tree}: no lead build at every one of {LEVELS}")
    return bad + check_ids(data)


def check_words(cls, tables):
    """A card or passive row that changes damage must say whether it is a bonus or a multiplier."""
    bad, text = [], (DOCS / f"{cls}.md").read_text()
    lines = text.split("\n")
    for e in tables["effects"]:
        word, k = WORDS.get(e["stat"].partition(":")[0]), e["id"]
        word = "multiplier" if word and "multiplier" in e["condition"] else word
        if not word:
            continue
        if e["kind"] == "passive":
            place = next((x for x in lines if x.startswith(f"| `{k}`")), "")
        else:
            heads = [i for i, x in enumerate(lines) if x.startswith("#")] + [len(lines)]
            cards = ["\n".join(lines[a:b]) for a, b in zip(heads, heads[1:])
                     if k in lines[a].lower().replace("'", "").replace(" ", "_")]
            place = cards[-1] if cards else ""  # the tree maps come first and can name a skill too
        if word not in place:
            bad.append(f"{cls} {k}: its card or row does not say '{word}'")
    heavy = next((x for x in lines if x.startswith("**Heavy skills:**")), "")
    for k, a in tables["acts"].items():
        named = k in heavy.lower().replace("'", "").replace(" ", "_")
        if named != (a["weight"] == "heavy"):
            bad.append(f"{cls} {k}: the heavy skills line and the table disagree")
    return bad


def budget(a, cls):
    base = BUDGET_TIME[cls if a["tree"] == "core" else a["tree"]]
    cooldown = 25 * min(a["cd"], 20) + 15 * max(0, a["cd"] - 20)
    return (100 * (a["windup"] + a["recovery"]) / base + cooldown) * a["area"] * (1 - a["riders"])


def check_budget(cls, acts):
    bad = []
    for k, a in acts.items():
        first, last = a["dmg_r1"] + a["dot_r1"], a["dmg_r5"] + a["dot_r5"]
        if not first:
            continue
        off, grow = first / budget(a, cls) - 1, 1 if a["tier"] == 5 else 1.3 if a["tier"] == 0 else 1.5
        if abs(off) > 0.15 and k not in EXCUSED:
            bad.append(f"{k}: {off:+.0%} from its budget of {budget(a, cls):.0f}% SP")
        if abs(last / first - grow) > 0.02:
            bad.append(f"{k}: rank 5 is {last / first:.2f} times rank 1, expected {grow}")
    return bad


def check_effects(trees, acts, effects):
    bad = []
    for e in effects:
        stat, _, target = e["stat"].partition(":")
        if (stat not in STATS and stat != "inc_skill") or (target and target not in acts):
            bad.append(f"{e['id']}: unknown stat {e['stat']}")
        if e["kind"] != "passive" and e["id"] not in acts:
            bad.append(f"{e['id']}: effect of an unknown skill")
        if not (0 <= e["up_boss"] <= 1 and 0 <= e["up_pack"] <= 1):
            bad.append(f"{e['id']}: uptime outside 0 to 1")
        if e["kind"] != "passive" and e["id"] in WINDOW and stat not in ("utility", "heal", "crit_chance"):
            # Basics return at most 0.25 s per 0.40 s, and 40% cooldown recovery is never reached here.
            most = 1.1 * (WINDOW[e["id"]] + 2 * (e["id"] == "battle_shout")) / (acts[e["id"]]["cd"] / 1.5)
            if max(e["up_boss"], e["up_pack"]) > most:
                bad.append(f"{e['id']}: uptime above the {most:.2f} its duration and cooldown allow")
    for tree in trees:
        mine = [e for e in effects if e["tree"] == tree]
        for stat, cap in list(CAPS.items())[1:]:  # bonus damage: check_shares
            rows = [e for e in mine if e["stat"] == stat and e["rmax"] > 0]
            if stat == "crit_chance":  # guaranteed crits last a few seconds a minute: counted by uptime
                total = sum(e["rmax"] * (1 if e["kind"] == "passive" else e["up_boss"]) for e in rows)
            else:  # damage reduction of short cooldown skills is outside the cap
                total = sum(e["rmax"] for e in rows if stat != "dr" or e["kind"] == "passive")
            if total > cap or (stat == "more_damage" and len(rows) > 1):
                bad.append(f"{tree}: {stat} adds up to {total:g}, the cap is {cap}")
    return bad


def check_ids(data):
    """Every talent named in the simulation's code must exist in a class file."""
    known = {e["id"] for c in CLASSES for t in ("actives", "effects") for e in data[c][t]}
    known |= {b["build"] for c in CLASSES for b in data[c]["builds"]} | VOCABULARY | STATS | set(HERO) | set(SETUP)
    known |= set(CLASSES) | {t for trees in CLASSES.values() for t in trees} | set(data["mage"]["actives"][0])
    bad = []
    for name in ("skill_data.py", "skill_fight.py"):
        for node in ast.walk(ast.parse((Path(__file__).parent / name).read_text())):
            word = node.value if isinstance(node, ast.Constant) and isinstance(node.value, str) else ""
            if re.fullmatch("[a-z]+(_[a-z]+)*", word) and word not in known:
                bad.append(f"{name} line {node.lineno}: '{word}' is in no class file")
    return bad


def check_shares(cls, data, trees):
    """Bonus damage of a tree, with bonuses for one skill counted by the share of damage they touch, level 60."""
    bad, share, touched, back = [], {}, {}, {}
    builds = [b for b in data[cls]["builds"] if b["level"] == 60]
    for b in builds:
        for n in (1, 5):
            f = Fight(data, b, n=n).run()
            for k, v in f.dealt.items():
                share[k] = max(share.get(k, 0), v / f.total)
            for k, v in f.touched.items():
                touched.setdefault((k, n), []).append(v / f.total)
            back[b["build"]] = max(back.get(b["build"], 0), f.refunded / f.t)
    effects = data[cls]["effects"]
    for tree in trees:
        total = 0
        for e in effects:
            if e["tree"] == tree and e["stat"] == "inc_damage":
                total += e["rmax"] * (max(e["up_boss"], e["up_pack"]) if e["id"] in ONE_SKILL else 1)
            elif e["tree"] == tree and e["stat"].startswith("inc_skill"):
                total += e["rmax"] * share.get(e["stat"].partition(":")[2], 0)
        if total > CAPS["inc_damage"]:
            bad.append(f"{tree}: bonus damage adds up to {total:.0f}, the cap is {CAPS['inc_damage']}")
    for (k, n), v in touched.items():
        row = next(e for e in effects if e["id"] == k)["up_boss" if n == 1 else "up_pack"]
        if abs(sum(v) / len(v) - row) > 0.04:
            bad.append(f"{k}: its row says it touches {row:.0%} of the damage, the simulation {sum(v) / len(v):.0%}")
    for name, v in back.items():
        if v > CAPS["cdr"] / 100:
            bad.append(f"{name}: Answering Thunder returns {v:.2f} s a second, the cap is {CAPS['cdr'] / 100}")
    return bad


def check_build(b, acts, where, trees):
    bad, points = [], b["points"]
    unknown = [k for k in list(points) + b["bar"] if k not in where]
    if unknown or b["setup"] not in SETUP or SETUP[b["setup"]][0] != b["class"]:
        return [f"unknown id or weapon {unknown or b['setup']}"]
    if sum(points.values()) != b["level"] - 1:
        bad.append(f"{sum(points.values())} points, expected {b['level'] - 1}")
    for k, n in points.items():
        tree, tier = where[k]
        top = 3 if k not in acts else 1 if tier == 5 else 5
        below = sum(v for j, v in points.items() if where[j][0] == tree and where[j][1] < tier)
        if tree == "core" or not 1 <= n <= top:
            bad.append(f"{k} cannot have {n} points")
        if below < 5 * (tier - 1):  # enough points in lower tiers also means a legal order exists
            bad.append(f"{k} is tier {tier:g} with {below} points in the tiers below")
        if tier == 5 and b["level"] < 30:
            bad.append(f"{k} needs level 30")
    if len(b["bar"]) > 5 or len(set(b["bar"])) != len(b["bar"]):
        bad.append("bar has more than five skills or a double")
    for k in b["bar"]:
        tree, tag = acts[k]["tree"], acts[k]["tag"]
        need = {"hunter": "bow", "rogue": "skeans"}.get(tree)
        need = "axe_targe" if tag.endswith("shield") else "sparth" if tag.endswith("twohand") else need
        if need and need != b["setup"]:
            bad.append(f"{k} needs {need}")
        if tree != "core" and k not in points:
            bad.append(f"{k} is on the bar but not learned")
    return bad


# --- Report -------------------------------------------------------------------------------------
class Report:
    def __init__(self, data):
        self.data, self.lines, self.verdicts = data, [], []
        self.builds = [b for c in CLASSES for b in data[c]["builds"]]

    def table(self, title, head, rows, note=""):
        self.lines += [f"### {title}", ""] + ([note, ""] if note else [])
        self.lines += ["| " + " | ".join(r) + " |" for r in [head, ["---"] * len(head)] + rows] + [""]

    def verdict(self, target, met, value, full=""):
        self.verdicts.append([target, "met" if met else "**missed**", value, full])

    def at(self, level):
        return [b for b in self.builds if b["level"] == level]

    def relative(self, level, **kw):
        """Damage per second of each build and class, in % of the mean of the three class means."""
        dps = {b["build"]: Fight(self.data, b, **kw).run().dps for b in self.at(level)}
        mean = {c: [dps[b["build"]] for b in self.at(level) if b["class"] == c] for c in CLASSES}
        mean = {c: sum(v) / len(v) for c, v in mean.items()}
        unit = sum(mean.values()) / 3 / 100
        return {k: v / unit for k, v in dps.items()}, {k: v / unit for k, v in mean.items()}

    def gear_rolls(self):
        """What the damage suffixes of spec 0005 are worth to a whole rotation, and a full set of either kind."""
        rows = []
        for level in (15, 30, 60):
            speed, attribute, chance, more = (best_roll(m, level) for m in ("attack_speed_pct", "strength", "crit_chance", "crit_damage"))
            gloves = best_roll("attack_speed_pct", level, 5)
            builds = [build_at(self.data, cls, name, level) for name, cls in self.names()]
            for n in (1, 5):
                def damage(b, plain=False, **more_of):
                    f = Fight(self.data, b, n=n)
                    if plain:
                        f.gear |= {"crit_chance": RULES["offence"]["crit_chance_base_pct"], "crit_damage": RULES["offence"]["crit_damage_base_pct"] - 100}
                    f.inc += more_of.pop("attribute", 0) * RULES["attributes"]["damage_pct_per_main_attribute"]
                    for stat, value in more_of.items():
                        f.gear[stat] += value
                    return f.run().dps

                one, sets = [[], [], [], [], []], []
                for b in builds:
                    now, sharp = damage(b), damage(b, crit_chance=chance)
                    gains = (damage(b, speed=speed) / now, damage(b, attribute=attribute) / now, sharp / now,
                             damage(b, crit_damage=more) / now, damage(b, crit_chance=chance, crit_damage=more) / sharp)
                    for seen, gain in zip(one, gains):
                        seen.append(100 * (gain - 1))
                    crit = damage(b, True, crit_chance=3 * chance, crit_damage=3 * more)
                    sets.append((crit / damage(b, True, speed=speed + gloves, attribute=4 * attribute), b["class"], crit))
                worth, ratio = [sum(x) / len(x) for x in one], [x[0] for x in sets]
                mean, what = sum(ratio) / len(ratio), "boss" if n == 1 else "pack"
                rows.append([str(level), what] + [f"+{x:.1f}%" for x in worth] + [f"{mean:.2f} ({min(ratio):.2f} to {max(ratio):.2f})"])
                low = min(worth[:4]) / max(worth[:4])
                self.verdict(f"Damage rolls on a weapon, level {level}, {what}: the least is worth a third of the best (#323)",
                             low >= 1 / 3, f"{low:.2f} of it")
                self.verdict(f"Full crit set ÷ full speed and attribute set, level {level}, {what}: 0.9 to 1.1 (#323)",
                             0.9 <= mean <= 1.1, f"{mean:.2f}")
                if level == 60:
                    of = {c: sum(x for _, cls, x in sets if cls == c) / sum(cls == c for _, cls, _ in sets) for c in CLASSES}
                    of = {c: 300 * x / sum(of.values()) for c, x in of.items()}
                    limit, (cls, worst) = 10 if n == 1 else 15, max(of.items(), key=lambda kv: abs(kv[1] - 100))
                    self.verdict(f"All in a full crit set, level 60, {what}: classes within ±{limit}%",
                                 abs(worst - 100) <= limit, f"{cls} {worst:.0f}")
        self.table("What damage rolls on gear are worth", ["Level", "Fight", "Attack speed", "Main attribute", "Crit chance",
                   "Crit damage", "Crit damage, after one crit chance roll", "Full crit set ÷ full speed and attribute set"], rows,
                   "The first five: more damage from the best roll of spec 0005 on a weapon, for the average hero's gear, mean of "
                   "the twelve builds over a whole rotation. Speed adds less than its number, because cooldowns don't get shorter. The "
                   "sets put six best rolls on weapon, amulet, head and gloves of a hero with no other crit: 3 crit chance and 3 crit "
                   "damage, or 2 attack speed and 4 main attribute. Mean, lowest and highest build.")

    def damage(self):
        out, index = {}, []
        for n, title, limit in ((1, "Boss damage per second", 10), (5, "Pack damage per second", 15)):
            runs = {lv: self.relative(lv, n=n) for lv in LEVELS}
            full = {lv: self.relative(lv, n=n, **FULL) for lv in LEVELS}
            great = self.relative(60, n=n, gear="great")
            rows = [[f"**{c.capitalize()}**", "mean"] + [f"**{runs[lv][1][c]:.0f}**" for lv in LEVELS] +
                    [f"**{x[1][c]:.0f}**" for x in (great, full[60])] for c in CLASSES]
            rows += [[b["build"], LEADS[b["build"]]] + [f"{runs[lv][0][b['build']]:.0f}" if b["build"] in runs[lv][0]
                      else "" for lv in LEVELS] + [f"{x[0][b['build']]:.0f}" for x in (great, full[60])]
                     for b in self.at(60)]
            self.table(f"{title}, 100 = mean of the three classes",
                       ["Build", "Tree"] + [f"Level {lv}" for lv in LEVELS] + ["60, great gear", "60, Mage "
                       "gear not halved"], rows, ("One target that takes every damage type in full, 120 s" if n == 1 else
                       "Five enemies that never die, 120 s") + ", average gear.")
            for lv in LEVELS:
                worst = [max(x[lv][1].items(), key=lambda kv: abs(kv[1] - 100)) for x in (runs, full)]
                self.verdict(f"{title}, level {lv}: classes within ±{limit}%", abs(worst[0][1] - 100) <= limit,
                             f"{worst[0][0]} {worst[0][1]:.0f}", f"{worst[1][0]} {worst[1][1]:.0f}" +
                             ("" if abs(worst[1][1] - 100) <= limit else ", **missed**"))
            index += [[c.capitalize(), "boss" if n == 1 else "pack"] + [f"{full[lv][1][c]:.0f} / **{runs[lv][1][c]:.0f}**"
                      for lv in LEVELS] for c in CLASSES]
            out[n] = runs
        self.index = index
        for lv in LEVELS:
            low = (9, "")
            for cls in CLASSES:
                single = [b["build"] for b in self.at(lv) if b["class"] == cls and "+" not in LEADS[b["build"]]]
                best = [max(out[n][lv][0][k] for k in single) for n in (1, 5)]
                low = min([low] + [(max(out[n][lv][0][k] / t for n, t in zip((1, 5), best)), LEADS[k]) for k in single])
            self.verdict(f"Weakest tree on its better test, level {lv}: at least 85% of the strongest", low[0] >= 0.85,
                         f"{low[1]} {low[0]:.0%}")
        ratios = []
        for n in (1, 5):
            for cls in CLASSES:
                mine = [b["build"] for b in self.at(60) if b["class"] == cls]
                two = next(k for k in mine if "+" in LEADS[k])
                one = [out[n][60][0][k] for k in mine if LEADS[k] in LEADS[two].split(" + ")]
                ratios.append([two, "boss" if n == 1 else "pack", f"{out[n][60][0][two]:.0f}",
                               f"{sum(one) / 2:.0f}", f"{out[n][60][0][two] / (sum(one) / 2) - 1:+.0%}"])
        self.table("Two half trees against one tree, level 60", ["Split build", "Fight", "Split", "Mean of the two "
                   "builds that lead with its trees", "Difference"], ratios)
        worst = max(ratios, key=lambda r: abs(float(r[4][:-1])))
        self.verdict("Split build against one tree, level 60: within 15%", abs(float(worst[4][:-1])) <= 15,
                     f"{worst[0]}, {worst[1]} {worst[4]}")

    def ratio(self):
        """Rotation over basic attacks, the number #149 calls `skill`."""
        budget, own, rows = {}, {}, []
        for name, cls in self.names():
            for lv in HERO_LEVELS:
                b = build_at(self.data, cls, name, lv)
                if not b:
                    continue
                full = Fight(self.data, b).run().dps
                bare = dict(b, setup=REFERENCE[cls], bar=[], points={})
                off = {"no_momentum": 1, "aim": 0}.items()
                budget[name, lv] = full / Fight(self.data, bare, opts=off).run().dps
                own[name, lv] = full / Fight(self.data, dict(b, bar=[])).run().dps

        def mean(table, cls, lv):
            values = [table[k, lv] for k, c in self.names() if c == cls and (k, lv) in table]
            return sum(values) / len(values)

        self.mean_ratio = {lv: sum(mean(budget, c, lv) for c in CLASSES) / 3 for lv in HERO_LEVELS}
        for cls in CLASSES:
            rows.append([f"**{cls.capitalize()}**"] + [f"**{mean(budget, cls, lv):.2f}** / {mean(own, cls, lv):.2f}"
                                                       for lv in HERO_LEVELS])
        rows += [["All three classes"] + [f"**{self.mean_ratio[lv]:.2f}**" for lv in HERO_LEVELS]]
        rows += [["#149 `skill`"] + [f"{x:.2f}" for x in HERO["skill"]]]
        rows += [["Difference"] + [f"{self.mean_ratio[lv] / x - 1:+.0%}" for lv, x in zip(HERO_LEVELS, HERO["skill"])]]
        rows += [[name] + [f"{budget[name, lv]:.2f} / {own[name, lv]:.2f}" if (name, lv) in own else ""
                            for lv in HERO_LEVELS]
                 for name, _ in self.names()]
        self.table("Rotation against basic attacks, one target", ["Build"] + [f"Level {lv}" for lv in HERO_LEVELS], rows,
                   "First number: full rotation ÷ #149's basic attack (the class's two-handed weapon, same level, gear "
                   "and attributes, no tree, no Momentum or Steady Aim). Everything a class adds is in the upper half. "
                   "Second number: the same rotation ÷ basics of the same hero with an empty bar, passives, Momentum "
                   "and Steady Aim in both halves. Levels 15 and 45 use builds made from the written ones.")
        for lv, goal in zip(HERO_LEVELS, HERO["skill"]):
            worst = max(CLASSES, key=lambda c: abs(mean(budget, c, lv) / goal - 1))
            self.verdict(f"Rotation ÷ basic attack, level {lv}: {goal} ±15% (#149)",
                         round(abs(mean(budget, worst, lv) / goal - 1), 2) <= 0.15,
                         f"mean {self.mean_ratio[lv]:.2f}; {worst} {mean(budget, worst, lv):.2f}")

    def names(self):
        return [(b["build"], b["class"]) for b in self.at(60)]

    def kills(self):
        rows, times = [], []
        for setup, (cls, *_rest) in SETUP.items():
            core = data_core(self.data, cls)
            b = {"build": "", "setup": setup, "level": 1, "class": cls, "bar": [core], "points": {}}
            solo = [Fight(self.data, dict(b, bar=bar), n=1, life=80).run().done for bar in ([core], [])]
            times += solo[:1]
            rows.append([setup, core, f"{solo[0]:.1f}", f"{solo[1]:.1f}",
                         f"{Fight(self.data, b, n=5, life=80).run().done:.1f}"])
        self.table("Level 1, starting weapon, seconds to kill", ["Weapon", "Core skill", "One mob, core and basics",
                   "One mob, basics alone", "Pack of 5"], rows, "Average damage, so a kill can take part of a hit.")
        self.verdict("Level 1 mob, core and basics: 2.5 to 4 s", 2.45 <= min(times) and max(times) <= 4.05,
                     f"{min(times):.1f} to {max(times):.1f} s")
        rows, seen, full = [], {act: [] for act in BANDS}, {act: [] for act in BANDS}
        for name, cls in self.names():
            row = [name]
            for lv, act in ACTS.items():
                b, life = build_at(self.data, cls, name, lv), mob_life(lv)
                t = [life / Fight(self.data, b).run().dps, Fight(self.data, b, n=1, life=life).run().done,
                     Fight(self.data, b, n=5, life=life).run().done,
                     Fight(self.data, b, n=1, life=life * BOSS_LIFE, boss=True, foe="boss").run().done]
                seen[act].append(t)
                full[act].append([life / Fight(self.data, b, **FULL).run().dps, 0, 0, Fight(
                    self.data, b, n=1, life=life * BOSS_LIFE, boss=True, foe="boss", **FULL).run().done])
                row.append(f"{t[0]:.1f} / {t[1]:.1f} / {t[2]:.1f} / {t[3]:.0f}")
            b = build_at(self.data, cls, name, 60)
            t = [Fight(self.data, b, "great", n, mob_life(60)).run().done for n in (1, 5)]
            t += [Fight(self.data, b, "great", 1, mob_life(60) * BOSS_LIFE, boss=True, foe="boss").run().done]
            rows.append(row + [f"{t[0]:.1f} / {t[1]:.1f} / {t[2]:.0f}"])
        band = [f"{a:g} to {b:g} / / / {c} to {d}" for a, b, c, d in BANDS.values()]
        mean = [" / ".join(f"{sum(t[i] for t in seen[a]) / len(seen[a]):.{0 if i == 3 else 1}f}" for i in range(4))
                for a in BANDS]
        rows += [["**Mean**"] + [f"**{x}**" for x in mean] + [""], ["#149 band"] + band + [""]]
        fixed = []
        for act, (low, high, first, last) in BANDS.items():
            run, boss = ([t[i] for t in full[act]] for i in (0, 3))
            fixed.append(f"{sum(run) / len(run):.1f} / / / {sum(boss) / len(boss):.0f}; inside: "
                         f"{self.inside(run, low, high)} and {self.inside(boss, first, last)} of {len(run)}")
        rows += [["Mean with Mage gear not halved"] + fixed + [""]]
        self.table("Seconds to kill, #149's mob life: normal mob in a running rotation / normal mob fresh / pack of 5 "
                   "fresh / boss", ["Build"] + [f"Act {a}, level {lv}" for lv, a in ACTS.items()] +
                   ["60, great gear: mob / pack / boss"], rows, "Running: life ÷ damage per second, the way #149's quick "
                   "column counts. Fresh: every skill ready, standing next to a tight pack, capstones saved. The boss "
                   "takes 85% of every damage type.")
        for act, (low, high, first, last) in BANDS.items():
            for i, what, a, b in ((0, "normal mob", low, high), (3, "boss", first, last)):
                said, met = [], []
                for v in ([t[i] for t in seen[act]], [t[i] for t in full[act]]):
                    met.append(self.inside(v, a, b) == len(v))
                    said.append(f"{min(v):.{0 if i else 1}f} to {max(v):.{0 if i else 1}f} s, {self.inside(v, a, b)} of "
                                f"{len(v)} builds inside")
                self.verdict(f"Act {act} {what}: {a:g} to {b:g} s (#149)", met[0], said[0],
                             said[1] + ("" if met[1] else ", **missed**"))
        packs = [(Fight(self.data, b, n=5, life=mob_life(10)).run().done, b["build"]) for b in self.at(10)]
        self.verdict("Pack of 5, level 10: 5 to 15 s", min(packs)[0] >= 5 and max(packs)[0] <= 15,
                     f"{min(packs)[1]} {min(packs)[0]:.1f} s, {max(packs)[1]} {max(packs)[0]:.1f} s")

    @staticmethod
    def inside(values, low, high):
        return sum(low <= round(x, 1) <= high for x in values)

    def groups(self):
        """How often a build presses a damaging skill that hits at least two of a pack."""
        rows, slow = [], []
        for name, cls in self.names():
            row = [name]
            for lv in (30, 45, 60):
                f = Fight(self.data, build_at(self.data, cls, name, lv), n=5)
                f.run()
                hits = {k: n for k, n in f.presses.items() if k != "basic" and f.acts[k]["targets"] >= 1.5 and sum(f.amounts(k))}
                every = f.t / max(1, sum(hits.values()))
                slow += [f"{name} {lv}"] if every > 6 else []
                row.append(f"{every:.1f} s" + (f", {max(hits, key=hits.get)}" if hits else ""))
            rows.append(row)
        self.table("Group attacks: seconds between skills that hit two or more", ["Build", "Level 30", "Level 45 (act 4 "
                   "starts)", "Level 60"], rows, "Pack of five, 120 s, with the skill pressed most. #149 asks every build "
                   "for a group attack by act 4; the line drawn here is one at least every 6 s.")
        self.verdict("Group skill at least every 6 s, levels 30 to 60", not slow, ", ".join(slow) or "all builds")

    def life_in_sp(self):
        rows = []
        for setup, (cls, factor, *_rest) in SETUP.items():
            row = [setup, f"{WEAPON[setup][0] * factor:.1f}"]
            for lv in (1, 10, 20, 30, 45, 60):
                b = {"build": "", "setup": setup, "level": lv, "class": cls, "bar": [], "points": {}}
                f = Fight(self.data, b)
                row.append(f"{100 * mob_life(lv) / f.sp / (1 + f.inc / 100):.0f}%")
            rows.append(row)
        self.table("What a normal mob's life is worth in skill damage", ["Weapon", "SP, level 1"] +
                   [f"Level {lv}" for lv in (1, 10, 20, 30, 45, 60)], rows, "Life ÷ (Skill Power × the average hero's "
                   "attribute and spell damage bonus), before crit. Compare it with the % SP in a card or combo.")

    def survival(self):
        rows, hits = [], {}
        mix = {"": "Physical", "4": f"{ELEMENTAL['4']:.0%} elemental"}
        cases = [("average", "", FRONT), ("average", "4", FRONT), ("average", "", 1), ("average", "4", 1),
                 ("great", "", FRONT), ("great", "4", FRONT)]
        for b in self.at(60):
            row = [b["build"], b["setup"]]
            for case in cases:
                bare, _, total, heal = (x for tree in (False, True) for x in self.lasts(b, 60, *case[:2], tree, case[2]))
                hits.setdefault(case, {})[b["build"]] = (bare, total)
                row += [f"{bare:.0f} / {total:.0f}"]
            rows.append(row + [f"{heal:.0f}%"])
        self.table("Chaser hits survived, level 60: gear alone / with its tree and bar", ["Build", "Weapon"] + [
                   f"{quality.capitalize()} gear, {mix[act]}, {front:.0%} from the front" for quality, act, front in cases]
                   + ["Life healed in 20 s"], rows, f"A pack puts about {FRONT:.0%} of its hits on the targe's side (an "
                   "assumption); a doorway puts all of them there. Only Block cares.")
        shield = {b["build"] for b in self.at(60) if b["setup"] == "axe_targe"}
        for quality, gear, tank in (("average", 1.4, 2.0), ("great", 1.6, 2.3)):
            for what, limit, i, out in (("gear alone, off-hands included", gear, 0, set()),
                                        ("with tree and bar, no targe", gear, 1, shield),
                                        ("with tree and bar, targe builds too", tank, 1, set())):
                if quality == "average" and not i:
                    continue  # targe() checks it in every act
                found = []
                for act in mix:
                    v = {k: x[i] for k, x in hits[quality, act, FRONT].items() if k not in out}
                    low, high = min(v, key=v.get), max(v, key=v.get)
                    found.append((v[high] / v[low], f"{high} {v[high]:.0f}, {low} {v[low]:.0f}, {mix[act]}"))
                gap, said = max(found)
                self.verdict(f"Hits survived, {quality} gear, {what}: within {limit:g} times", gap <= limit,
                             f"{gap:.2f} ({said}); {min(found)[0]:.2f} on the other mix")

    def targe(self):
        """What narrows the gap between a targe hero and the weakest build, one change at a time."""
        def gap(builds, *case, **change):
            v = [self.lasts(b, *case, **change)[0] for b in builds]
            return max(v) / min(v)

        level_60 = self.at(60)
        cases = [("average", "", FRONT), ("average", "4", FRONT), ("average", "", 1), ("great", "", FRONT)]
        now, before = "Block, no Armor (decided)", "With its old Armor"
        options = {now: {}, before: {"targe": 1}, "Half of its old Armor": {"targe": 0.5},
                   "A blocked hit loses 50%, not 70%": {"kept": 0.5}, "Hold the Line up half as often": {"line": 0.5},
                   "Its old Armor and no Block at all": {"targe": 1, "no_block": True}}
        rows = [[name] + [" / ".join(f"{gap(level_60, 60, q, act, tree, front, **change):.2f}" for tree in (False, True))
                          for q, act, front in cases] for name, change in options.items()]
        self.table("What narrows the targe's lead: safest build ÷ weakest, level 60, gear alone / with tree and bar",
                   ["Change to the targe"] + [f"{q.capitalize()} gear, {'act 4 mix' if act else 'Physical'}, {front:.0%} "
                   "front" for q, act, front in cases], rows, "Goals: 1.4 / 2.0 in average gear, 1.6 / 2.3 in great gear.")

        rows, kits = [], list({b["setup"]: b for b in level_60}.values())
        two = (now, before)
        for name in two:
            for mix in ("own", "Physical"):
                row = [f"{name}, {'the act' + chr(39) + 's mix' if mix == 'own' else 'Physical only'}"]
                for level, act in ACTS.items():
                    points = 21 + round((level - 1) / 12)  # one band about every twelve levels
                    case = (level, "average", act if mix == "own" else "", False)
                    v = {b["setup"]: self.lasts(b, *case, points=points, **options[name])[0] for b in kits}
                    row.append(f"{v['axe_targe']:.1f}, {v['sparth']:.1f}, {min(v.values()):.1f}: "
                               f"{max(v.values()) / min(v.values()):.2f}")
                rows.append(row)
        self.table("The same by act, average gear alone: hits survived by targe, Sparth and the weakest kit, then safest ÷ "
                   "weakest", ["Change to the targe"] + [f"Act {a}, level {lv}" for lv, a in ACTS.items()], rows,
                   f"{FRONT:.0%} of the hits from the front. #149's limit of 1.4 is for the act's own mix, first row of each pair.")
        spread = [float(cell.split(": ")[1]) for cell in rows[0][1:]]
        self.verdict("Hits survived, average gear alone, off-hands included, middle of every act: within 1.4 times (#149)",
                     max(spread) <= 1.4, ", ".join(f"{x:.2f}" for x in spread) + " in acts 1 to 4")

        shares = (0.33, 0.5, 0.6, 0.7, 1)
        rows = [[name] + [" / ".join(f"{gap(level_60, 60, 'average', '', tree, front, **options[name]):.2f}"
                                     for tree in (False, True)) for front in shares] for name in two]
        self.table("How much rests on the front share: average gear, Physical, level 60, gear alone / with tree and bar",
                   ["Change to the targe"] + [f"{x:.0%} front" for x in shares], rows)

    def lasts(self, b, level, quality, act, tree, front=FRONT, **change):
        """Chaser hits until dead, and the life healed in 20 s in %."""
        taken, life, barrier, heal = self.toughness(b, level, quality, act, tree, front, **change)
        return (life * (1 + heal / 100) + barrier) / taken, heal

    def defences(self, b, level, quality, act, tree, front=FRONT, targe=0, kept=KEPT, line=1, no_block=False,
                  points=BLOCK_POINTS):
        """Everything the hero sets against a hit, in reference hits; heal is the life healed in 20 s in %.
        act: its share of elemental hits, "" for Physical only. front: share of the hits that Block can stop.
        targe, kept, line, no_block, points: the changes targe() tries."""
        kind, factor = OWN[b["setup"]]
        if quality == "great":
            factor = GREAT_OFFHAND.get(b["setup"], 1)
        if b["setup"] == "axe_targe":
            factor = 1 + (factor - 1) * targe
        element, resistance = ELEMENTAL.get(act, 0), expected("resistance", level)
        if quality == "average":
            rating = expected(kind, level) * factor * (1 + 0.0025 * expected("attribute", level))
            life = 10 * (1 + expected("stamina", level) / 100)
        else:
            rating = GREAT[kind] * factor * (1 + POINT["defence"] * 59 / 100)
            life, resistance = 10 * (1 + 1.5 * expected("stamina", level) / 100), min(75, 1.5 * resistance)
        cut, heal, block = 1.0, 0.0, 0.9 * points / (points + 60) if b["setup"] == "axe_targe" else 0
        blocked, sure, dodge_up, barrier_up, per_block = block, 0.0, 0.0, 0.0, 0.0
        f = Fight(self.data, b)
        for e in f.effects if tree else ():
            if not f.active(e):
                continue
            v, up = f.passive(e["id"], e["stat"]), e["up_pack"]
            if e["stat"] == "dr":
                cut *= 1 - v * up / 100
            elif e["stat"] == "dodge_pct":
                dodge_up += v * up / 100
            elif e["stat"] == "barrier_pct":
                barrier_up += v / 100
            elif e["stat"] == "block":
                if e["id"] == "hold_the_line":
                    blocked += (1 - block) * up * line
                else:
                    sure += (1 - block) * up
            elif e["stat"] == "regen":
                heal += v * up * 20
            elif e["id"] == "paid_in_iron":
                per_block = v
            elif e["id"] == "red_wages":
                heal += v * up * 20 / 0.85
            elif e["stat"] == "heal":
                heal += v  # one cast in the 20 s
        blocked = 0 if no_block else blocked * front + sure
        barrier = min(life, rating * (1 + barrier_up)) if kind == "barrier" else 0
        dodge = rating * (1 + dodge_up) if kind == "dodge" else 0
        return {"armor": rating if kind == "armor" else 0, "dodge": 0.9 * dodge / (dodge + 6.5), "blocked": blocked,
                "kept": kept, "cut": cut, "resisted": resistance / 100, "element": element, "life": life,
                "barrier": barrier, "heal": heal, "per_block": per_block}

    def toughness(self, b, level, *case, **change):
        """What one chaser hit takes, life and Barrier, all in reference hits, and the life healed in 20 s in %."""
        d, chaser = self.defences(b, level, *case, **change), 1 + HIT_SLOPE * (level - 1)
        taken = 0
        for share, blocked in ((d["blocked"], True), (1 - d["blocked"], False)):
            for part, elemental in ((1 - d["element"], False), (d["element"], True)):
                taken += share * part * self.through(d, chaser, blocked, elemental)
        heal = d["heal"] + d["per_block"] * 20 * d["blocked"]  # one hit a second for 20 s
        return taken * (1 - d["dodge"]), d["life"], d["barrier"], heal

    @staticmethod
    def through(d, hit, blocked, elemental):
        """What is left of one hit that was not dodged. Armor comes after Block, so K follows the smaller hit."""
        hit *= d["kept"] if blocked else 1
        rest = 1 - d["resisted"] if elemental else 1 - 0.9 * d["armor"] / (d["armor"] + 5 * hit)
        return hit * rest * d["cut"]

    def stand(self):
        """Both halves of the fight together: the pack dies as the build kills it and hits back until then."""
        rows, wins, sizes = [], 0, {act: [] for act in BANDS}
        for name, cls in self.names():
            row = [name]
            for level, act in ACTS.items():
                b, n = build_at(self.data, cls, name, level), ATTACKERS[act]
                usual = {int(n), int(n + 0.5)}  # half an attacker is there every other fight
                left = sum(self.life_left(b, level, act, count) for count in usual) / len(usual)
                deadly = next((c for c in range(int(n), 13) if self.life_left(b, level, act, c) <= 0), 13)
                wins += left > 0
                sizes[act].append(deadly)
                row.append(f"{left:.0%}, {deadly if deadly < 13 else 'over 12'}")
            rows.append(row)
        self.table("Fighting without moving: life left after the usual pack, and the pack size that kills", ["Build"] +
                   [f"Act {a}, level {lv}, usual {ATTACKERS[a]:g}" for lv, a in ACTS.items()], rows, "Chasers in reach "
                   f"from the start, each swinging every {SWING:g} s until it dies. Average gear, tree and bar, the act's "
                   "elemental share. No walking and no class dodge. "
                   f"{FRONT:.0%} of the hits come from the front. Averages, no dice.")
        self.verdict("Fighting the usual pack without moving loses (#149, risk 9)", wins == 0, f"{wins} of "
                     f"{4 * len(rows)} cases win; it takes {min(sizes['1'])} to {max(sizes['1'])} chasers in act 1, "
                     f"{min(sizes['4'])} to {max(sizes['4'])} in act 4")

    def life_left(self, b, level, act, count):
        """Share of life left when the last of the pack dies, 0 or less if the hero dies first."""
        taken, life, barrier, heal = self.toughness(b, level, "average", act, True)
        f = Fight(self.data, b, n=count, life=mob_life(level)).run()
        now, lost, back = 0.0, -barrier, life * (regen_at(level) + on_hit_at(level, f) + heal / 2000)
        for died in sorted(x.died for x in f.targets):  # between two deaths the damage a second is steady
            lost = max(lost, lost + (died - now) * (count * taken / SWING - (back if lost > 0 else 0)))
            if lost >= life:
                return 0
            now, count = died, count - 1
        return min(1, 1 - lost / life)

    def hard(self):
        """#149's harder pack against every build: standing in it, and moving with each attack hitting few."""
        goals, rows, seen = RULES["targets"], [], {}
        low = goals["hard_pack_moving_win_pct_min_by_mobs_hit"]
        cases = {"stands": {}, "moves, 3": {"moves": True, "at_most": 3}, "moves, 2": {"moves": True, "at_most": 2},
                 "clumsy, 3": {"moves": True, "at_most": 3, "clumsy": True}}
        for name, cls in self.names():
            row = [name]
            for level, act in ACTS.items():
                b, cell = build_at(self.data, cls, name, level), []
                for case, how in cases.items():
                    won, left = self.hard_fight(b, level, act, **how)
                    seen.setdefault(case, []).append((won, f"{name} act {act}"))
                    cell.append(f"{won:.0f}%" + (f" ({left:.0f}%)" if case == "moves, 3" else ""))
                row.append(" / ".join(cell))
            rows.append(row)
        moving = HARD_PACK["moving_hero"]
        self.table("The harder pack: fights won standing still / moving, 3 hit at most (life left) / moving, 2 at most / "
                   "clumsy, 3 at most", ["Build"] + [f"Act {a}, level {lv}, {HARD_PACK['acts'][a]['attackers']} attackers"
                   for lv, a in ACTS.items()], rows, f"#149's `hard_pack`, two of them bruisers with "
                   f"{100 * HARD_PACK['bruiser_life_multiplier'] - 100:.0f}% more life, {TRIALS} fights a cell. "
                   "Standing, a skill hits as many as its table says. The moving hero is #149's: attacks "
                   f"{moving['attacking_time_pct']:.0f}% of the time, avoids {moving['slams_avoided_pct']:.0f}% of slams "
                   f"(clumsy {moving['clumsy_slams_avoided_pct']:.0f}%) and "
                   f"{moving['swings_avoided_pct']['warrior']:.0f}% (Warrior) or {moving['swings_avoided_pct']['mage']:.0f}% of "
                   "other swings. Life left counts a loss as 0. "
                   "#149 lets every attack hit three; here three is the most, and a shot still hits one.")
        for case, what, limit in (("moves, 3", "won while moving, 3 hit at most", low["3"]),
                                  ("moves, 2", "won while moving, 2 hit at most", low["2"]),
                                  ("clumsy, 3", "won while clumsy, 3 hit at most", goals["hard_pack_clumsy_win_pct_min"])):
            worst, missed = min(seen[case]), sum(won < limit for won, _ in seen[case])
            self.verdict(f"Harder pack {what}: at least {limit:g}% (#149)", not missed,
                         f"{worst[1]} {worst[0]:.0f}%; {missed} of {len(seen[case])} cases below")
        limit = goals["hard_pack_standing_win_pct_max"]
        worst, missed = max(seen["stands"]), sum(won > limit for won, _ in seen["stands"])
        self.verdict(f"Harder pack won standing still: {limit:g}% at most (#149)", not missed,
                     f"{worst[1]} {worst[0]:.0f}%; {missed} of {len(seen['stands'])} cases above")

    def hard_rests(self):
        """What the harder-pack results depend on, one change at a time."""
        rows, goal = [], RULES["targets"]["hard_pack_moving_win_pct_min_by_mobs_hit"]["3"]
        for name, change in (("As above", {}), ("Avoids 10 points fewer swings", {"swings": -0.1}),
                             ("Avoids 10 points more swings", {"swings": 0.1}),
                             ("A Frozen mob does not swing", {"ice": True}),
                             ("Capstones still on cooldown", {"capstone": False})):
            low = {cls: [] for cls in CLASSES}
            for build, cls in self.names():
                for level, act in ACTS.items():
                    b = build_at(self.data, cls, build, level)
                    low[cls].append((self.hard_fight(b, level, act, True, 3, **change)[0], f"{build} act {act}"))
            rows.append([name] + [f"{sum(won < goal for won, _ in v)} of {len(v)}, {min(v)[1]} {min(v)[0]:.0f}%"
                                  for v in low.values()])
        self.table(f"What the moving result rests on: cases under {goal:g}%, and the lowest", ["Change"] +
                   [c.capitalize() for c in CLASSES], rows, "Moving, 3 hit at most. Frozen seconds are taken off the end of "
                   "a mob's life, so the last row flatters Frost a little.")
        rows = []
        for name, change in (("Block, no Armor (decided)", {}), ("With its old Armor", {"targe": 1})):
            for front in (1 / 3, FRONT, 1):
                won = [self.hard_fight(build_at(self.data, "warrior", build, level), level, act, front=front, **change)[0]
                       for build in ("Gatekeeper", "Shield and Drum") for level, act in ACTS.items()]
                rows.append([f"{name}, {front:.0%} front"] + [" / ".join(f"{x:.0f}%" for x in v) for v in (won[:4], won[4:])])
        self.table("Standing in the harder pack behind a targe: fights won in acts 1 / 2 / 3 / 4", ["Case", "Gatekeeper",
                   "Shield and Drum"], rows, f"{FRONT:.0%} is the assumption used everywhere, 33% an even ring, 100% a "
                   "doorway.")

    def hard_fight(self, b, level, act, moves=False, at_most=None, clumsy=False, front=FRONT, swings=0, ice=False,
                   capstone=True, **change):
        """Share of fights won against the act's harder pack, and the average life left, both in %.
        swings: added to the share of swings avoided. ice: Frozen mobs lose their time. capstone: it is ready. change: see defences()."""
        pack, moving = HARD_PACK["acts"][act], HARD_PACK["moving_hero"]
        roles = ["chaser"] * (pack["attackers"] - pack["bruisers"]) + ["bruiser"] * pack["bruisers"]
        opts = {"at_most": at_most, "all_in": 1} | ({} if capstone else {"no_capstone": 1}) | ({"moving": moving["attacking_time_pct"] / 100} if moves else {})
        f = Fight(self.data, b, n=len(roles), life=mob_life(level), opts=opts.items())
        for x, role in zip(f.targets, roles):
            extra = HARD_PACK["bruiser_life_multiplier"] if role == "bruiser" else 1
            x.life = x.full = mob_life(level) * ROLES[role]["life"] * extra
            x.physical = ROLES[role]["physical_taken_pct"] / 100
        f.run()
        slams = moving["clumsy_slams_avoided_pct" if clumsy else "slams_avoided_pct"]
        avoided = {"chaser": moving["swings_avoided_pct"][b["class"]] / 100 + swings if moves else 0,
                   "bruiser": slams / 100 if moves else 0}
        d, dice = self.defences(b, level, "average", act, True, front, **change), random.Random(1)
        fighting = [(r, x.died - (x.ice - max(0, x.frozen - x.died) if ice else 0)) for r, x in zip(roles, f.targets)]
        d["on_hit"] = on_hit_at(level, f)
        life = [self.one_fight(d, level, fighting, avoided, dice) for _ in range(TRIALS)]
        return 100 * sum(x > 0 for x in life) / TRIALS, 100 * sum(life) / TRIALS

    def one_fight(self, d, level, pack, avoided, dice):
        """Share of life left after every swing of (role, time it dies) that was not avoided, 0 if the hero dies."""
        swings = []
        for role, died in pack:
            every, at = ROLES[role]["attack_interval"], dice.random() * ROLES[role]["attack_interval"]
            while at < died:
                swings.append((at, role))
                at += every
        life, barrier, now, meter = d["life"], d["barrier"], 0.0, dice.random()
        regen, hit_at, heals = regen_at(level), 0.0, []  # last time a swing landed; times of the heals a block gave
        for at, role in sorted(swings):
            calm = max(0.0, at - max(now, hit_at + UNHIT))
            life += d["life"] * ((at - now) * (regen + d["on_hit"] + d["heal"] / 2000) + calm * regen * (UNHIT_REGEN - 1))
            barrier += max(0.0, at - max(now, hit_at + REFILL_AFTER)) * d["barrier"] / REFILL
            life, barrier, now = min(d["life"], life), min(d["barrier"], barrier), at
            if dice.random() < avoided[role]:
                continue
            meter += d["dodge"] if role == "chaser" else 0  # #149's streak protection; slams ignore Dodge
            if meter >= 1:
                meter -= 1
                continue
            hit, blocks, hit_at = ROLES[role]["damage"] * (1 + HIT_SLOPE * (level - 1)), dice.random() < d["blocked"], at
            hurt = self.through(d, hit, blocks, dice.random() < d["element"])
            soaked = min(barrier, hurt)
            barrier, life = barrier - soaked, life - hurt + soaked
            if life <= 0:
                return 0
            if blocks and d["per_block"]:
                heals = [x for x in heals if at - x < 1]
                if len(heals) < 3:  # Paid in Iron: three a second at most
                    heals.append(at)
                    life = min(d["life"], life + d["life"] * d["per_block"] / 100)
        return life / d["life"]

    def foes(self):
        rows = []
        for b in self.at(60):
            base = Fight(self.data, b).run().dps
            row = [f"{Fight(self.data, b, foe=foe).run().dps / base:.0%}" for foe in ("armoured", "nimble", "resistant")]
            rows.append([b["build"]] + row + ["77%"])
        self.table("Damage left against special enemies, level 60, one target", ["Build", "Armoured",
                   "Nimble", "Resistant to the build's main element", "Veiled"], rows, "Veiled: 30% more to "
                   "chew through. No rotation leaves the 4 s gap that refills the barrier, so it is the same for "
                   "all while in reach.")

    def core_slot(self):
        rows = []
        for b in self.at(60):
            core = data_core(self.data, b["class"])
            if core in b["bar"]:
                continue
            base = [Fight(self.data, b, n=n).run().dps for n in (1, 5)]
            best = []
            for k in b["bar"]:
                other = dict(b, bar=[j for j in b["bar"] if j != k] + [core])
                best.append([Fight(self.data, other, n=n).run().dps / base[i] - 1 for i, n in enumerate((1, 5))] + [k])
            shout = next((x for x in best if x[2] == "battle_shout"), None)
            top = max(best)
            rows.append([b["build"], top[2], f"{top[0]:+.0%} / {top[1]:+.0%}",
                         f"{shout[0]:+.0%} / {shout[1]:+.0%}" if shout else ""])
        self.table("Level 60 bars without the core skill: what putting it back does", ["Build", "Slot that gains most on "
                   "a boss", "Boss / pack", "In place of Battle Shout, boss / pack"], rows)

    def sensitivity(self):
        cases = [("Skill recovery cancelled into the next skill", {"opts": {"cancel": 1}.items()}),
                 ("No Momentum", {"opts": {"no_momentum": 1}.items()}),
                 ("Steady Aim always full", {"opts": {"aim": 1.45}.items()}),
                 ("No Steady Aim", {"opts": {"aim": 0}.items()}),
                 ("Mage bursts (Shatter, Overload, Whin Fire) hit one enemy", {"opts": {"solo_burst": 1}.items()}),
                 ("Light weapons' skill time paid at their real basic damage", {"opts": {"light": 1}.items()}),
                 ("Warriors attack 85% of the time, others all", {"opts": {"walk": 0.85}.items()}),
                 ("Basics hit one enemy only", {"opts": {"solo_basic": 1}.items()}),
                 ("Mage spell damage on gear not halved (#155)", FULL),
                 ("Great gear", {"gear": "great"})]
        base = {n: self.relative(60, n=n)[1] for n in (1, 5)}
        rows = []
        for name, kw in cases:
            now = {n: self.relative(60, n=n, **kw)[1] for n in (1, 5)}
            moves = {n: {c: now[n][c] - base[n][c] for c in CLASSES} for n in (1, 5)}
            rows.append((max(abs(v) for m in moves.values() for v in m.values()), name, moves))
        rows.sort(key=lambda r: (-r[0], r[1]))
        self.table("What the results rest on: change in class index, level 60", ["Assumption changed", "Boss: Warrior / "
                   "Ranger / Mage", "Pack: Warrior / Ranger / Mage"],
                   [[name] + [" / ".join(f"{m[n][c]:+.0f}" for c in CLASSES) for n in (1, 5)] for _, name, m in rows],
                   "Largest first.")

    def basics(self):
        rows = []
        for setup, (_, factor, _, total, _) in SETUP.items():
            w = WEAPON[setup][0]
            rows.append([setup, f"{w}", f"{w * factor:.1f}", f"{w / total:.1f}", f"{1 / factor / total:.0%}"])
        self.table("Basic attacks, item level 1", ["Weapon", "Damage", "Skill Power", "Basic damage a second, one target",
                   "The same in SP a second"], rows)

    def text(self):
        self.damage(), self.gear_rolls(), self.ratio(), self.kills(), self.groups(), self.life_in_sp(), self.survival(), self.targe()
        self.stand(), self.hard(), self.hard_rests(), self.foes(), self.basics(), self.core_slot(), self.sensitivity()
        body, self.lines = self.lines, []
        self.table("Class index by level", ["Class", "Fight"] + [f"Level {lv}" for lv in LEVELS], self.index, "100 = mean "
                   "of the three classes, average gear. First with twice the spell damage on Mage gear, as it "
                   "was before #155, then in bold with the gear as it is, the case these trees are tuned for.")
        self.table("Targets", ["Target", "Result", "Worst case", "With Mage gear not halved"], self.verdicts)
        return "\n".join(self.lines + body).rstrip()


def cells(text, title):
    """The rows of the first table after a line that starts with `title`, by their first cell, emphasis removed."""
    rows, lines = {}, iter(text.split("\n"))
    for line in lines:
        if line.startswith(title):
            break
    for line in lines:
        if line.startswith("|"):
            row = [c.strip(" *") for c in line.strip("| ").split("|")]
            rows[row[0]] = row[1:]
        elif rows or line.startswith("#"):
            break
    return rows


def check_hand(prose, report):
    """The hand-written tables of balance.md that repeat numbers of the report."""
    bad = []

    def same(where, said, found):
        if said != found:
            bad.append(f"balance.md, {where}: the text says {said}, the report {found}")

    boss, pack = cells(report, "### Boss damage"), cells(report, "### Pack damage")
    ratio, hits = cells(report, "### Rotation against"), cells(report, "### Chaser hits survived")
    trees = [line for line in prose.split("\n") if re.match(r"\| (Warrior|Ranger|Mage) \| \w+ \(", line)]
    if len(trees) != 9:
        bad.append(f"balance.md: {len(trees)} rows of nine trees")
    for line in trees:
        _, tree, _, one, five, budget_said, lasted, *_ = (c.strip() for c in line.strip("| ").split("|"))
        name = next((k for k, v in LEADS.items() if v == tree.partition(" (")[0]), None)
        if not name:
            bad.append(f"balance.md, nine trees: no tree is called {tree}")
            continue
        for table, said in ((boss, one), (pack, five)):
            same(tree, said, f"{table[name][3]} ({table[name][6]})")
        same(tree, budget_said, ratio[name][HERO_LEVELS.index(60)].partition(" / ")[0])
        same(tree, lasted.partition(",")[0], hits[name][1].partition(" / ")[2])
        if "," in lasted:
            same(tree, "".join(re.findall(r"\d+", lasted.partition(",")[2])), hits[name][3].partition(" / ")[2])
    budgets = cells(prose, "**What is measured.**")
    for said, found in (("Warrior",) * 2, ("Ranger",) * 2, ("Mage",) * 2, ("Mean", "All three classes"),
                        ("#149", "#149 `skill`")):
        same(f"skill budget, {said}", budgets.get(said), [c.partition("** / ")[0] for c in ratio[found]])
    lead, causes = cells(report, "### What narrows"), cells(prose, "**What was wrong")
    for said, found in (("Nothing", "With its old Armor"), ("The targe's Armor", "Block, no Armor (decided)"),
                        ("All Block, by chance and by skill", "Its old Armor and no Block at all")):
        same(f"targe, {said}", causes.get(said), lead[found][0].split(" / "))
    return bad


def data_core(data, cls):
    return next(k for k, a in data[cls]["acts"].items() if a["tree"] == "core")


def main():
    mode, page = (sys.argv[1:] or ["--check"])[0], DOCS / "balance.md"
    data = load()
    if mode in ("--report", "--write"):
        report = Report(data).text()
        if mode == "--report":
            print(report)
            return 0
        head, rest = page.read_text().split(MARK[0])
        page.write_text(f"{head}{MARK[0]}\n{report}\n{MARK[1]}{rest.split(MARK[1])[1]}")
        return 0
    if mode != "--check":
        print(__doc__)
        return 2
    bad = check(data)
    if not bad:
        text = page.read_text() if page.exists() else ""
        report = Report(data).text()
        if f"{MARK[0]}\n{report}\n{MARK[1]}" not in text:
            bad.append("balance.md does not hold the current report: run skill_sim.py --write")
        bad += check_hand(text.partition(MARK[0])[0], report)
    print("\n".join("FAIL " + b for b in bad) or "skill trees: all checks passed")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
