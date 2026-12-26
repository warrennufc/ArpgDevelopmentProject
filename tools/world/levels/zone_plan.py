#!/usr/bin/env python3
"""Draw a zone's top-down level plan from its layout JSON and check the layout.

Usage: python3 tools/world/levels/zone_plan.py data/world/levels/act3/doirewood.json OUT.png

The walk mask uses the same rules as tools/world/levels/build_zone.gd: paths are
capsules, clearings are ellipses, pools cut holes, togher planks bridge pools.
Prints the checks (connectivity, path length, and the linear-route checks:
detour depth, pack gaps along the route, mob density, widest open ground) so the plan's numbers
come from the data, not from guesses. The linear-route rules are in
docs/world/levels/README.md ("One way through"). Needs numpy and Pillow.
"""
import heapq
import json
import math
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PX = 5  # pixels per metre (a small zone may ask for more with "plan_px")
MARGIN_L, MARGIN_T, MARGIN_R, MARGIN_B = 60, 70, 330, 60
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONT_B = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
TIER_COL = {
    "normal": (214, 70, 60),
    "rare": (232, 196, 60),
    "elite": (180, 90, 230),
    "neutral": (150, 190, 150),
    "ambusher": (90, 170, 220),
    "boss": (255, 120, 40),
}


def seg_dist(px, py, ax, ay, bx, by):
    abx, aby = bx - ax, by - ay
    t = ((px - ax) * abx + (py - ay) * aby) / max(abx * abx + aby * aby, 1e-9)
    t = np.clip(t, 0.0, 1.0)
    dx, dy = px - (ax + t * abx), py - (ay + t * aby)
    return np.sqrt(dx * dx + dy * dy), t


def in_polygon(gx, gy, poly):
    """Even-odd point-in-polygon on the grid (the sea's shoreline polygon)."""
    inside = np.zeros(gx.shape, bool)
    n = len(poly)
    for i in range(n):
        (ax, ay), (bx, by) = poly[i], poly[(i + 1) % n]
        cross = (ay > gy) != (by > gy)
        xint = ax + (gy - ay) * (bx - ax) / ((by - ay) if by != ay else 1e-9)
        inside ^= cross & (gx < xint)
    return inside


def masks(z):
    x0, y0, x1, y1 = z["bounds"]
    c = z["cell"]
    xs = np.arange(x0 + c / 2, x1, c)
    ys = np.arange(y0 + c / 2, y1, c)
    gx, gy = np.meshgrid(xs, ys)
    walk = np.zeros(gx.shape, bool)
    for p in z["paths"]:
        pts = p["points"]
        for a, b in zip(pts, pts[1:]):
            d, t = seg_dist(gx, gy, a[0], a[1], b[0], b[1])
            walk |= d <= (a[3] + (b[3] - a[3]) * t) / 2
    for cl in z["clearings"]:
        (cx, cy), (rx, ry) = cl["center"], cl["radii"]
        walk |= ((gx - cx) / rx) ** 2 + ((gy - cy) / ry) ** 2 <= 1
    pool = np.zeros(gx.shape, bool)
    for pl in z["pools"]:
        for cx, cy, r in pl["circles"]:
            pool |= (gx - cx) ** 2 + (gy - cy) ** 2 <= r * r
    if "sea" in z:
        # The open sea (Act 1 coast) is blocked water like a pool, with no crossings.
        pool |= in_polygon(gx, gy, z["sea"]["polygon"])
    plank = np.zeros(gx.shape, bool)
    for t in z["togher"]:
        d, _ = seg_dist(gx, gy, *t["from"], *t["to"])
        plank |= d <= t["width"] / 2
    floor = walk & (~pool | plank)
    return gx, gy, walk, pool, plank, floor


def cell_of(z, p):
    x0, y0 = z["bounds"][:2]
    return int((p[1] - y0) / z["cell"]), int((p[0] - x0) / z["cell"])


def flood(floor, start):
    seen = np.zeros(floor.shape, bool)
    q = deque([start])
    seen[start] = True
    h, w = floor.shape
    while q:
        r, c = q.popleft()
        for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            rr, cc = r + dr, c + dc
            if 0 <= rr < h and 0 <= cc < w and floor[rr, cc] and not seen[rr, cc]:
                seen[rr, cc] = True
                q.append((rr, cc))
    return seen


