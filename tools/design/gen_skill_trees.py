"""Writes data/skills/trees.json, what the skill window shows, from the class files.

    python3 tools/design/gen_skill_trees.py           writes the file
    python3 tools/design/gen_skill_trees.py --check   fails when it is out of date

Tier, kind, element, cooldown and damage are read from the tables in docs/design/skills/, their
only home. Here stand only the names and the one line a player reads. In a line, {d} is the
skill's damage and {t} its damage over time, in % of weapon damage at the rank shown;
{6/10/14} is a value for each rank, and {20-30} runs evenly from the first rank to the last.
"""

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "data/skills/trees.json"
RANKS = {"core": 5, "active": 5, "passive": 3, "capstone": 1}
CAPSTONE_TIER = 5

TREES = {
    "warrior": [("bulwark", "Bulwark", "Hand axe and targe: blocks, and answers them"),
                ("ravager", "Ravager", "Two-handed axe: wide cuts that bleed"),
                ("warcry", "Warcry", "Either weapon: shouts that make a few seconds count")],
    "ranger": [("hunter", "Hunter", "Bow: distance, patience and one clean shot"),
               ("rogue", "Rogue", "Paired skeans: in, strike, and gone"),
               ("saboteur", "Saboteur", "Either weapon: ground prepared before the fight")],
    "mage": [("fire", "Fire", "Burns that spread and are never wasted"),
             ("frost", "Frost", "Chill, freeze, and break the ice"),
             ("storm", "Storm", "Lightning, and what it sets off")],
}

