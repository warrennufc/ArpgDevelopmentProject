#!/usr/bin/env python3
"""The one-way-through limits (#211) against every built zone, and whether the zones hold enough enemies for the story.

    python3 tools/design/zone_limits.py

Measures with zone_plan.py, so it can't disagree with the layout check. "Units" are normal chasers' worth of killing, as in
doc 03: an enemy counts by its role and rank (save_gaps.pack_minutes), a neutral animal counts nothing.
"""
import json
import math
import re
import sys
from collections import Counter
from pathlib import Path
from statistics import mean, median

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools" / "world" / "levels"), str(ROOT / "tools" / "design")]
import save_gaps
import zone_plan as plan

RULES = save_gaps.RULES["levelling"]
PACE = RULES["campaign_kills_per_minute"]
RUN = float(re.search(r"^@export var move_speed: float = ([\d.]+)", (ROOT / "scripts/player/player.gd").read_text(), re.M).group(1))


def kills_per_act():
    """{act: normal kills its levels cost}, doc 03's curve."""
    def level(n):
        return min(RULES["kills_first_level"] + RULES["kills_added_per_level"] * (n - 1), RULES["kills_plateau"])
    return {int(a): sum(level(n) for n in range(*act["levels"])) for a, act in save_gaps.RULES["acts"].items()}


def measure(zone):
    """Every number of one combat zone. Gaps run from pack middle to pack middle, along the way through.

    "gap" and "density" count neutral animals too, as the layout check does; "fight_gap" and "hostile" don't."""
    cell, marks = zone["cell"], zone["markers"]
    floor = plan.masks(zone)[5]
    start, end = (plan.cell_of(zone, marks[k]) for k in ("player_spawn", "exit"))
    reach = plan.flood(floor, start)
    ahead, behind = plan.geodesic(floor, start), plan.geodesic(floor, end)
    route = ahead[end]
    off = np.where(reach, (ahead + behind - route) / 2, np.inf)
    along, fights, pack_off = [], [], 0.0
    for pack in zone["packs"]:
        r, c = plan.cell_of(zone, pack["pos"])
        r0, c0 = max(r - 3, 0), max(c - 3, 0)  # an ambusher waits in a pool, beside the floor
        window = off[r0:r + 4, c0:c + 4]
        k = np.unravel_index(window.argmin(), window.shape)
        at = (r0 + k[0], c0 + k[1])
        pack_off = max(pack_off, off[at] * cell)
        along.append((ahead[at] - behind[at] + route) / 2 * cell)
        if pack["tier"] != "neutral":
            fights.append(along[-1])
    along.sort()
    fights.sort()
    metres = route * cell

    def longest(stops):
        return max(b - a for a, b in zip(stops, [*stops[1:], metres]))

    hostile = [p for p in zone["packs"] if p["tier"] != "neutral"]
    mobs, units = sum(p["count"] for p in zone["packs"]), sum(save_gaps.pack_minutes(p) for p in hostile) * PACE
    return {
        "act": int(re.match(r"act(\d)", zone["id"]).group(1)), "route": metres,
        "detour": float(off[reach].max()) * cell, "pack_off": pack_off,
        "opening": along[0], "gap": longest(along), "fight_gap": longest(fights),
        "mobs": mobs, "density": 100 * mobs / metres, "open": plan.widest_open(zone, reach)[0],
        "hostile": sum(p["count"] for p in hostile), "units": units,
        "packs": len(hostile), "sizes": Counter(p["count"] for p in hostile), "gaps": [b - a for a, b in zip(fights, fights[1:])],
    }


def zones():
    """{name: numbers} of every combat zone; towns have no fights."""
    layouts = [json.loads(p.read_text()) for p in sorted((ROOT / "data/world/levels").glob("act*/*.json"))]
    return {z["display_name"]: measure(z) for z in layouts if "town" not in z}


def main():
    built = zones()
    print("zone                  act route  off  open. gap fights  mobs /100m (hostile) wide | packs  6+  run between: median/mean/max s | units /100m")
    for name, z in built.items():
        runs = [g / RUN for g in z["gaps"]]
        big = sum(n for size, n in z["sizes"].items() if size >= 6)
        print(f"{name:22}{z['act']:3}{z['route']:6.0f}{z['detour']:6.1f}{z['opening']:6.1f}{z['gap']:6.1f}{z['fight_gap']:6.1f}{z['mobs']:6}{z['density']:6.1f}"
              f"{100 * z['hostile'] / z['route']:9.1f}{z['open']:7.1f} |{z['packs']:4}{big:5}   {median(runs):.1f} / {mean(runs):.1f} / {max(runs):.1f}"
              f" | {z['units']:5.0f}{100 * z['units'] / z['route']:6.1f}  {dict(sorted(z['sizes'].items()))}")
    sizes = sum((z["sizes"] for z in built.values()), Counter())
    print("all packs by size:", dict(sorted(sizes.items())))
    print("\nact  kills needed  in the zones  share  route m  mobs/100 m that would fill the act  same zones needed")
    need = kills_per_act()
    for act, kills in need.items():
        mine = [z for z in built.values() if z["act"] == act]
        units, route, mobs = (sum(z[k] for z in mine) for k in ("units", "route", "mobs"))
        print(f"{act:3}{kills:10.0f}{units:14.0f}{units / kills:9.0%}{route:8.0f}{100 * mobs / route * kills / units:20.0f}"
              f"{math.ceil(len(mine) * kills / units):32}")
    units, route, mobs = (sum(z[k] for z in built.values()) for k in ("units", "route", "mobs"))
    print(f"story {sum(need.values()):.0f} kills = {sum(need.values()) / PACE / 60:.1f} h; built {units:.0f} = {units / PACE / 60:.1f} h")
    worth = units / mobs
    print(f"one enemy is worth {worth:.2f} units; seconds of running to each unit, of the {60 / PACE:.1f} s the pace allows:")
    print("  " + ", ".join(f"{d} mobs/100 m: {100 / RUN / (d * worth):.2f} s" for d in (10, 18, 24, 30, 40)))
    print("mobs/100 m that give acts 2 to 4 their kills, by fighting zones in the act and metres of route in each:")
    for count in (3, 6, 7, 8, 9):
        print(f"  {count} zones: " + ", ".join(f"{m} m: {need[2] / worth / (count * m / 100):.0f}" for m in (450, 600, 750)))


if __name__ == "__main__":
    main()
