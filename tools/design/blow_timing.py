#!/usr/bin/env python3
"""The timing tables of spec 0014 (the weight of a blow).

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
SPEC = ROOT / "docs" / "design" / "specs" / "0014-weight-of-a-blow.md"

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
    "Wand + focus": ("mage_wand_basic", (0.20, 0.25), 0.17, 8.0),
    "Bow, PROPOSED": ("ranger_bow_basic", (0.35, 0.30), 0.29, 8.0),
    "Staff": ("mage_staff_basic", (0.32, 0.38), 0.32, 8.0),
}
# A skill, not a basic attack: 172% of Skill Power 1.55 x 11, every 6 s (docs/design/skills/warrior.md).
BASH = {"damage": 1.72 * 1.55 * 11, "total": 0.62, "weight": MEDIUM, "contact": 0.18}

LIFE = 80.0  # a level 1 chaser
WARNING = 0.6  # its wind-up (spec 0007)
HZ = 120
# The latest press that still saves him, in ticks before the blow at 120 Hz (spec 0007, 1.5 m).
WALK_TICKS, LEAP_TICKS, DASH_TICKS = 34, 17, 0
GAP, RUN_SPEED = 4.0, 6.0  # metres to the next enemy, metres a second
BLOWS = (1, 2, 5)  # how many it takes to kill, for the gain when he walks between enemies

# Shooting while retreating: an unhit chaser closes from here to where he can strike. The rule:
# he is there within CATCH_SECONDS, even against the best boots (+25%).
SHOT_FROM, CATCH_SECONDS, BOOTS = 8.0, 15.0, 0.25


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
    """Spec 0014's rule: where the parts of a blow fall inside its unchanged total."""
    held = math.floor(total * HELD_SHARE[weight] * 100 + 0.5 + 1e-6) / 100
    return {"pose": POSE[weight], "hold": contact - POSE[weight] - STRIKE[weight], "strike": STRIKE[weight],
            "contact": contact, "held": held, "rise": total - contact - held, "recovery": total - contact,
            "total": total}


def time_to_kill(damage: float, contact: float, total: float, life: float = LIFE) -> float:
    return (math.ceil(life / damage) - 1) * total + contact


def kills_a_minute(blows: int, contact: float, total: float, gap: float = 0.0) -> float:
    """Enemies killed in a minute. With a gap he walks to the next; he may leave at contact, but
    the next attack waits for the old one's time to be up (spec 0002)."""
    between = max(gap / RUN_SPEED, total - contact)
    return 60.0 / ((blows - 1) * total + contact + between)


def blows_to_kill(damage: float) -> int:
    return math.ceil(LIFE / damage)


def number(file: str, name: str) -> float:
    """A value from a scene's data file or a script's @export line."""
    return float(re.search(rf"^(?:@export var )?{name}(?:: float)? = ([\d.]+)", (ROOT / file).read_text(), re.M)[1])


def retreat(contact: float, total: float, bonus: float = 0.0) -> float:
    """Metres gained by one shot and a run away, as player.gd moves him: he brakes through the
    wind-up, then gathers speed again until the next shot. Every limit grows with his speed."""
    player = "scripts/player/player.gd"
    top, push, brake = (number(player, n) * (1 + bonus) for n in ("move_speed", "acceleration", "deceleration"))
    ease = number(player, "acceleration_ease")
    speed = way = 0.0
    for _ in range(3):  # the first shot starts from standing; the later ones repeat
        way = 0.0
        for tick in range(1, ticks(total, HZ) + 1):
            if tick <= ticks(contact, HZ):
                speed = max(speed - brake / HZ, 0.0)
            else:
                speed = min(speed + push * (1 - (1 - ease) * speed / top) / HZ, top)
            way += speed / HZ
    return way


def caught_after(contact: float, total: float, bonus: float = 0.0) -> float:
    """Seconds until an unhit chaser stands where he can strike; inf if he never does."""
    chaser = "data/enemies/chaser.tres"
    lost = number(chaser, "move_speed") * total - retreat(contact, total, bonus)
    return (SHOT_FROM - number(chaser, "attack_range")) / lost * total if lost > 0 else math.inf