# In the order the class files list them: first the core skill, then tree by tree.
LINES = {
    "warrior": {
        "sundering_strike": "An overhead chop: {d}% weapon damage in front of you and where the axe lands.",
        "shield_rush": "Charge up to 7 m behind the targe: {d}% weapon damage, the group is knocked back and the first enemy staggered.",
        "shield_bash": "A quick punch with the targe: {d}% weapon damage. Staggers for 1.5 s and stops an attack.",
        "shoulder_first": "Take {6/10/14}% less damage for 3 s after Leap or any charge lands.",
        "hold_the_line": "Guard for up to 2 s, then shove: {110-165}% weapon damage, and {70-105}% more for each hit you blocked, three at most.",
        "answering_edge": "Deal {10/20/30}% more damage for 3 s after a block.",
        "paid_in_iron": "A blocked hit heals {0.3/0.4/0.5}% of your life.",
        "rooted_oak": "Hits you take or block keep your Momentum and add {0/1/2} stacks.",
        "iron_oath": "Drag everyone within 6 m to you and take {20-30}% less damage for 8 s.",
        "weight_of_the_targe": "The better your Armor, the harder your shield skills hit: up to {10/20/30}%.",
        "the_last_gate": "For 6 s your life cannot fall below 1, and each block bursts for 83% weapon damage.",
        "cleave": "A wide sweep: {d}% weapon damage to all it reaches, and two stacks of Momentum.",
        "headlong": "Rush through the pack: {d}% weapon damage, {t}% more as a Bleed, and their Armor is cut.",
        "blood_up": "At five Momentum your next skill deals {12/24/36}% more damage. Once every 8 s.",
        "reapers_spin": "Spin for 3 s while you walk: {d}% weapon damage in all.",
        "open_veins": "{4/7/10}% more Critical Strike Chance against Bleeding enemies.",
        "red_wages": "An attack that hits a Bleeding enemy heals {0.4/0.6/0.8}% of your life.",
        "the_heavy_road": "Each Momentum stack gives {1/2/3}% less speed and {1.5/3/4.5}% more damage.",
        "bloodrush": "For 8 s every hit opens a Bleed, and each kill shortens your cooldowns by 1 s.",
        "no_quarter": "Deal {8/14/20}% more damage to enemies below 35% life.",
        "red_harvest": "For 20 s Momentum cannot fall and climbs to ten.",
        "battle_shout": "A shout that strikes: {d}% weapon damage within 4 m, and {15-23}% more damage for 8 s.",
        "gallowglass_charge": "Charge 8 m at one enemy: {d}% weapon damage and a Stagger.",
        "called_stroke": "The next skill within 4 s of a shout deals {15/25/35}% more damage.",
        "keening": "Enemies within 6 m hit {20-28}% softer for 6 s. Those close by cower, the rest flee.",
        "deep_lungs": "A shout is ready {0.2/0.35/0.5} s sooner for each enemy within 6 m, five at most.",
        "breath_between_blows": "Regain {0.4/0.7/1.0}% of your life a second for 4 s after a shout.",
        "fear_feeds": "Staggered or keened enemies take {4/8/12}% more damage from you.",
        "defiant_roar": "Shake off every ill and heal {10-15}% of your life at once.",
        "two_voices": "Deal {8/14/20}% more damage while two shouts run.",
        "song_of_the_fallen_legion": "For 10 s a pale rank of axes answers every blow you land.",
    },
    "ranger": {
        "blast_shot": "A shot that bursts on the first enemy it meets: {d}% weapon damage within 2 m.",
        "piercing_shot": "An arrow through everyone in a 14 m line: {d}% weapon damage.",
        "pinning_shot": "Nail one enemy to the ground for 2 s: {d}% weapon damage.",
        "hawk_on_the_rath": "Bow hits from 7 m or more deal {5/10/15}% more damage.",
        "evasive_stance": "For 6 s {60-100}% more Dodge, and shooting no longer slows you.",
        "herons_patience": "At full Steady Aim your critical hits deal {10/20/30}% more.",
        "woodkerns_stride": "{5/10/15}% more speed for 2 s after Dash and during Evasive Stance.",
        "fowlers_line": "A trap you set off with your own arrow deals {10/20/30}% more damage.",
        "rain_of_shafts": "Arrows fall on a 4 m circle for 2 s: {d}% weapon damage in all.",
        "hobbled_quarry": "Bow hits on slowed or rooted enemies deal {5/10/15}% more damage.",
        "beacon_arrow": "A burning arrow: {d}% weapon damage within 5 m. Marked enemies take more critical hits for 6 s.",
        "twin_cut": "Three cuts and a crossing one: {d}% weapon damage to one enemy.",
        "cutthroat_step": "Step up to 6 m past an enemy and cut back at it: {d}% weapon damage.",
        "blind_side": "Skean hits deal {5/10/15}% more damage to an enemy that is busy or has lost sight of you.",
        "envenom": "For 10 s each hit adds a Wither: {30-45}% weapon damage over 5 s, up to five at once.",
        "in_and_away": "{20/40/60}% more Dodge for 2 s after Dash or Cutthroat Step.",
        "leave_them_to_it": "When you Dash or Step away, the wounds you left on enemies within 4 m last {1/1.5/2} s longer.",
        "parting_gift": "Traps set within 3 s of Cutthroat Step are ready at once and deal {7/14/20}% more damage.",
        "smoke_and_shadow": "Vanish for 3 s and move 40% faster. Your first hit out of hiding deals {15-25}% more.",
        "held_breath": "After 1 s with no enemy near, your next skean skill deals {8/14/20}% more damage.",
        "knife_in_the_dark": "For 10 s every kill and every Step hides you, and each strike out of hiding is a critical hit.",
        "caltrops": "A strip of spikes: enemies on it are slowed by 30% and bleed for {118-177}% weapon damage.",
        "blackpowder_keg": "A keg that blows when they come near, or when you say so: {d}% weapon damage within 4 m.",
        "patient_ground": "A trap that lands with no enemy near deals {8/16/24}% more damage.",
        "field_dressing": "Stop Bleed and poison, and heal {20-30}% of your life over 5 s.",
        "driven_game": "{5/10/15}% more speed for 4 s after a trap catches someone.",
        "yew_dipped": "Traps add {1/2/3} Wither to what they catch: each makes Chaos wounds 5% deeper.",
        "fast_country": "Slowed, rooted or Withered enemies deal {5/10/15}% less damage to you.",
        "snare_trap": "Holds the first enemy for 3 s. It takes {14-28}% more damage from you for 5 s.",
        "layered_ambush": "An enemy another trap has just caught takes {7/14/20}% more from the next. At rank 3 one more trap may be out.",
        "wreckers_gambit": "Every trap you have out blows at once: 145% weapon damage a blast, four at most.",
    },
    "mage": {
        "fireball": "A ball of fire that bursts: {d}% weapon damage within 2.5 m, and the enemy it strikes burns for {t}% more.",
        "ember_bolt": "A quick bolt: {d}% weapon damage, and a burn of {t}% over 4 s.",
        "pyre": "Burning ground for 5 s: {t}% weapon damage. Fires on it spread.",
        "banked_coals": "Your burns deal {8/14/20}% more damage.",
        "cauterize": "Burn your wounds shut: heal {20-30}% of your life.",
        "whin_fire": "Fireball on a burning enemy sets its fire off for {40/70/100}% weapon damage within 2 m.",
        "struck_flint": "Overload lights everyone it hits again at {40/70/100}% of the fire it used.",
        "wake_fire": "An enemy that dies burning heals you for {1/2/3}% of your life.",
        "firebrand": "For 8 s every spell sets its target alight, and burning enemies take {12-25}% more damage.",
        "deep_burn": "An enemy that has burned for 3 s takes {6/12/18}% more damage from you.",
        "second_sun": "For 10 s nothing beneath it stops burning: {t}% weapon damage in all.",
        "frost_shard": "A heavy splinter of ice: {d}% weapon damage. Chills, and breaks what is frozen.",
        "hoar_ring": "A ring of frost runs out and Chills, then comes back and Freezes: {d}% weapon damage.",
        "first_frost": "Basic attacks Chill, and deal {6/10/14}% more damage to the Chilled.",
        "rime_ward": "For 8 s take {15-30}% less damage. Each enemy that strikes you freezes once.",
        "brittle": "Deal {8/14/20}% more damage to enemies that are frozen or nearly so.",
        "cold_patience": "When a Freeze is shrugged off, it bites for {40/70/100}% weapon damage instead.",
        "black_ice": "Ice that Lightning has touched shatters as it melts, for {50/75/100}% of a full Shatter.",
        "glacier_shell": "Nothing can hurt you inside the ice. Leaving it heals {10-15}% of your life.",
        "cracked_rime": "A Mana Barrier {8/16/24}% larger. When it breaks, everyone near is Chilled.",
        "long_winter": "For 12 s what shatters throws shards that freeze: {d}% weapon damage at the start.",
        "spark_lash": "Lightning that leaps through four enemies: {d}% weapon damage each.",
        "ball_of_starlight": "A slow orb that you can park: {d}% weapon damage to all it passes.",
        "restless_glass": "After {5/4/3} basic hits your weapon stores a spark for a burning or frozen enemy.",
        "storm_mantle": "Refill {60-100}% of your Mana Barrier and cast {8-15}% faster for 6 s.",
        "struck_tinder": "{2/4/6}% more Critical Strike Chance, and Lightning's critical hits set enemies alight.",
        "answering_thunder": "Each Shatter or Overload takes {0.1/0.2/0.3} s off your other cooldowns.",
        "whole_glass": "Deal {3/6/9}% more damage while your Mana Barrier is at least half full.",
        "static_field": "A fenced ring of Lightning: {d}% weapon damage, and enemies in it take 15% more.",
        "lone_tree": "Deal {3/5.5/8}% more damage to an enemy while you strike no other.",
        "starfall": "One great strike from the sky: {d}% weapon damage, and it Overloads.",
    },
}
# The class files name these themselves.
NAMES = {
    "reapers_spin": "Reaper's Spin", "blind_side": "The Blind Side", "herons_patience": "Heron's Patience",
    "woodkerns_stride": "Woodkern's Stride", "fowlers_line": "Fowler's Line",
    "wreckers_gambit": "Wrecker's Gambit", "yew_dipped": "Yew-Dipped",
}
SMALL = {"the", "of", "in", "to", "on", "and"}


