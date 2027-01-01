#!/usr/bin/env python3
"""The timing tables of spec 0013 (the weight of a blow).

Damage, total time and weight class come from data/skills/*.tres. The shape inside that total
comes from the rule in shape(), so nothing here can change damage per second. The targets must
add up to the files' totals, or this stops.

    python3 tools/design/blow_timing.py           print the tables
    python3 tools/design/blow_timing.py --write   put them in the spec
    python3 tools/design/blow_timing.py --check   fail if the spec's tables are out of date
"""

import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKILLS = ROOT / "data" / "skills"
SPEC = ROOT / "docs" / "design" / "specs" / "0013-weight-of-a-blow.md"

LIGHT, MEDIUM, HEAVY = 0, 1, 2
WEIGHTS = ("Light", "Medium", "Heavy")
# Weight class: seconds into the wind-up pose, seconds of strike, share of the blow the low pose is held.
POSE = (0.04, 0.05, 0.07)
STRIKE = (0.06, 0.08, 0.11)
HELD_SHARE = (0.20, 0.30, 0.35)

# name: file, (wind-up, recovery) before, contact now, metres to the target for the first hit.
# "Before": spec 0002 for the axe, bow and staff; tools/design/skill_data.py, which guessed them
# before the files existed, for the other three.
WEAPONS = {
    "Two-handed axe": ("warrior_axe_basic", (0.40, 0.45), 0.25, 0.0),
    "Hand axe + targe": ("warrior_hand_axe_basic", (0.28, 0.32), 0.18, 0.0),
    "Paired skeans": ("ranger_skean_basic", (0.20, 0.20), 0.14, 0.0),
    "Wand + focus": ("mage_wand_basic", (0.20, 0.25), 0.14, 8.0),
    "Bow, PROPOSED": ("ranger_bow_basic", (0.35, 0.30), 0.20, 8.0),
    "Staff, PROPOSED": ("mage_staff_basic", (0.32, 0.38), 0.21, 8.0),
}
# A skill, not a basic attack: 172% of Skill Power 1.55 x 11, every 6 s (docs/design/skills/warrior.md).
BASH = {"damage": 1.72 * 1.55 * 11, "total": 0.62, "weight": MEDIUM, "contact": 0.18}

LIFE = 80.0  # a level 1 chaser
WARNING = 0.6  # its wind-up (spec 0007)
HZ = 120
# The latest press that still saves him, in ticks before the blow at 120 Hz (spec 0007, 1.5 m).
WALK_TICKS, LEAP_TICKS, DASH_TICKS = 34, 17, 0
GAP, RUN_SPEED = 4.0, 6.0  # metres to the next enemy, metres a second


def ticks(seconds: float, hz: int) -> int:
    """The tick a phase ends on, the input tick being 1 (spec 0002)."""
    return math.ceil(seconds * hz - 0.001)


def read_attack(name: str) -> dict:
    """The numbers of an AttackData file. Fields left out have the script's defaults."""
    text = (SKILLS / f"{name}.tres").read_text()
    found = dict(re.findall(r"^(\w+) = (-?[\d.]+)$", text, re.M))
    data = {"weight": "1", "burst_radius": "0", "projectile_speed": "0"} | found
    return {key: float(value) for key, value in data.items()} | {"weight": int(data["weight"])}


def shape(contact: float, total: float, weight: int) -> dict:
    """Spec 0013's rule: where the parts of a blow fall inside its unchanged total."""
    held = math.floor(total * HELD_SHARE[weight] * 100 + 0.5 + 1e-6) / 100
    return {"pose": POSE[weight], "hold": contact - POSE[weight] - STRIKE[weight], "strike": STRIKE[weight],
            "contact": contact, "held": held, "rise": total - contact - held, "recovery": total - contact,
            "total": total}


def time_to_kill(damage: float, contact: float, total: float, life: float = LIFE) -> float:
    return (math.ceil(life / damage) - 1) * total + contact


def kills_a_minute(damage: float, contact: float, total: float, gap: float = 0.0) -> float:
    """Chasers killed in a minute. With a gap he walks to the next; he may leave at contact, but
    the next attack waits for the old one's time to be up (spec 0002)."""
    between = max(gap / RUN_SPEED, total - contact)
    return 60.0 / (time_to_kill(damage, contact, total) + between)


def answer_share(contact: float, needed: int) -> float:
    """Of all moments in a chaser's warning at which he could start a blow, the share after which he
    can land it and still get away. `needed` is how many ticks before the chaser's blow he must go."""
    warning = ticks(WARNING, HZ)
    good = sum(start + ticks(contact, HZ) <= warning - needed for start in range(1, warning + 1))
    return good / warning


