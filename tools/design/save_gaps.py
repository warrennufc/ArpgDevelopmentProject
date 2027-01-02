#!/usr/bin/env python3
"""How many minutes of play lie between two save points of the story (spec 0011).

    python3 tools/design/save_gaps.py           prints the tables
    python3 tools/design/save_gaps.py --write   puts them into the spec
    python3 tools/design/save_gaps.py --check   fails when the spec's tables are out of date

It walks the built zones in story order, using the hand-laid layouts in data/world/levels, and keeps the clock of doc 03:
13 normal chasers a minute, walking and looting included. A bigger or smaller creature counts by its XP, which follows how
long it takes to kill. Nobody dies in this walk, so real times are longer.
"""
import json
import re
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "world" / "levels"))
import zone_plan as plan

SPEC = ROOT / "docs" / "design" / "specs" / "0011-saving-and-loading.md"
MARK = ("<!-- gaps:start -->", "<!-- gaps:end -->")
BESTIARY = ROOT / "docs" / "design" / "creatures" / "bestiary.md"
RULES = json.loads((ROOT / "data" / "balance" / "fundamentals.json").read_text())
ROLES = ("swarmer", "chaser", "ranged", "bruiser")
FIRST = "act1_drowned_strand"
# Metres from a waypoint at which the game saves (spec 0011, rule 2). Nobody may be able to pass farther off than this.
SAVES_WITHIN = 20
# Most minutes of fighting between two saves (spec 0011, PROPOSED).
LONGEST = 12
# A normal enemy notices the hero from here (data/enemies/chaser.tres).
NOTICE = float(re.search(r"notice_range = ([\d.]+)", (ROOT / "data" / "enemies" / "chaser.tres").read_text()).group(1))


def role_shares():
    """{creature id: its share of a chaser's time}. Supports and ambushers have no numbers yet and count as a chaser.
    A neutral animal is not fought. Rats have no row of their own: small and many, so swarmers, as in pack_fight.py."""
    out = {}
    for line in BESTIARY.read_text().splitlines():
        cells = [c.strip() for c in line.split("|")]
        if len(cells) > 3 and "," in cells[2]:
            name = cells[1].lower().replace("the ", "").replace("ú", "u").replace("é", "e").replace("í", "i")
            role = next((r for r in ROLES if r in cells[2]), "chaser")
            share = 0.0 if "neutral" in cells[2] else RULES["mobs"]["roles"][role]["xp"]
            out[re.sub(r"[^a-z]+", "_", name.replace("'", ""))] = share
    out["gutter_rats"] = RULES["mobs"]["roles"]["swarmer"]["xp"]
    return out


SHARES = role_shares()
UNKNOWN = set()


def pack_minutes(pack):
    """Minutes a pack takes. The first creature of a rare, elite or boss pack leads it; the others are normal."""
    if pack["tier"] == "neutral":
        return 0.0
    ranks = RULES["mobs"]["ranks"]
    names = pack["roster"].split("+")
    if pack["tier"] != "boss":
        UNKNOWN.update(n for n in names if n not in SHARES)
    shares = [SHARES.get(n, 1.0) for n in names]
    lead = {"rare": "rare", "elite": "rare", "boss": "boss"}.get(pack["tier"], "normal")
    followers = shares[1:] or shares
    units = shares[0] * ranks[lead]["xp"]
    if lead == "normal":
        units = sum(shares) / len(shares) * pack["count"]
    else:
        units += sum(followers) / len(followers) * (pack["count"] - 1)
    return units / RULES["levelling"]["campaign_kills_per_minute"]


def story():
    """The layouts in the order the story walks them."""
    layouts = {z["id"]: z for z in (json.loads(p.read_text()) for p in sorted((ROOT / "data/world/levels").glob("act*/*.json")))}
    order, zone = [], FIRST
    while zone in layouts and layouts[zone] not in order:
        order.append(layouts[zone])
        zone = layouts[zone]["markers"]["exit_next_zone"]
    return order