def bfs_dist(floor, start):
    h, w = floor.shape
    dist = np.full(floor.shape, -1, int)
    dist[start] = 0
    q = deque([start])
    while q:
        r, c = q.popleft()
        for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            rr, cc = r + dr, c + dc
            if 0 <= rr < h and 0 <= cc < w and floor[rr, cc] and dist[rr, cc] < 0:
                dist[rr, cc] = dist[r, c] + 1
                q.append((rr, cc))
    return dist


# Linear-route limits (docs/world/levels/README.md, "One way through"; M 2026-12-21).
# A layout may override them with a "linear" object (same keys), with a reason in _doc.
LINEAR = {
    # Furthest any walkable ground may lie off the route, in metres of walking.
    # A clearing's far corner or a short alcove stays inside it; a side branch
    # you have to walk back out of does not.
    "max_detour": 15.0,
    # Longest stretch of route with no pack, in metres. The first stretch after
    # the player spawn may be longer (a safe start): see max_opening.
    "max_pack_gap": 45.0,
    "max_opening": 60.0,
    # Mobs per 100 m of route, as a band.
    "min_mobs_per_100m": 18.0,
    "max_mobs_per_100m": 40.0,
    # Widest open ground: the diameter of the largest clear circle, in metres. Just
    # over one 32 m screen, so no fight sprawls past what the player can see.
    "max_open_width": 36.0,
}
SQRT2 = math.sqrt(2.0)


def geodesic(floor, start):
    """Walking distance in cells from start over the floor (8-way, diagonals cost sqrt 2)."""
    h, w = floor.shape
    dist = np.full(floor.shape, np.inf)
    dist[start] = 0.0
    heap = [(0.0, start)]
    steps = [(1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0),
             (1, 1, SQRT2), (1, -1, SQRT2), (-1, 1, SQRT2), (-1, -1, SQRT2)]
    while heap:
        d, (r, c) = heapq.heappop(heap)
        if d > dist[r, c]:
            continue
        for dr, dc, cost in steps:
            rr, cc = r + dr, c + dc
            if not (0 <= rr < h and 0 <= cc < w) or not floor[rr, cc]:
                continue
            if dr and dc and not (floor[r + dr, c] and floor[r, c + dc]):
                continue  # no corner cutting
            nd = d + cost
            if nd < dist[rr, cc]:
                dist[rr, cc] = nd
                heapq.heappush(heap, (nd, (rr, cc)))
    return dist


def label(mask):
    """4-connected components of a bool mask: (labels, count)."""
    lab = np.zeros(mask.shape, int)
    n = 0
    h, w = mask.shape
    for r0, c0 in zip(*np.nonzero(mask)):
        if lab[r0, c0]:
            continue
        n += 1
        lab[r0, c0] = n
        q = deque([(r0, c0)])
        while q:
            r, c = q.popleft()
            for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                rr, cc = r + dr, c + dc
                if 0 <= rr < h and 0 <= cc < w and mask[rr, cc] and not lab[rr, cc]:
                    lab[rr, cc] = n
                    q.append((rr, cc))
    return lab, n


def place_name(z, x, y):
    """The clearing or path a plan point lies in, for readable check output."""
    for cl in z["clearings"]:
        (cx, cy), (rx, ry) = cl["center"], cl["radii"]
        if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
            return cl.get("id", cl.get("name", "clearing"))
    best, name = 1e9, "?"
    for p in z["paths"]:
        for a, b in zip(p["points"], p["points"][1:]):
            d, _ = seg_dist(np.array(x), np.array(y), a[0], a[1], b[0], b[1])
            if float(d) < best:
                best, name = float(d), p.get("id", p.get("name", "path"))
    return name


def widest_open(z, reach):
    """Diameter in metres and centre of the largest circle of ground with nothing in it."""
    ground = np.pad(reach, 1)
    edge = np.zeros_like(ground)
    for step, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
        edge |= ~ground & np.roll(ground, step, axis)
    ey, ex = np.nonzero(edge)
    gy, gx = np.nonzero(ground)
    best, at = 0, 0
    for i in range(0, len(gy), 4000):
        near = ((gy[i:i + 4000, None] - ey) ** 2 + (gx[i:i + 4000, None] - ex) ** 2).min(axis=1)
        if near.max() > best:
            best, at = near.max(), i + int(near.argmax())
    c = z["cell"]
    # The padding shifts cells by one; an edge cell's near side is half a cell closer.
    width = max(2.0 * math.sqrt(best) - 1.0, 0.0) * c
    return width, z["bounds"][0] + (gx[at] - 0.5) * c, z["bounds"][1] + (gy[at] - 0.5) * c


