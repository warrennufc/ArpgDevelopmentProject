#!/usr/bin/env python3
"""Life against each damage type: how much of it an enemy must throw at the hero to kill him (fundamentals 05).

    python3 tools/design/life_by_type.py           prints the tables (about 10 s)
    python3 tools/design/life_by_type.py --write   puts them into the page
    python3 tools/design/life_by_type.py --check   fails when the page's tables are out of date

It holds no numbers of its own. The rules and the average hero come from data/balance/fundamentals.json, the targe from
data/items/gear_bases.json. fundamentals.json knows only the average of his resistances, so the four single ones come from
the same simulated heroes loot_sim.py makes that average from.
"""
import statistics
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import loot_sim as sim

RULES, HERO = sim.RULES, sim.RULES["expected_hero"]
D = RULES["defences"]
PAGE = sim.ROOT / "docs" / "design" / "fundamentals" / "05-life-by-damage-type.md"
MARK = ("<!-- life:start -->", "<!-- life:end -->")
TYPES = ("physical", "fire", "frost", "lightning", "chaos")
LEVELS = (10, 30, 60)
HEROES = 40  # of each class, the first of loot_sim.py's 200
HEROES_SHOWN = (("warrior", False), ("warrior", True), ("ranger", False), ("mage", False))


# --- The rules, as in scripts/combat/combat_math.gd -----------------------------------------------
def mob_hit(level, role="chaser"):
    extra = 1 + RULES["mobs"]["damage_extra_per_level"] * (level - 1)
    return sim.reference_hit(level) * extra * RULES["mobs"]["roles"][role]["damage"]


def removed(hero, kind, hit):
    """Share of a hit that Armor or the matching resistance takes away."""
    if kind == "physical":
        return sim.curve(hero["armor"], D["armor_k_per_hit"] * hit) if hero["armor"] > 0 else 0.0
    cap = min(D["resistance_cap_pct"] + hero.get("raised_cap", 0), D["resistance_max_cap_pct"])
    return min(hero["resist"][kind], cap) / 100


def dodges(hero, level):
    return sim.curve(hero["dodge"], D["dodge_k_per_reference_hit"] * sim.reference_hit(level))


def blocks(hero):
    return sim.curve(hero["block"], D["block_k"])


def gets_through(hero, kind, level, role="chaser"):
    """Share of this enemy's blows that reaches the barrier and life, on average. A heavy blow (a bruiser's) can't be dodged."""
    hit, kept, block = mob_hit(level, role), 1 - D["block_damage_removed_pct"] / 100, blocks(hero)
    share = (1 - block) * (1 - removed(hero, kind, hit)) + block * kept * (1 - removed(hero, kind, hit * kept))
    return share * (1 if role in ("bruiser", "boss") else 1 - dodges(hero, level))


def pool(hero):
    return hero["life"] + min(hero["barrier"], hero["life"] * D["mana_barrier_cap_pct_of_life"] / 100)


def life_against(hero, kind, level, role="chaser"):
    return pool(hero) / gets_through(hero, kind, level, role)


def toughness(hero, level):
    """The one total of spec 0010, rule 13: Armor sees the blow after Block."""
    share = RULES["acts"][sim.act_of(level)]["elemental_share_pct"] / 100
    kinds = TYPES[1:] if level >= sim.ASSUMED["chaos_from"] else TYPES[1:4]
    resist = statistics.mean(removed(hero, k, 0) for k in kinds)
    hit, kept, block = mob_hit(level), 1 - D["block_damage_removed_pct"] / 100, blocks(hero)
    armoured = (1 - block) * (1 - removed(hero, "physical", hit)) + block * kept * (1 - removed(hero, "physical", hit * kept))
    through = (1 - share) * armoured + share * (1 - resist) * (1 - block * (1 - kept))
    return pool(hero) / (through * (1 - dodges(hero, level)))


def weak_spot(numbers, level):
    """The type that gets the mark on the sheet, or None. Chaos counts only from the level at which enemies use it."""
    counted = [t for t in TYPES if t != "chaos" or level >= sim.ASSUMED["chaos_from"]]
    shown = {t: round(numbers[t]) for t in counted}
    if len(set(shown.values())) == 1:
        return None
    return min(counted, key=shown.get)  # the first in the sheet's order, so a tie with Physical marks Physical