def weapons() -> dict:
    rows = {}
    for name, (file, before, contact, distance) in WEAPONS.items():
        data = read_attack(file)
        total = data["windup"] + data["recovery"]
        if abs(total - sum(before)) > 1e-6:
            raise SystemExit(f"{file}.tres takes {total:g} s, this script says {sum(before):g} s")
        flight = distance / data["projectile_speed"] if distance else 0.0
        rows[name] = data | {"before": before[0], "flight": flight, "shape": shape(contact, total, data["weight"])}
    return rows


def table(head: list, rows: list) -> str:
    lines = [head, ["---"] * len(head)] + rows
    return "\n".join("| " + " | ".join(str(cell) for cell in line) + " |" for line in lines)


def shape_table() -> str:
    rows = [[n, d["shape"], d["damage"], f"{d['damage'] / d['shape']['total']:.1f}", d["weight"]]
            for n, d in weapons().items()]
    rows.append(["Shield bash, PLACEHOLDER (#106)", shape(BASH["contact"], BASH["total"], BASH["weight"]),
                 BASH["damage"], "n/a, 6 s cooldown", BASH["weight"]])
    keys = ("pose", "hold", "strike", "contact", "held", "rise", "recovery", "total")
    return table(["Weapon", "Pose by", "Hold", "Strike", "Contact", "Low pose held", "Rise", "Recovery", "Total",
                  "Damage", "DPS", "Weight"],
                 [[n] + [f"{s[k]:.2f}" for k in keys] + [f"{dmg:.0f}", dps, WEIGHTS[w]] for n, s, dmg, dps, w in rows])


def tick_table() -> str:
    rows = []
    shapes = {n: d["shape"] for n, d in weapons().items()}
    shapes["Shield bash, PLACEHOLDER"] = shape(BASH["contact"], BASH["total"], BASH["weight"])
    for name, s in shapes.items():
        contact = [ticks(s["contact"], hz) for hz in (60, 120)]
        end = [ticks(s["total"], hz) for hz in (60, 120)]
        second = [a + b for a, b in zip(contact, end)]
        if name.startswith("Shield"):
            second = ["n/a"]
        rows.append([name] + [" / ".join(str(t) for t in pair) for pair in (contact, end, second)])
    return table(["Weapon", "Contact tick", "End tick", "Second contact tick"], rows)


def player_table() -> str:
    rows = []
    for name, d in weapons().items():
        now, total = d["shape"]["contact"], d["shape"]["total"]
        pair = [d["before"], now]

        def both(value, form):
            return " → ".join(form.format(value(contact)) for contact in pair)

        rows.append([
            name,
            both(lambda c: c, "{:.2f}"),
            both(lambda c: c + d["flight"], "{:.2f}"),
            both(lambda c: time_to_kill(d["damage"], c, total) + d["flight"], "{:.2f}"),
            f"{kills_a_minute(d['damage'], now, total):.1f}",
            both(lambda c: kills_a_minute(d["damage"], c, total, GAP), "{:.1f}"),
            both(lambda c: 100 * answer_share(c, WALK_TICKS), "{:.0f}%"),
            both(lambda c: 100 * answer_share(c, LEAP_TICKS), "{:.0f}%"),
            both(lambda c: 100 * answer_share(c, DASH_TICKS), "{:.0f}%"),
        ])
    return table(["Weapon", "Rooted, s", "First hit, s", "Kill 80 life, s", "Kills a minute, no gap",
                  "Kills a minute, 4 m apart", "Walk out", "Leap out", "Dash, Blink out"], rows)


TABLES = {"shape": shape_table, "ticks": tick_table, "player": player_table}


def fill(text: str) -> str:
    for name, build in TABLES.items():
        start, end = f"<!-- blow:{name} -->\n", f"\n<!-- /blow:{name} -->"
        if start not in text or end not in text:
            raise SystemExit(f"{SPEC.name} has no {name} table markers")
        text = text.split(start)[0] + start + build() + end + text.split(end, 1)[1]
    return text


def main() -> int:
    if "--write" in sys.argv or "--check" in sys.argv:
        old = SPEC.read_text()
        new = fill(old)
        if "--check" in sys.argv:
            print("The spec's tables are up to date." if old == new else "Out of date: run with --write.")
            return int(old != new)
        SPEC.write_text(new)
        return 0
    for name, build in TABLES.items():
        print(f"{name}\n{build()}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