def earliest_shot(total: float) -> float:
    """The earliest contact, in steps of 0.01 s, that keeps rule 2's promise for a ranged weapon."""
    return next(c / 100 for c in range(1, round(total * 100)) if caught_after(c / 100, total, BOOTS) <= CATCH_SECONDS)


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
    keys = ("pose", "hold", "strike", "contact", "held", "recovery", "total")
    return table(["Weapon", "Pose by", "Hold", "Strike", "Contact", "Low pose held", "Recovery", "Total",
                  "Damage", "DPS", "Weight"],
                 [[n] + [f"{s[k]:.2f}" for k in keys] + [f"{dmg:.0f}", dps, WEIGHTS[w]] for n, s, dmg, dps, w in rows])


def tick_table() -> str:
    rows = []
    shapes = {n: d["shape"] for n, d in weapons().items()}
    for name, s in shapes.items():
        contact = [ticks(s["contact"], hz) for hz in (60, 120)]
        end = [ticks(s["total"], hz) for hz in (60, 120)]
        second = [a + b for a, b in zip(contact, end)]
        rows.append([name] + [" / ".join(str(t) for t in pair) for pair in (contact, end, second)])
    return table(["Weapon", "Contact tick", "End tick", "Second contact tick"], rows)


def player_table() -> str:
    rows = []
    for name, d in weapons().items():
        now, total = d["shape"]["contact"], d["shape"]["total"]
        pair = [d["before"], now]

        def both(value, form):
            shown = [form.format(value(contact)) for contact in pair]
            return shown[0] if shown[0] == shown[1] else " → ".join(shown)

        gains = [kills_a_minute(n, now, total, GAP) / kills_a_minute(n, d["before"], total, GAP) - 1 for n in BLOWS]
        rows.append([
            name,
            both(lambda c: c + d["flight"], "{:.2f}"),
            both(lambda c: time_to_kill(d["damage"], c, total) + d["flight"], "{:.2f}"),
            " / ".join(f"{100 * gain:.0f}%" for gain in gains),
            both(lambda c: 100 * answer_share(c, WALK_TICKS), "{:.0f}%"),
            both(lambda c: 100 * answer_share(c, LEAP_TICKS), "{:.0f}%"),
            both(lambda c: 100 * answer_share(c, DASH_TICKS), "{:.0f}%"),
        ])
    return table(["Weapon", "First hit, s", "Kill 80 life, s",
                  "More kills, 4 m apart: 1 / 2 / 5 blows each", "Walk out", "Leap out", "Dash, Blink out"], rows)


def retreat_table() -> str:
    def seconds(value):
        return "never" if math.isinf(value) else f"{value:.1f} s"

    rows = []
    for name, d in weapons().items():
        if not d["projectile_speed"]:
            continue
        total = d["shape"]["total"]
        tried = {d["before"]: "before", d["shape"]["contact"]: "chosen"}
        for contact, label in sorted(tried.items()):
            rows.append([f"{name.split(',')[0]}, {label}", f"{contact:.2f}"]
                        + [seconds(caught_after(contact, total, bonus)) for bonus in (0, BOOTS)])
    return table(["Shot", "Contact", "Caught after", "With +25% speed"], rows)


def reach_table() -> str:
    """Who an attack can hit, straight from its file, so that --check notices when a file changes (specs 0002, 0004)."""
    rows = []
    for name, d in weapons().items():
        arc = f"{d['arc_degrees']:g}°" if d["arc_degrees"] else "none, a shot"
        speed = f"{d['projectile_speed']:g} m/s" if d["projectile_speed"] else "none"
        burst = f"{d['burst_radius']:g} m" if d["burst_radius"] else "none"
        rows.append([name, f"`{WEAPONS[name][0]}`", f"{d['attack_range']:g} m", arc, speed, burst])
    return table(["Weapon", "File", "Reach", "Arc", "Shot", "Burst"], rows)


TABLES = {"shape": shape_table, "reach": reach_table, "ticks": tick_table, "player": player_table, "retreat": retreat_table}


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