def linear_route(z, floor, reach):
    """Detour, progress and the linear-route checks. Returns (ok, lines, detour_m)."""
    lim = dict(LINEAR, **z.get("linear", {}))
    c = z["cell"]
    ent = cell_of(z, z["markers"]["player_spawn"])
    ext = cell_of(z, z["markers"]["exit"])
    de = geodesic(floor, ent)
    dx = geodesic(floor, ext)
    length = de[ext]
    out, ok = [], True
    if not np.isfinite(length):
        return False, ["LINEAR: exit not reachable, route checks skipped"], None
    # Detour: how far a cell lies off the shortest route, as one-way walking.
    # A dead end of depth k costs 2k extra to visit, so detour = k there.
    detour = np.where(reach, (de + dx - length) / 2.0 * c, np.nan)
    worst = float(np.nanmax(detour))
    out.append(f"route length entrance->exit (geodesic): {length * c:.0f} m")
    over = reach & (detour > lim["max_detour"])
    lab, n = label(over)
    rows = []
    if n:
        gx0, gy0 = z["bounds"][:2]
        for i in range(1, n + 1):
            cells = lab == i
            area = cells.sum() * c * c
            if area < 4:
                continue
            k = np.nanargmax(np.where(cells, detour, np.nan))
            r, col = np.unravel_index(k, cells.shape)
            x, y = gx0 + (col + 0.5) * c, gy0 + (r + 0.5) * c
            rows.append((float(detour[r, col]), area, place_name(z, x, y), x, y))
    if rows:
        ok = False
        out.append(f"DEAD ENDS: {len(rows)} area(s) lie more than {lim['max_detour']:.0f} m off the route:")
        for dep, area, name, x, y in sorted(rows, reverse=True):
            out.append(f"  - {name}: {dep:.0f} m deep, {area:.0f} m2 (deepest at {x:.0f}, {y:.0f})")
    out.append(f"deepest ground off the route: {worst:.0f} m (limit {lim['max_detour']:.0f})")
    # Packs along the route.
    prog = []
    for p in z["packs"]:
        r_, c_ = cell_of(z, p["pos"])
        win = (slice(max(r_ - 3, 0), r_ + 4), slice(max(c_ - 3, 0), c_ + 4))
        dd = detour[win]
        if not np.isfinite(dd).any():
            continue
        k = np.nanargmin(dd)
        rr, cc = np.unravel_index(k, dd.shape)
        rr += win[0].start
        cc += win[1].start
        pd = float(detour[rr, cc])
        prog.append(((de[rr, cc] - dx[rr, cc] + length) / 2.0 * c, p))
        if pd > lim["max_detour"]:
            ok = False
            out.append(f"PACK OFF ROUTE: {p['id']} is {pd:.0f} m off the route")
    prog.sort(key=lambda t: t[0])
    marks = [0.0] + [t[0] for t in prog] + [length * c]
    gaps = list(zip(marks, marks[1:]))
    if gaps:
        a, b = gaps[0]
        if b - a > lim["max_opening"]:
            ok = False
            out.append(f"PACK GAP: {b - a:.0f} m from the spawn to the first pack (limit {lim['max_opening']:.0f})")
        for a, b in gaps[1:]:
            if b - a > lim["max_pack_gap"]:
                ok = False
                out.append(f"PACK GAP: {b - a:.0f} m with no pack between {a:.0f} m and {b:.0f} m along the route")
    widest = max((b - a for a, b in gaps[1:]), default=0.0)
    out.append(f"widest gap between packs along the route: {widest:.0f} m (limit {lim['max_pack_gap']:.0f})")
    mobs = sum(p["count"] for _, p in prog)
    per = 100.0 * mobs / max(length * c, 1.0)
    out.append(f"mob density: {per:.0f} per 100 m of route (band {lim['min_mobs_per_100m']:.0f}-{lim['max_mobs_per_100m']:.0f})")
    if not lim["min_mobs_per_100m"] <= per <= lim["max_mobs_per_100m"]:
        ok = False
        out.append("MOB DENSITY OUT OF BAND")
    wide, x, y = widest_open(z, reach)
    out.append(f"widest open ground: {wide:.0f} m at {place_name(z, x, y)} (limit {lim['max_open_width']:.0f})")
    if wide > lim["max_open_width"]:
        ok = False
        out.append("SPRAWLING GROUND: break it up with cover, water or walls")
    return ok, out, detour