def title(key):
    if key in NAMES:
        return NAMES[key]
    words = key.split("_")
    return " ".join(w if i and w in SMALL else w.capitalize() for i, w in enumerate(words))


def table(text, mark):
    part = text[text.index(f"<!-- sim:{mark} -->"):]
    rows = []
    for line in part.splitlines()[1:]:
        if line.startswith("|"):
            rows.append([c.strip() for c in line.strip("|").split("|")])
        elif rows:
            break
    return [dict(zip(rows[0], r)) for r in rows[2:]]


def number(text):
    value = float(text)
    return int(value) if value == int(value) else value


def skills_of(klass):
    text = (ROOT / f"docs/design/skills/{klass}.md").read_text()
    actives = {r["id"]: r for r in table(text, "actives")}
    passives = {r["id"]: r for r in table(text, "effects") if r["kind"] == "passive"}
    lines = LINES[klass]
    if set(lines) != set(actives) | set(passives):
        sys.exit(f"{klass}: no line for, or no skill behind, {set(lines) ^ (set(actives) | set(passives))}")
    found = []
    for key, line in lines.items():
        row = actives.get(key) or passives[key]
        tier = int(row["tier"])
        kind = "passive" if key in passives else "active"
        if tier == 0:
            kind = "core"
        elif tier == CAPSTONE_TIER:
            kind = "capstone"
        skill = {
            "id": key, "name": title(key), "tree": row["tree"], "tier": tier, "kind": kind,
            "ranks": RANKS[kind], "line": line, "picture": len(found),
        }
        if key in actives:
            element = row["element"].lower()
            skill["element"] = "" if element == "none" else element
            skill["cooldown"] = number(row["cd"])
            skill["damage"] = [number(row["dmg_r1"]), number(row["dmg_r5"])]
            skill["over_time"] = [number(row["dot_r1"]), number(row["dot_r5"])]
        for word in re.findall(r"\{([^}]*)\}", line):
            steps = word.split("/")
            if word not in "dt" and len(steps) not in (1, skill["ranks"]):
                sys.exit(f"{key}: {word} has not one value a rank")
        found.append(skill)
    return found


def build():
    return {
        "spec": "docs/design/skills/README.md",
        "generated_by": "tools/design/gen_skill_trees.py",
        "do_not_edit": "Edit the class files or the generator and run it again.",
        "tier_points": [0, 5, 10, 15, 20],
        "capstone_level": 30,
        "core_rank_levels": [1, 10, 20, 30, 40],
        "classes": {
            k: {"trees": [{"id": i, "name": n, "line": l} for i, n, l in TREES[k]], "skills": skills_of(k)}
            for k in TREES
        },
    }


def main():
    text = json.dumps(build(), indent=1, ensure_ascii=False) + "\n"
    if "--check" in sys.argv:
        if OUT.read_text() != text:
            sys.exit("data/skills/trees.json is out of date: run tools/design/gen_skill_trees.py")
        return
    OUT.write_text(text)
    print("wrote", OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