# --- The average hero ---------------------------------------------------------------------------
class Split(sim.Hero):
    """Also writes down each resistance by itself. He plays and chooses like any other."""

    def sheet(self, t):
        return super().sheet(t) | {k: min(t.get(k, 0), D["resistance_cap_pct"]) for k in sim.RESISTS}


def resistances(heroes=HEROES):
    """{level: {type: %}} of the average hero, all classes together like the row in fundamentals.json."""
    found = {}
    for cls in sim.CLASSES:
        for seed in range(heroes):
            for level, sheet in sim.play((cls, seed, max(LEVELS)), hero_type=Split)[1].items():
                found.setdefault(level, []).append(sheet)
    return {lv: {t: statistics.mean(s[f"{t}_res"] for s in sheets) for t in TYPES[1:]} for lv, sheets in found.items()}


def between(levels, values, level):
    """Straight lines between the levels the average hero is known at."""
    for a, b, low, high in zip(levels, levels[1:], values, values[1:]):
        if level <= b:
            return low + (high - low) * (level - a) / (b - a)
    return values[-1]


def expected(key, level):
    return between(HERO["levels"], HERO[key], level)


def targe_points(level):
    return max((b for b in sim.BASES if b["slot"] == "shield" and b["level_req"] <= level), key=lambda b: b["band"])["implicit"]["block_chance"]


def average_hero(cls, level, resists, targe=False):
    hit, attributes = sim.reference_hit(level), RULES["attributes"]
    own = sim.CLASSES[cls][3]
    guard = hit * (1 + attributes["defence_pct_per_attribute"] * expected("main_attribute", level) / 100)
    life = RULES["life"]["base_in_reference_hits"] * hit * (1 + attributes["life_pct_per_stamina"] * expected("stamina", level) / 100)
    known = sorted(resists)
    return {"life": life, "block": targe_points(level) if targe else 0,
            "armor": 0, "dodge": 0, "barrier": 0, {"mana_barrier": "barrier"}.get(own, own): expected(own, level) * guard,
            "resist": {t: between(known, [resists[lv][t] for lv in known], level) for t in TYPES[1:]}}


# --- The page's tables --------------------------------------------------------------------------
def number(x):
    return f"{x:,.0f}"


def table(head, rows):
    return ["| " + " | ".join(head) + " |", "|" + " --- |" * len(head)] + ["| " + " | ".join(r) + " |" for r in rows] + [""]


def defence_words(cls, hero, level):
    words = {"warrior": f"{number(hero['armor'])} Armor removes {100 * removed(hero, 'physical', mob_hit(level)):.1f}%",
             "ranger": f"{number(hero['dodge'])} Dodge avoids {100 * dodges(hero, level):.1f}%",
             "mage": f"{number(hero['barrier'])} Mana Barrier"}[cls]
    return words + (f"; {hero['block']} Block points block {100 * blocks(hero):.1f}%" if hero["block"] else "")


def working(hero, kind, level):
    """The sum behind one number, as a reader would do it."""
    left = f"{number(hero['life'])}" + (f" + {number(hero['barrier'])}" if hero["barrier"] else "")
    left = f"({left})" if hero["barrier"] else left
    hit, parts = mob_hit(level), []
    if hero["dodge"]:
        parts.append(f"{1 - dodges(hero, level):.3f}")
    kept, block = 1 - D["block_damage_removed_pct"] / 100, blocks(hero)
    if block:
        parts.append(f"({1 - block:.3f} × {1 - removed(hero, kind, hit):.3f} + {block:.3f} × {kept:.1f} × {1 - removed(hero, kind, kept * hit):.3f})")
    elif removed(hero, kind, hit) or not parts:
        parts.append(f"{1 - removed(hero, kind, hit):.3f}")
    return f"{left} ÷ {' ÷ '.join(parts)} = **{number(life_against(hero, kind, level))}**"