# Town limits (docs/world/levels/README.md, "Towns"; PROPOSED). A town may override
# them with a "limits" object inside its "town" object.
TOWN = {
    # Every service is a short walk from where the hero arrives by waypoint.
    "max_service_walk": 40.0,
    # Walking straight through, entrance to exit.
    "max_through_walk": 150.0,
}


def town_checks(z, floor, reach):
    """A town is a hub: everything close to the waypoint, nothing to fight."""
    lim = dict(TOWN, **z["town"].get("limits", {}))
    c, mk = z["cell"], z["markers"]
    out, ok = [], True
    if z["packs"]:
        ok = False
        out.append(f"PACKS IN TOWN: {len(z['packs'])}")
    from_wp = geodesic(floor, cell_of(z, mk["waypoint"]))
    through = geodesic(floor, cell_of(z, mk["entrance"]))[cell_of(z, mk["exit"])] * c
    out.append(f"walk entrance->exit: {through:.0f} m (limit {lim['max_through_walk']:.0f})")
    ok &= bool(through <= lim["max_through_walk"])
    worst = 0.0
    for s in z["town"]["services"]:
        r_, c_ = cell_of(z, s["pos"])
        # A keeper may stand behind a bench: the hero needs floor within 2 m.
        near = from_wp[max(r_ - 2, 0):r_ + 3, max(c_ - 2, 0):c_ + 3]
        walk = float(near.min()) * c
        if not np.isfinite(walk):
            ok = False
            out.append(f"SERVICE NOT REACHABLE: {s['id']}")
            continue
        worst = max(worst, walk)
        if walk > lim["max_service_walk"]:
            ok = False
            out.append(f"SERVICE TOO FAR: {s['id']} is {walk:.0f} m from the waypoint")
    n_open = sum(1 for s in z["town"]["services"] if s["open"])
    out.append(f"services: {n_open} open, {len(z['town']['services']) - n_open} waiting for a rescue")
    out.append(f"furthest service from the waypoint: {worst:.0f} m (limit {lim['max_service_walk']:.0f})")
    return ok, out, None


def checks(z, floor):
    out = []
    ent = cell_of(z, z["markers"]["player_spawn"])
    reach = flood(floor, ent)
    ok = True
    for name in ("entrance", "waypoint", "exit"):
        r = reach[cell_of(z, z["markers"][name])]
        ok &= bool(r)
        out.append(f"{name} reachable: {bool(r)}")
    for p in z["packs"]:
        r_, c_ = cell_of(z, p["pos"])
        # an ambusher waits in a pool: it only has to touch reachable ground
        k = 3 if p["tier"] == "ambusher" else 0
        r = reach[max(r_ - k, 0):r_ + k + 1, max(c_ - k, 0):c_ + k + 1].any()
        ok &= bool(r)
        if not r:
            out.append(f"PACK NOT REACHABLE: {p['id']}")
    main = sum(
        math.dist(a[:2], b[:2])
        for p in z["paths"] if p["main"]
        for a, b in zip(p["points"], p["points"][1:])
    )
    out.append(f"main road polyline length (excl. clearings): {main:.0f} m")
    d = bfs_dist(floor, ent)
    ex = d[cell_of(z, z["markers"]["exit"])]
    out.append(f"walk distance entrance->exit on the mask (8-way steps): ~{ex * z['cell']:.0f} m")
    area = floor.sum() * z["cell"] ** 2
    x0, y0, x1, y1 = z["bounds"]
    out.append(f"walkable area: {area:.0f} m2 ({100 * area / ((x1 - x0) * (y1 - y0)):.0f}% of bounds)")
    mobs = sum(p["count"] for p in z["packs"])
    out.append(f"packs: {len(z['packs'])}, mobs: {mobs}")
    route_checks = town_checks if "town" in z else linear_route
    lok, lout, detour = route_checks(z, floor, reach)
    out += lout
    return ok and lok, out, detour


def to_px(z, x, y):
    x0, y0, x1, y1 = z["bounds"]
    return MARGIN_L + (x - x0) * PX, MARGIN_T + (y1 - y) * PX