def pass_by(zone, floor, start, end):
    """Metres from the waypoint, rounded up, outside which no way leads from start to end."""
    gx, gy = plan.masks(zone)[:2]
    x, y = zone["markers"]["waypoint"]
    away = np.hypot(gx - x, gy - y)
    metres = 1
    while True:
        left = floor & (away > metres)
        if not left[start] or not left[end] or not plan.flood(left, start)[end]:
            return metres
        metres += 1


def walk(zone):
    """(minutes to the waypoint, minutes after it, metres within which everyone passes it, metres from it to a pack)."""
    floor = plan.masks(zone)[5]
    marks = zone["markers"]
    first, last = (plan.cell_of(zone, marks[k]) for k in ("player_spawn", "exit"))
    start, end = plan.geodesic(floor, first), plan.geodesic(floor, last)

    def along(pos):
        """How far along the way through a place is, in cells: more is further on."""
        r, c = plan.cell_of(zone, pos)
        rows, cols = np.nonzero(np.isfinite(start) & np.isfinite(end))
        best = np.argmin((rows - r) ** 2 + (cols - c) ** 2)
        return start[rows[best], cols[best]] - end[rows[best], cols[best]]

    at = along(marks["waypoint"])
    before = after = 0.0
    nearest = np.inf
    for pack in zone.get("packs", []):
        if along(pack["pos"]) <= at:
            before += pack_minutes(pack)
        else:
            after += pack_minutes(pack)
        if pack["tier"] != "neutral":
            nearest = min(nearest, float(np.hypot(*np.subtract(pack["pos"], marks["waypoint"]))) - pack["radius"])
    return before, after, pass_by(zone, floor, first, last), nearest


def tables():
    rows, legs, border_legs = [], [], []
    carried = 0.0
    zones = story()
    last_name = "Washed ashore"
    for zone in zones:
        name = zone["display_name"]
        if "town" in zone:
            legs.append((carried, last_name, name))
            border_legs.append(carried)
            carried, last_name = 0.0, name
            rows.append(f"| {name} (town) | - | - | - | - |")
            continue
        before, after, past, nearest = walk(zone)
        if past > SAVES_WITHIN:
            raise SystemExit(f"{name}: a hero can pass its waypoint {past} m away, but it saves within {SAVES_WITHIN} m")
        legs.append((carried + before, last_name, name))
        border_legs += [before, after]
        carried, last_name = after, name
        rows.append(f"| {name} | {before:.1f} min | {after:.1f} min | {past} m | {nearest:.0f} m |")
    end = zones[-1]["display_name"]
    legs.append((carried, end, "the end of the story"))
    lines = ["_Generated by `tools/design/save_gaps.py` from the zone layouts. Do not edit by hand._", "",
             "| Zone, in story order | Fighting before its waypoint | After it | Everyone passes it within | Nearest hostile "
             "pack to it |", "| --- | --- | --- | --- | --- |", *rows, "",
             "| | Longest stretch without a save | Average stretch |", "| --- | --- | --- |"]
    for what, minutes in (("Waypoints and towns only", [m for m, _, _ in legs]),
                          ("The same, and on entering a zone (**M**)", border_legs)):
        lines.append(f"| {what} | {max(minutes):.1f} min | {sum(minutes) / len(minutes):.1f} min |")
    if max(border_legs) > LONGEST:
        raise SystemExit(f"A stretch of {max(border_legs):.1f} min without a save; spec 0011 allows {LONGEST}")
    top = sorted(legs, reverse=True)[:3]
    lines += ["", "The longest with waypoints and towns only: " + "; ".join(f"{a} to {b}, {m:.1f} min" for m, a, b in top) + "."]
    return "\n".join(lines)


def main():
    text = tables()
    if UNKNOWN:
        raise SystemExit(f"Creatures the bestiary doesn't name: {sorted(UNKNOWN)}")
    if not {"--write", "--check"} & set(sys.argv):
        print(text)
        return
    old = SPEC.read_text()
    before, rest = old.split(MARK[0])
    new = before + MARK[0] + "\n" + text + "\n" + MARK[1] + rest.split(MARK[1])[1]
    if "--write" in sys.argv:
        SPEC.write_text(new)
    elif new != old:
        raise SystemExit("Spec 0011's tables are out of date. Run tools/design/save_gaps.py --write")


if __name__ == "__main__":
    main()