def tables(resists):
    lines = ["_Generated by `tools/design/life_by_type.py`. Do not edit by hand._", ""]
    heroes = [(f"{cls.capitalize()}{' with a targe' if targe else ''}", cls, lv, average_hero(cls, lv, resists, targe))
              for cls, targe in HEROES_SHOWN for lv in LEVELS]
    lines += ["**What the sheet shows.** The average hero against a chaser of his own level. The last column is the total that is there already (spec 0010).", ""]
    lines += table(["Hero", "Level"] + [t.capitalize() for t in TYPES] + ["Weak spot", "Toughness"],
                   [[name, str(lv)] + [number(life_against(h, t, lv)) for t in TYPES]
                    + [(weak_spot({t: life_against(h, t, lv) for t in TYPES}, lv) or "none").capitalize(), number(toughness(h, lv))] for name, _, lv, h in heroes])
    lines += ["**The same in blows:** the number divided by the size of a chaser's hit, before defences.", ""]
    lines += table(["Hero", "Level", "One hit"] + [t.capitalize() for t in TYPES],
                   [[name, str(lv), f"{mob_hit(lv):.1f}"] + [f"{life_against(h, t, lv) / mob_hit(lv):.1f}" for t in TYPES] for name, _, lv, h in heroes])
    lines += ["**What goes in.** Everybody has the same resistances here, because `expected_hero` is one hero for all three classes.", ""]
    lines += table(["Level", "Life", "Fire / Frost / Lightning / Chaos resistance", "Warrior", "Ranger", "Mage"],
                   [[str(lv), number(average_hero("mage", lv, resists)["life"]),
                     " / ".join(f"{average_hero('mage', lv, resists)['resist'][t]:.1f}" for t in TYPES[1:]) + "%"]
                    + [defence_words(c, average_hero(c, lv, resists), lv) for c in sim.CLASSES] for lv in LEVELS])
    lines += ["**The sums.** Life and barrier, divided by what each layer lets through.", ""]
    lines += table(["Hero", "Level", "Physical", "Chaos"],
                   [[name, str(lv), working(h, "physical", lv), working(h, "chaos", lv)] for name, _, lv, h in heroes])
    top = LEVELS[-1]
    lines += [f"**What one number can't say.** Level {top}, each line with one thing changed.", ""]
    cases = [("On the sheet: Physical, chaser of his level", lambda h: life_against(h, "physical", top)),
             ("Heavy Physical blow (a bruiser's): no Dodge, and a bigger hit for Armor", lambda h: life_against(h, "physical", top, "bruiser")),
             ("Chaser 5 levels above him", lambda h: life_against(h, "physical", top + 5)),
             ("Three stacks of Shock on him", lambda h: life_against(h, "physical", top) / (1 + RULES["status"]["shock_max_stacks"] * RULES["status"]["shock_taken_pct_per_stack"] / 100)),
             ("Bleed: no Dodge, no Block, no Armor", pool),
             ("On the sheet: Fire, chaser of his level", lambda h: life_against(h, "fire", top)),
             ("Heavy Fire blow: no Dodge", lambda h: life_against(h, "fire", top, "bruiser")),
             ("Ignite: no Dodge, no Block", lambda h: pool(h) / (1 - removed(h, "fire", 0)))]
    last = [(name, h) for name, _, lv, h in heroes if lv == top]
    lines += table(["Case"] + [name for name, _ in last], [[words] + [number(f(h)) for _, h in last] for words, f in cases])
    return "\n".join(lines).rstrip()


def updated(text, page=None):
    before, rest = (PAGE.read_text() if page is None else page).split(MARK[0])
    return before + MARK[0] + "\n" + text + "\n" + MARK[1] + rest.split(MARK[1])[1]


def main():
    text = tables(resistances())
    if "--write" in sys.argv:
        PAGE.write_text(updated(text))
    elif "--check" in sys.argv:
        if updated(text) != PAGE.read_text():
            raise SystemExit("Fundamentals 05's tables are out of date. Run tools/design/life_by_type.py --write")
    else:
        print(text)


if __name__ == "__main__":
    main()