def draw(z, gx, gy, walk, pool, plank, floor, out_png, lines, detour=None):
    x0, y0, x1, y1 = z["bounds"]
    W = MARGIN_L + (x1 - x0) * PX + MARGIN_R
    H = MARGIN_T + (y1 - y0) * PX + MARGIN_B
    img = Image.new("RGB", (int(W), int(H)), (24, 24, 28))
    # base map, one pixel per cell then scaled up
    rgb = np.zeros(floor.shape + (3,), np.uint8)
    rgb[:] = tuple(z.get("plan_blocked_rgb", (28, 44, 32)))  # blocked (wood, or city plots)
    rgb[walk] = (126, 110, 84)  # walkable ground
    rgb[walk & pool & ~plank] = (20, 26, 40)  # black pools
    rgb[pool & ~walk] = (20, 26, 40)
    rgb[plank & walk] = (150, 112, 70)  # togher planks
    if detour is not None:
        # dead ends: ground further off the route than the linear limit
        lim = dict(LINEAR, **z.get("linear", {}))["max_detour"]
        dead = floor & (np.nan_to_num(detour, nan=0.0) > lim)
        rgb[dead] = (176, 52, 44)
    base = Image.fromarray(rgb[::-1]).resize(((x1 - x0) * PX, (y1 - y0) * PX), Image.NEAREST)
    img.paste(base, (MARGIN_L, MARGIN_T))
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT, 13)
    fs = ImageFont.truetype(FONT, 11)
    fb = ImageFont.truetype(FONT_B, 15)
    ft = ImageFont.truetype(FONT_B, 22)
    # 10 m grid
    for x in range(x0, x1 + 1, 10):
        a = to_px(z, x, y0)
        b = to_px(z, x, y1)
        d.line([a, b], fill=(60, 66, 70) if x % 50 else (95, 100, 105), width=1)
        if x % 20 == 0:
            d.text((a[0] - 8, a[1] + 4), f"{x}", font=fs, fill=(170, 170, 170))
    for y in range(y0, y1 + 1, 10):
        a = to_px(z, x0, y)
        b = to_px(z, x1, y)
        d.line([a, b], fill=(60, 66, 70) if y % 50 else (95, 100, 105), width=1)
        if y % 20 == 0:
            d.text((a[0] - 30, a[1] - 7), f"{y}", font=fs, fill=(170, 170, 170))
    # main road centre line
    for p in z["paths"]:
        pts = [to_px(z, q[0], q[1]) for q in p["points"]]
        side = not p["main"]
        d.line(pts, fill=(200, 190, 150) if not side else (150, 170, 200), width=2)
    # one-screen footprint at the waypoint (ortho size 18, 16:9, yaw 45, pitch 35.264)
    wx, wy = z["markers"]["waypoint"]
    w_half, d_half = 32.0 / 2, 18.0 / math.sin(math.radians(35.264)) / 2
    r_ax = (math.cos(math.radians(45)), math.sin(math.radians(45)))  # screen right -> NE
    f_ax = (-r_ax[0], r_ax[1])  # screen up -> NW
    corners = []
    for sr, sf in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        cx = wx + sr * w_half * r_ax[0] + sf * d_half * f_ax[0]
        cy = wy + sr * w_half * r_ax[1] + sf * d_half * f_ax[1]
        corners.append(to_px(z, cx, cy))
    d.line(corners + [corners[0]], fill=(120, 200, 230), width=2)
    lab = to_px(z, wx + 2, wy + 24)
    d.text(lab, "one screen at the game camera\n(32 x 31 m of ground)", font=fs, fill=(120, 200, 230))
    # city walls and mural towers (Act 4)
    city = z.get("city", {})
    for wall in city.get("walls", []):
        pts = [to_px(z, *q) for q in wall["points"]]
        d.line(pts, fill=(150, 146, 140), width=int(wall["thickness"] * PX))
    for tx, ty in city.get("towers", []):
        x, y = to_px(z, tx, ty)
        d.ellipse([x - 3.5 * PX, y - 3.5 * PX, x + 3.5 * PX, y + 3.5 * PX], fill=(150, 146, 140))
    # houses and field walls (Ballywrack, Dunkeel)
    clachan = z.get("ballywrack") or z.get("dunkeel") or z.get("kilfarrow", {})
    for cabin in clachan.get("cabins", []):
        cx, cy = cabin["pos"]
        fx, fy = cabin["face"][0] - cx, cabin["face"][1] - cy
        far = math.hypot(fx, fy)
        fx, fy = fx / far, fy / far
        half_l, half_w = cabin["size"][0] / 2, cabin["size"][1] / 2
        shape = [
            to_px(z, cx - fy * half_l * i + fx * half_w * j, cy + fx * half_l * i + fy * half_w * j)
            for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))
        ]
        lit = (196, 128, 70) if cabin["lit"] else (112, 104, 92)
        d.polygon(shape, fill=lit, outline=(30, 28, 26))
        d.text(to_px(z, cx - 2.5, cy + 0.6), cabin["id"].replace("_", " "), font=fs, fill=(245, 240, 230))
    for wall in clachan.get("walls", []):
        d.line([to_px(z, *wall[:2]), to_px(z, *wall[2:4])], fill=(150, 146, 140), width=4)
    # big standing things a layout wants on its plan: a tower's ring, a cliff, a hull
    for sh in z.get("plan_shapes", []):
        if sh["kind"] == "ring":
            x, y = to_px(z, *sh["pos"])
            r = sh["r"] * PX
            # gap_deg is measured anticlockwise from east; Pillow's arcs run clockwise
            a0, a1 = sh.get("gap_deg", [0, 0])
            d.arc([x - r, y - r, x + r, y + r], -a0, 360 - a1, fill=(150, 146, 140), width=int(sh["width"] * PX))
            at = (x - r, y - r - 18)
        else:
            pts = [to_px(z, *q) for q in sh["points"]]
            d.line(pts, fill=(150, 146, 140), width=int(sh["width"] * PX), joint="curve")
            mid = pts[len(pts) // 2]
            at = (mid[0] - 120, mid[1] - 24)
        d.text(at, sh.get("label", ""), font=fs, fill=(200, 196, 188))
    # chokepoints: listed in the layout, or Doirewood's plashing gap
    chokes = z.get("chokepoints")
    if chokes is None:
        chokes = []
        for name, label in (("plashing_gap", "plashing gap 2.6 m"),):
            p = [q for q in z["paths"] if q["name"] == name][0]["points"]
            chokes.append({"pos": [(p[0][0] + p[1][0]) / 2, (p[0][1] + p[1][1]) / 2], "label": label, "dx": -130})
    for ch in chokes:
        m = to_px(z, *ch["pos"])
        d.rectangle([m[0] - 12, m[1] - 12, m[0] + 12, m[1] + 12], outline=(120, 230, 255), width=3)
        d.text((m[0] + ch.get("dx", 15), m[1] + 4), ch["label"], font=f, fill=(120, 230, 255))
    for t in z["togher"]:
        m = to_px(z, (t["from"][0] + t["to"][0]) / 2, (t["from"][1] + t["to"][1]) / 2)
        d.rectangle([m[0] - 8, m[1] - 8, m[0] + 8, m[1] + 8], outline=(120, 230, 255), width=2)
    # landmarks
    for lm in z["landmarks"]:
        x, y = to_px(z, *lm["pos"])
        d.rectangle([x - 4, y - 4, x + 4, y + 4], fill=(235, 235, 235), outline=(0, 0, 0))
        d.text((x + 6, y - 6), lm["id"].replace("_", " "), font=fs, fill=(235, 235, 235))
    # packs
    for i, p in enumerate(z["packs"], 1):
        x, y = to_px(z, *p["pos"])
        col = TIER_COL[p["tier"]]
        r = max(p["radius"], 1.5) * PX
        d.ellipse([x - r, y - r, x + r, y + r], outline=col, width=3)
        d.text((x - 6, y - 8), f"{i}", font=fb, fill=col)
    # town services (gold: open, grey: waiting for a rescue) and folk
    town = z.get("town", {"services": [], "folk": []})
    for fk in town["folk"]:
        x, y = to_px(z, *fk["pos"])
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(150, 200, 170))
    for i, s in enumerate(town["services"], 1):
        x, y = to_px(z, *s["pos"])
        col = (240, 200, 90) if s["open"] else (170, 170, 178)
        d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=(30, 28, 28), outline=col, width=2)
        d.text((x - 4, y - 9), f"{i}", font=fb, fill=col)
    # markers
    nxt = z["markers"]["exit_next_zone"].split("_", 1)[-1].replace("_", " ").title()
    for key, col, txt in (("entrance", (120, 220, 255), "ENTRANCE"), ("waypoint", (255, 160, 70), "WAYPOINT + SAVE"), ("exit", (120, 255, 160), f"EXIT to {nxt}")):
        x, y = to_px(z, *z["markers"][key])
        tx = x + 13 if key != "exit" else x - 150
        d.polygon([(x, y - 11), (x + 11, y), (x, y + 11), (x - 11, y)], fill=col, outline=(0, 0, 0))
        d.text((tx, y - 26), txt, font=fb, fill=col)
    for cl in z["clearings"]:
        x, y = to_px(z, cl["center"][0], cl["center"][1] + cl["radii"][1])
        rx, ry = cl["radii"]
        d.text((x - 40, y - 18), f"{cl['name'].replace('_', ' ')} {2 * rx}x{2 * ry} m", font=f, fill=(250, 245, 220))
    # title and legend
    d.text((MARGIN_L, 18), f"{z['display_name']} (Act {z['act']}) level plan, {x1 - x0} x {y1 - y0} m, north up, 10 m grid", font=ft, fill=(240, 240, 240))
    lx = MARGIN_L + (x1 - x0) * PX + 20
    ly = MARGIN_T
    legend = [(tuple(c), t) for c, t in z.get("plan_legend", [])] or [
        ((126, 110, 84), "walkable ground (paths, clearings)"),
        ((28, 44, 32), "dense oak/holly wood on raised banks (blocked)"),
        ((20, 26, 40), "black pools (blocked, Bog Body heals)"),
        ((150, 112, 70), "togher planks (1.5-1.7 m wide)"),
    ]
    for col, txt in legend:
        d.rectangle([lx, ly, lx + 16, ly + 16], fill=col, outline=(200, 200, 200))
        d.text((lx + 22, ly), txt, font=fs, fill=(220, 220, 220))
        ly += 22
    d.rectangle([lx, ly, lx + 16, ly + 16], outline=(120, 230, 255), width=3)
    d.text((lx + 22, ly), "chokepoint", font=fs, fill=(220, 220, 220))
    ly += 22
    tiers = {p["tier"] for p in z["packs"]}
    for tier, col in TIER_COL.items() if "town" not in z else ():
        if tier == "boss" and tier not in tiers:
            continue
        d.ellipse([lx, ly, lx + 16, ly + 16], outline=col, width=3)
        d.text((lx + 22, ly), f"pack: {tier}", font=fs, fill=(220, 220, 220))
        ly += 22
    ly += 8
    d.text((lx, ly), "Packs" if "town" not in z else "Services", font=fb, fill=(240, 240, 240))
    ly += 20
    for i, s in enumerate(town["services"], 1):
        col = (240, 200, 90) if s["open"] else (170, 170, 178)
        txt = f"{i:>2} {s['id']}: {s['service']}".replace("_", " ")
        d.text((lx, ly), txt + ("" if s["open"] else " (rescue)"), font=fs, fill=col)
        ly += 16
    for i, p in enumerate(z["packs"], 1):
        d.text((lx, ly), f"{i:>2} {p['roster'].replace('_', ' ')} x{p['count']}", font=fs, fill=TIER_COL[p["tier"]])
        ly += 16
    ly += 10
    d.text((lx, ly), "Checks (from the data)", font=fb, fill=(240, 240, 240))
    ly += 20
    for ln in lines:
        for chunk in [ln[i:i + 44] for i in range(0, len(ln), 44)]:
            d.text((lx, ly), chunk, font=fs, fill=(200, 200, 200))
            ly += 15
    # scale bar
    sx, sy = to_px(z, x0 + 5, y0 + 4)
    d.rectangle([sx, sy, sx + 20 * PX, sy + 6], fill=(240, 240, 240))
    d.text((sx, sy - 16), "20 m", font=f, fill=(240, 240, 240))
    img.save(out_png)


def main():
    global PX
    z = json.load(open(sys.argv[1]))
    PX = int(z.get("plan_px", PX))
    gx, gy, walk, pool, plank, floor = masks(z)
    ok, lines, detour = checks(z, floor)
    print("\n".join(lines))
    draw(z, gx, gy, walk, pool, plank, floor, sys.argv[2], lines, detour)
    if not ok:
        print("LAYOUT CHECK FAILED")
        sys.exit(1)


if __name__ == "__main__":
    main()
