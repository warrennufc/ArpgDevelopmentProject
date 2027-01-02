"""Build the Shellback Crab: a giant shore crab with a wreck's hatch cover wedged on its back.

    python docs/art/blender/creatures/build_shellback_crab.py [--side 2048] [OUT.glb]
    python docs/art/blender/unpack_textures.py assets/models/creatures/shellback_crab/shellback_crab.glb

Everything is made here, from nothing: original work. Same result every run. Body facts come from
the common shore crab, Carcinus maenas (five teeth each side of the shell's front edge and three
blunt lobes between the eyes, flattened legs, one claw with blunt crushing teeth and one with
sharp ones) and the cover from ship's hatches (planks under iron straps, a raised edge, a ring).

The rig is the game's own: shellback_crab_rig.json, written by tools/animation/dump_creature_rig.gd.
Run that again if data/animation/shellback_crab.tres changes. Each hard segment hangs on one bone,
as a crab's armour does, and a ball of pale joint skin turns inside the next segment's collar.
See loft_kit.py for how a part is modelled and painted.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from loft_kit import (Part, atlas_uv, armature, export, gather, limb, material, mix, noise,  # noqa: E402
                      pack, paint_patch, part_tangents, picture, skinned, smooth, tube)

ROOT = HERE.parents[3]
NAME = "shellback_crab"
OUT = ROOT / "assets/models/creatures" / NAME / f"{NAME}.glb"

# Colours, sRGB. Three value groups: dark wet shell, mid wood, pale claw faces and joints.
SHELL_DARK = (0.076, 0.1, 0.1)
SHELL = (0.145, 0.188, 0.172)
SHELL_OLIVE = (0.24, 0.245, 0.165)
SHELL_PLUM = (0.205, 0.16, 0.18)
PALE = (0.64, 0.625, 0.52)
PALE_GREEN = (0.44, 0.475, 0.385)
SKIN = (0.42, 0.385, 0.355)
TIP = (0.06, 0.062, 0.075)
WOOD = (0.415, 0.38, 0.305)
WOOD_GREY = (0.6, 0.57, 0.505)
WOOD_WET = (0.215, 0.185, 0.16)
WOOD_TORN = (0.52, 0.47, 0.385)
ALGAE = (0.27, 0.315, 0.2)
IRON = (0.118, 0.11, 0.1)
RUST = (0.17, 0.13, 0.115)
BARNACLE = (0.46, 0.455, 0.41)
WEED = (0.115, 0.115, 0.06)
WEED_PALE = (0.2, 0.19, 0.105)
ROPE = (0.42, 0.4, 0.335)


# --- places --------------------------------------------------------------------------------------

def load_rig():
    rig = json.loads((HERE / f"{NAME}_rig.json").read_text())
    rests = {}
    for bone in rig["bones"]:
        origin, x, y, z = (np.array(v) for v in bone["rest"])
        place = np.eye(4)
        place[:3, 0], place[:3, 1], place[:3, 2], place[:3, 3] = x, y, z, origin
        # Six decimals in the json: square the axes up again.
        left, _, right = np.linalg.svd(place[:3, :3])
        place[:3, :3] = left @ right
        rests[bone["name"]] = place
    return rig, rests


def at(x=0.0, y=0.0, z=0.0, turn=(0, 0, 0), size=1.0):
    """A place in the creature's frame: turn in degrees about x, y, z (x first), then a shift."""
    a, b, c = np.radians(turn)
    rx = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    ry = np.array([[math.cos(b), 0, math.sin(b)], [0, 1, 0], [-math.sin(b), 0, math.cos(b)]])
    rz = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    place = np.eye(4)
    place[:3, :3] = ry @ rz @ rx @ np.diag(np.broadcast_to(size, 3).astype(float))
    place[:3, 3] = x, y, z
    return place


# Godot's Basis.from_euler(0.07, 0.05, -0.03) at (0, 0.75, 0.02): how the cover sits.
SEAT = at(0.0, 0.75, 0.02, np.degrees([0.07, 0.05, -0.03]))


# --- paint ---------------------------------------------------------------------------------------

def strokes(k, look, size=0.06, amount=0.12, seed=3):
    """Broad dabs lighter and darker, and light on what stands proud, dark in what lies deep."""
    dab = noise(look.p, (size, size * 2.2, size), seed) * 0.65 + noise(look.p, size * 0.4, seed + 1) * 0.35
    light = 1 + amount * dab
    light = light + np.clip(look.wide * 9, -0.3, 0.22) + np.clip(look.fine * 60, -0.3, 0.3)
    return k * np.clip(light, 0.35, 1.6)[..., None]


def shell_colour(look, dark=0.0, seed=0):
    """Wet shell: blue-black, teal, patches of olive and plum."""
    big = noise(look.p, 0.16, seed + 5)
    k = mix(SHELL_DARK, SHELL, smooth(-0.55, 0.5, big - dark))
    k = mix(k, SHELL_OLIVE, 0.75 * smooth(0.1, 0.55, noise(look.p, 0.12, seed + 9)))
    return mix(k, SHELL_PLUM, 0.6 * smooth(0.15, 0.6, noise(look.p, 0.14, seed + 13)))


def speckle(k, look, seed=0, size=0.022, share=0.45):
    """The pale freckles of a shore crab, few and as big as a thumb."""
    spot = smooth(0.52, 0.72, noise(look.p, size, seed + 21))
    return mix(k, PALE_GREEN, share * spot * smooth(-0.1, 0.5, noise(look.p, 0.1, seed + 23)))


def paint_merus(look):
    # Upper edge dark, belly side paler, a pale collar where the knee turns.
    k = shell_colour(look, 0.15, 1)
    k = mix(k, PALE_GREEN, 0.55 * smooth(0.1, -0.06, look.z + 0.02 * noise(look.p, 0.05, 4)))
    k = speckle(k, look, 1)
    collar = smooth(0.545, 0.6, look.y + 0.016 * noise(look.p, 0.03, 7))
    k = mix(k, PALE, 0.8 * collar)
    k = mix(k, SHELL_DARK, 0.6 * smooth(0.09, 0.0, look.y))
    return strokes(k, look), 0.42 + 0.25 * collar, 0.0


def paint_shin(look):
    k = shell_colour(look, 0.1, 2)
    k = mix(k, PALE_GREEN, 0.5 * smooth(0.05, -0.05, look.z + 0.02 * noise(look.p, 0.05, 4)))
    k = speckle(k, look, 2)
    wrist = smooth(0.15, 0.185, look.y) * smooth(0.235, 0.205, look.y)
    skin = np.maximum(smooth(-0.005, -0.045, look.y + 1.3 * look.z), 0.4 * wrist)
    k = mix(k, SKIN, skin)
    collar = smooth(0.5, 0.57, look.y + 0.015 * noise(look.p, 0.03, 7))
    k = mix(k, PALE_GREEN, 0.4 * collar)
    return strokes(k, look), 0.42 + 0.3 * np.maximum(skin, collar), 0.0


def paint_dactyl(look):
    k = mix(SKIN, SHELL, smooth(-0.02, 0.04, look.y))
    k = mix(k, TIP, smooth(0.1, 0.24, look.y + 0.03 * noise(look.p, 0.03, 2)))
    groove = np.cos(4 * np.pi * look.u) ** 2
    k = k * (0.86 + 0.25 * groove)[..., None]
    return strokes(k, look), 0.4, 0.0


def paint_coxa(look):
    k = mix(SHELL_DARK, PALE_GREEN, 0.35 + 0.3 * noise(look.p, 0.05, 3))
    k = mix(k, SKIN, smooth(0.23, 0.265, look.y))
    return strokes(k, look) * 0.8, 0.55, 0.0


def paint_hull(look):
    side = np.hypot(look.x, look.z)
    k = shell_colour(look, 0.1, 3)
    k = speckle(k, look, 3, 0.03, 0.6)
    # Teeth and front edge catch the light; the belly is bone pale, darker to the back.
    edge = smooth(0.585, 0.612, look.y) * smooth(0.665, 0.63, look.y) * smooth(0.0, -0.25, look.z)
    k = mix(k, PALE_GREEN, 0.75 * edge * smooth(0.002, 0.016, look.wide))
    below = smooth(0.59, 0.55, look.y + 0.012 * noise(look.p, 0.05, 5))
    belly = mix(PALE_GREEN, PALE, smooth(-0.3, 0.4, noise(look.p, 0.11, 8)))
    belly = mix(belly, SHELL_PLUM, 0.4 * smooth(0.0, 0.5, noise(look.p, 0.09, 31)))
    k = mix(k, belly, below * 0.8)
    k = mix(k, SHELL_DARK, 0.5 * below * smooth(0.45, 0.36, look.y))
    under = smooth(0.625, 0.69, look.y) * smooth(0.72, 0.56, side)
    return strokes(k, look) * (1 - 0.6 * under)[..., None], 0.4 + 0.25 * below, 0.0


def paint_mouth(look):
    k = mix(PALE, PALE_GREEN, 0.5 + 0.5 * noise(look.p, 0.05, 2))
    k = mix(k, SHELL, 0.6 * smooth(0.55, 0.8, look.v))
    return strokes(k, look, 0.04) * 0.85, 0.55, 0.0


def claw_colour(look, top, seed):
    """Dark mottled back, pale face, broken edge between: a raised claw shows its pale side."""
    edge = look.x + 0.03 * noise(look.p, 0.05, seed) + 0.012 * noise(look.p, 0.018, seed + 1)
    back = smooth(top + 0.05, top - 0.035, edge)
    face = mix(PALE, PALE_GREEN, 0.6 * smooth(-0.2, 0.6, noise(look.p, 0.1, seed + 2)))
    face = mix(face, SKIN, 0.5 * smooth(0.1, 0.6, noise(look.p, 0.085, seed + 31)))
    shell = speckle(shell_colour(look, 0.0, seed), look, seed, 0.03, 0.6)
    shell = mix(shell, PALE_GREEN, 0.2)
    return mix(face, shell, back), back


def paint_arm(look):
    k, back = claw_colour(look, -0.062, 4)
    k = mix(k, PALE, 0.8 * smooth(0.27, 0.32, look.y))
    k = mix(k, SKIN, smooth(0.03, -0.02, look.y))
    return strokes(k, look), 0.6 - 0.18 * back, 0.0


def palm_painter(length, seed):
    def paint(look):
        k, back = claw_colour(look, -0.098, seed)
        k = mix(k, SKIN, smooth(0.01, -0.03, look.y))
        tip = smooth(0.66, 0.78, look.y / length + 0.05 * noise(look.p, 0.04, seed + 3))
        k = mix(k, TIP, tip)
        return strokes(k, look), 0.58 - 0.18 * np.maximum(back, tip), 0.0
    return paint


def finger_painter(length, seed):
    def paint(look):
        k, back = claw_colour(look, -0.06, seed)
        tip = smooth(0.5, 0.62, look.y / length + 0.05 * noise(look.p, 0.04, seed + 3))
        k = mix(k, TIP, tip)
        k = mix(k, SKIN, smooth(0.16, 0.12, look.y))
        return strokes(k, look), 0.5 - 0.1 * tip, 0.0
    return paint


def paint_tooth(look):
    k = mix(TIP, PALE, smooth(0.15, 0.5, look.v))
    return strokes(k, look, 0.02), 0.35, 0.0


def paint_spine(look):
    return strokes(mix(SHELL, PALE, smooth(0.15, 0.6, look.v)), look, 0.03), 0.45, 0.0


def paint_stalk(look):
    return strokes(mix(SHELL, PALE_GREEN, smooth(0.3, 0.8, look.v)), look, 0.03), 0.4, 0.0


def paint_hood(look):
    return strokes(shell_colour(look, 0.2, 6), look, 0.03), 0.4, 0.0


def grain(look, seed):
    """Long fibres, cracks along them, a few knots. Returns height 0..1 and cracks 0..1."""
    fibre = noise(look.p, (0.35, 0.012, 0.012), seed) * 0.6 + noise(look.p, (0.2, 0.03, 0.026), seed + 1) * 0.4
    crack = smooth(0.0, 0.1, np.abs(noise(look.p, (0.5, 0.034, 0.032), seed + 2)))
    return fibre, 1 - crack


def plank_painter(seed, half, tone, green):
    def paint(look):
        fibre, crack = grain(look, seed)
        k = mix(WOOD, WOOD_GREY, smooth(-0.5, 0.7, fibre * 0.5 + tone + 0.5 * noise(look.p, (0.4, 0.08, 0.08), seed + 4)))
        k = mix(k, WOOD_WET, 0.5 * smooth(-0.1, 0.9, noise(look.p, (0.3, 0.12, 0.12), seed + 6) - tone * 0.5))
        k = mix(k, ALGAE, green * smooth(-0.1, 0.5, noise(look.p, (0.22, 0.1, 0.1), seed + 8)))
        k = k * (1 - 0.55 * crack)[..., None]
        edge = np.maximum(smooth(0.03, 0.045, np.abs(look.y)), smooth(0.07, 0.085, np.abs(look.z)))
        k = k * (1 - 0.3 * edge * smooth(0.02, -0.04, look.y))[..., None]
        # Worn arrises, and fresh pale wood where the plank broke.
        k = mix(k, WOOD_GREY, 0.55 * smooth(0.0015, 0.006, look.wide))
        torn = smooth(0.94, 0.985, np.abs(look.v * 2 - 1))
        k = mix(k, WOOD_TORN, 0.75 * torn)
        k = mix(k, WOOD_WET, 0.85 * smooth(0.99, 1.0, np.abs(look.v * 2 - 1)))
        k = k * (1 - 0.35 * torn)[..., None]  # thin splinters stand proud: strokes() would whiten them
        return strokes(k, look, 0.09, 0.14), 0.82 - 0.2 * crack, 0.0
    return paint


def paint_coaming(look):
    k, rough, _ = plank_painter(61, 0.5, -0.35, 0.45)(look)
    return np.asarray(k) * 0.8, rough, 0.0


def paint_iron(look):
    rust = smooth(-0.1, 0.5, noise(look.p, 0.07, 41)) * 0.75
    k = mix(IRON, RUST, rust)
    k = mix(k, (0.25, 0.26, 0.265), 0.45 * smooth(0.001, 0.004, look.wide + look.fine))
    return strokes(k, look, 0.05, 0.2), 0.5 + 0.35 * rust, 0.15 * (1 - rust)


def paint_rope(look):
    lay = 0.5 + 0.5 * np.cos(2 * np.pi * (3 * look.u + 26 * look.v))
    k = mix(ROPE, ALGAE, 0.5 * smooth(0.0, 0.6, noise(look.p, 0.09, 44)))
    k = mix(k, WOOD_WET, 0.35)
    return strokes(k, look, 0.05) * (0.78 + 0.32 * lay)[..., None], 0.9, 0.0


def paint_weed(look):
    k = mix(WEED, WEED_PALE, smooth(0.45, 1.0, look.v) * 0.8 + 0.15 * noise(look.p, 0.04, 46))
    rib = smooth(0.25, 0.0, np.abs(np.cos(2 * np.pi * look.u)))
    return strokes(mix(k, WEED_PALE, 0.5 * rib), look, 0.05), 0.35, 0.0


def paint_barnacle(look):
    ribs = 0.5 + 0.5 * np.cos(12 * np.pi * look.u)
    k = mix(BARNACLE, PALE_GREEN, 0.6 * smooth(0.3, 0.0, look.v)) * (0.95 + 0.05 * ribs)[..., None]
    k = mix(k, TIP, smooth(0.66, 0.78, look.v))
    return strokes(k, look, 0.02), 0.8, 0.0


# --- the living crab -----------------------------------------------------------------------------

#         y     cx    cz      rx     rz+    rz-    power
MERUS = [(-0.07, 0, 0.000, 0.001, 0.001, 0.001, 2.0),
         (-0.06, 0, 0.000, 0.048, 0.050, 0.050, 2.0),
         (0.03, 0, 0.000, 0.064, 0.070, 0.072, 2.0),
         (0.14, 0, -0.002, 0.066, 0.081, 0.096, 1.7),
         (0.33, 0, 0.002, 0.064, 0.102, 0.108, 1.6),
         (0.50, 0, 0.004, 0.058, 0.090, 0.076, 1.6),
         (0.565, 0, 0.000, 0.052, 0.070, 0.056, 1.9),
         (0.60, 0, 0.000, 0.072, 0.090, 0.072, 2.0),
         (0.618, 0, 0.000, 0.064, 0.080, 0.060, 2.0),
         (0.60, 0, 0.000, 0.001, 0.001, 0.001, 2.0)]
SHIN = [(-0.072, 0, 0.000, 0.001, 0.001, 0.001, 2.0),
        (-0.045, 0, 0.002, 0.046, 0.054, 0.046, 2.0),
        (0.00, 0, 0.004, 0.064, 0.078, 0.064, 2.0),
        (0.09, 0, 0.004, 0.070, 0.092, 0.070, 1.8),
        (0.155, 0, 0.002, 0.068, 0.088, 0.066, 1.9),
        (0.185, 0, 0.000, 0.050, 0.062, 0.048, 2.0),
        (0.215, 0, 0.002, 0.060, 0.076, 0.060, 1.9),
        (0.34, 0, 0.006, 0.060, 0.096, 0.082, 1.6),
        (0.48, 0, 0.002, 0.046, 0.066, 0.056, 1.6),
        (0.545, 0, 0.000, 0.039, 0.047, 0.041, 1.9),
        (0.585, 0, 0.000, 0.053, 0.063, 0.053, 2.0),
        (0.60, 0, 0.000, 0.001, 0.001, 0.001, 2.0)]
DACTYL = [(-0.045, 0, 0.000, 0.001, 0.001, 0.001, 2.0),
          (-0.025, 0, 0.000, 0.032, 0.036, 0.032, 2.0),
          (0.03, 0, 0.002, 0.040, 0.048, 0.040, 1.8),
          (0.13, 0, 0.008, 0.034, 0.042, 0.036, 1.5),
          (0.25, 0, 0.008, 0.022, 0.027, 0.024, 1.5),
          (0.345, 0, 0.002, 0.010, 0.012, 0.011, 1.7),
          (0.38, 0, 0.000, 0.0005, 0.0005, 0.0005, 2.0)]
COXA = [(-0.02, 0, 0.0, 0.001, 0.001, 0.001, 2.0),
        (0.0, 0, 0.0, 0.080, 0.085, 0.085, 2.0),
        (0.12, 0, 0.0, 0.086, 0.092, 0.092, 2.2),
        (0.20, 0, 0.0, 0.082, 0.090, 0.090, 2.0),
        (0.245, 0, 0.0, 0.066, 0.070, 0.070, 2.0),
        (0.26, 0, 0.0, 0.001, 0.001, 0.001, 2.0)]


def hide(size=0.0016, seed=0):
    """Fine grit of shell, and shallow dents."""
    def bump(_u, _v, p):
        return size * noise(p, 0.012, seed) + size * 1.6 * noise(p, 0.05, seed + 1)
    return bump


def ridged(size, seed, teeth):
    """Shell with a saw edge along the upper ridge (+z)."""
    def bump(u, v, p):
        crest = smooth(0.06, 0.0, np.abs(np.mod(u, 1.0) - 0.25))
        return hide(size, seed)(u, v, p) + crest * 0.007 * np.abs(np.sin(np.pi * teeth * v))
    return bump


def leg_parts(rig, rests):
    places = {k: [] for k in range(3)}
    coxae = []
    for i, leg in enumerate(rig["legs"]):
        left = leg["hip"][0] < 0
        for k in range(3):
            name = f"Leg{i}_{k}"
            places[k].append((name, rests[name], left))
        # The short piece between hull and leg hangs on the hull, so the hip can slide on it.
        hip = np.array(leg["hip"])
        rest = rests[f"Leg{i}_0"]
        along = rest[:3, 1] * [1, 0.15, 1]
        along /= np.linalg.norm(along)
        x = rest[:3, 0] - along * (rest[:3, 0] @ along)
        x /= np.linalg.norm(x)
        place = np.eye(4)
        place[:3, 0], place[:3, 1], place[:3, 2] = x, along, np.cross(x, along)
        place[:3, 3] = hip - along * 0.235 - [0, 0.012, 0]
        coxae.append(("Carapace", place, left))
    merus, mv = limb(MERUS, ridged(0.0014, 2, 15))
    shin, sv = limb(SHIN, ridged(0.0014, 4, 13))
    dactyl, dv = limb(DACTYL, lambda u, v, p: 0.003 * np.cos(8 * np.pi * u))
    coxa, cv = limb(COXA, hide(0.002, 6))
    return [Part("merus", merus, 10, mv, (0.52, 0.78), paint_merus, places[0], 1.5),
            Part("shin", shin, 10, sv, (0.44, 0.76), paint_shin, places[1], 1.5),
            Part("dactyl", dactyl, 8, dv, (0.25, 0.45), paint_dactyl, places[2], 1.5),
            Part("coxa", coxa, 8, cv, (0.55, 0.35), paint_coxa, coxae, 0.5)]


# Half the shell's outline from above, back to front: x, z and how far a tooth stands out.
OUTLINE = [(0.0, 0.53, 0), (0.17, 0.52, 0), (0.33, 0.46, 0), (0.46, 0.34, 0), (0.545, 0.18, 0),
           (0.595, 0.0, 0), (0.62, -0.16, 0),
           (0.665, -0.305, 1), (0.60, -0.31, 0), (0.605, -0.415, 1), (0.535, -0.40, 0),
           (0.515, -0.51, 1), (0.44, -0.475, 0), (0.405, -0.585, 1), (0.335, -0.535, 0),
           (0.285, -0.635, 1), (0.225, -0.565, 0), (0.15, -0.525, 0), (0.105, -0.585, 0),
           (0.085, -0.625, 1), (0.045, -0.59, 0), (0.0, -0.635, 1)]


def hull_parts():
    half = np.array(OUTLINE, float)
    ring = np.concatenate([half, half[-2::-1] * [-1, 1, 1]])
    step = np.hypot(*np.diff(ring[:, :2], axis=0).T)
    us = np.concatenate([[0], np.cumsum(step)])
    us /= us[-1]
    # Without teeth: the valleys, joined up.
    calm = ring[ring[:, 2] == 0]
    calm_us = us[ring[:, 2] == 0]
    #        y      size   teeth
    rows = [(0.365, 0.001, 0.0), (0.36, 0.45, 0.0), (0.385, 0.72, 0.0), (0.46, 0.89, 0.0),
            (0.555, 0.955, 0.0), (0.598, 0.985, 0.75), (0.622, 1.0, 1.0), (0.648, 0.965, 0.55),
            (0.685, 0.80, 0.0), (0.702, 0.45, 0.0), (0.704, 0.001, 0.0)]
    from scipy.interpolate import PchipInterpolator
    vs = np.array([0, 0.13, 0.24, 0.36, 0.49, 0.57, 0.64, 0.71, 0.82, 0.93, 1.0])
    fit = PchipInterpolator(vs, np.array(rows), axis=0)

    def surface(u, v):
        y, size, teeth = np.moveaxis(fit(np.clip(v, 0, 1)), -1, 0)
        sharp = [np.interp(u, us, ring[:, k]) for k in range(2)]
        soft = [np.interp(u, calm_us, calm[:, k]) for k in range(2)]
        x = (sharp[0] * teeth + soft[0] * (1 - teeth)) * size
        z = (sharp[1] * teeth + soft[1] * (1 - teeth)) * size
        front = smooth(0.1, -0.5, z)
        p = np.stack([x, y - 0.045 * (1 - front) * smooth(0.5, 0.62, y), z], -1)
        # Furrows running in from between the teeth, and grit on the shoulders.
        out = p * [1, 0, 1]
        out = out / np.maximum(np.linalg.norm(out, axis=-1, keepdims=True), 0.05)
        out[..., 1] = smooth(0.6, 0.68, y)
        grit = 0.003 * noise(p, 0.016, 51) + 0.006 * noise(p, 0.06, 52)
        return p + out * (grit * np.minimum(size * 2, 1))[..., None]

    hull = Part("hull", surface, us, vs, (3.4, 0.95), paint_hull, [("Carapace", np.eye(4), False)], 0.8)
    # Two hinged doors over the mouth, and the palps above them.
    plate, pv = limb([(0.0, 0, 0, 0.001, 0.001, 0.001, 2), (0.008, 0, 0, 0.040, 0.022, 0.02, 2.6),
                      (0.09, 0, 0.006, 0.056, 0.030, 0.02, 2.8), (0.125, 0, 0.0, 0.046, 0.020, 0.02, 2.4),
                      (0.145, 0, 0.004, 0.052, 0.028, 0.02, 2.4), (0.19, 0.008, 0.004, 0.034, 0.024, 0.02, 2),
                      (0.215, 0.012, 0, 0.001, 0.001, 0.001, 2)], hide(0.0015, 8))
    doors = [("Carapace", at(s * 0.06, 0.365, -0.50, (8, 180, s * -4)), s < 0) for s in (1, -1)]
    return [hull, Part("mouth", plate, 8, pv, (0.25, 0.25), paint_mouth, doors, 1.2)]


def claw_parts(rig, rests):
    """Both claws, modelled as the right one, whose -x side is up and +z side points out. The
    finger hangs on the wrist and opens towards -z, so its root sits deep in the palm."""
    parts = []
    upper, uv = limb([(-0.08, 0.02, 0, 0.001, 0.001, 0.001, 2), (-0.06, 0.02, 0, 0.06, 0.06, 0.06, 2),
                      (0.05, 0.022, 0, 0.082, 0.088, 0.085, 2), (0.20, 0.016, 0, 0.092, 0.102, 0.10, 1.8),
                      (0.29, 0.008, 0, 0.084, 0.088, 0.086, 1.9), (0.325, 0, 0, 0.09, 0.096, 0.09, 2),
                      (0.335, 0, 0, 0.001, 0.001, 0.001, 2)], hide(0.0025, 11))
    fore, fv = limb([(-0.085, 0, 0, 0.001, 0.001, 0.001, 2), (-0.06, 0, 0, 0.055, 0.06, 0.055, 2),
                     (0.01, 0, 0.005, 0.085, 0.098, 0.088, 2), (0.12, 0, 0.008, 0.112, 0.126, 0.12, 1.8),
                     (0.22, 0, 0.004, 0.104, 0.112, 0.118, 1.8), (0.285, 0, 0, 0.088, 0.092, 0.095, 2),
                     (0.305, 0, 0, 0.001, 0.001, 0.001, 2)], hide(0.003, 12))
    spine, pv = limb([(0, 0, 0, 0.034, 0.034, 0.034, 2), (0.045, 0, 0, 0.019, 0.019, 0.019, 2),
                      (0.095, 0, 0, 0.0005, 0.0005, 0.0005, 2)])
    arms = {k: [(f"Arm{s}_{k}", rests[f"Arm{s}_{k}"], s == 0) for s in (1, 0)] for k in (0, 1)}
    parts.append(Part("arm", upper, 10, uv, (0.58, 0.55), paint_arm, arms[0], 0.9))
    parts.append(Part("fore", fore, 12, fv, (0.72, 0.55), paint_arm, arms[1], 1.2))
    inner = at(-0.02, 0.2, -0.1, (-75, 0, 0))
    spines = [(b, r @ (at(size=(-1, 1, 1)) @ inner @ at(size=(-1, 1, 1)) if m else inner), m) for b, r, m in arms[1]]
    parts.append(Part("spine", spine, 6, pv, (0.2, 0.12), paint_spine, spines))
    for side, thick, seed in ((1, 1.0, 20), (0, 0.77, 24)):
        parts += claw(rig["arms"][side]["lengths"][3], thick, seed, side, rests)
    return parts


def claw(length, thick, seed, side, rests):
    g, t = length / 0.56, thick
    blunt = side == 1

    def rows(table):
        return [(y * g, cx * t, cz * t, rx * t, rp * t, rm * t, n) for y, cx, cz, rx, rp, rm, n in table]

    def knobs(u, v, p):
        # A double row of beads along the upper edge (-x) of the hand.
        crest = smooth(0.05, 0.0, np.abs(np.mod(u, 1.0) - 0.5)) * smooth(0.1, 0.2, v) * smooth(0.75, 0.5, v)
        return hide(0.003, seed)(u, v, p) + crest * 0.016 * t * np.abs(np.sin(np.pi * 11 * v)) ** 0.7

    palm, pv = limb(rows([(-0.055, 0, 0, 0.001, 0.001, 0.001, 2), (-0.035, 0, 0, 0.055, 0.06, 0.06, 2),
                          (0.01, 0, 0, 0.088, 0.1, 0.135, 2), (0.06, 0, 0, 0.12, 0.15, 0.198, 2),
                          (0.13, 0, 0.005, 0.145, 0.19, 0.215, 2), (0.20, 0, 0.02, 0.148, 0.195, 0.18, 2),
                          (0.255, 0, 0.055, 0.135, 0.165, 0.115, 2), (0.31, 0, 0.088, 0.112, 0.122, 0.085, 2),
                          (0.39, 0, 0.098, 0.084, 0.090, 0.075, 1.9), (0.47, 0, 0.078, 0.056, 0.062, 0.052, 1.9),
                          (0.53, 0, 0.038, 0.030, 0.032, 0.03, 2), (0.56, 0, 0.0, 0.001, 0.001, 0.001, 2)]), knobs)
    finger, fv = limb(rows([(0.085, 0, -0.115, 0.001, 0.001, 0.001, 2), (0.10, 0, -0.12, 0.06, 0.055, 0.055, 2),
                            (0.16, 0, -0.14, 0.092, 0.085, 0.085, 2), (0.235, 0, -0.16, 0.094, 0.082, 0.09, 1.9),
                            (0.32, 0, -0.165, 0.080, 0.070, 0.082, 1.9), (0.41, 0, -0.145, 0.062, 0.056, 0.066, 1.9),
                            (0.49, 0, -0.10, 0.042, 0.042, 0.048, 1.9), (0.545, 0, -0.048, 0.022, 0.024, 0.026, 2),
                            (0.572, 0, -0.01, 0.001, 0.001, 0.001, 2)]), hide(0.003, seed + 1))
    hand = f"Arm{side}_2"
    thumb = f"Finger{side}"
    mirrored = side == 0
    parts = [Part(f"palm{side}", palm, 16, pv, (0.95 * t, 0.75), palm_painter(length, seed), [(hand, rests[hand], mirrored)], 1.1),
             Part(f"finger{side}", finger, 12, fv, (0.52 * t, 0.62), finger_painter(length, seed + 2), [(thumb, rests[thumb], mirrored)], 1.1)]
    # Teeth: blunt pegs to crush on the big claw, a row of points to cut on the small one.
    if blunt:
        tooth = [(0, 0, 0, 0.036, 0.030, 0.030, 2.2), (0.030, 0, 0, 0.032, 0.027, 0.027, 2.2), (0.046, 0, 0, 0.001, 0.001, 0.001, 2)]
        fixed = [(0.295, 0.0, 1.15), (0.36, 0.022, 1.05), (0.425, 0.022, 0.85), (0.48, 0.016, 0.65)]
        moving = [(0.27, -0.082, 1.05), (0.33, -0.095, 1.0), (0.395, -0.09, 0.85), (0.455, -0.072, 0.65)]
    else:
        tooth = [(0, 0, 0, 0.020, 0.028, 0.028, 2), (0.022, 0, 0, 0.012, 0.016, 0.016, 2), (0.046, 0, 0, 0.0005, 0.0005, 0.0005, 2)]
        fixed = [(0.28, -0.01, 1.0), (0.34, 0.012, 1.0), (0.40, 0.016, 0.9), (0.455, 0.014, 0.75), (0.50, 0.008, 0.6)]
        moving = [(0.30, -0.082, 1.0), (0.36, -0.086, 0.95), (0.42, -0.08, 0.8), (0.475, -0.062, 0.6)]
    peg, tv = limb(tooth)
    places = []
    for bone, row, way in ((hand, fixed, -90), (thumb, moving, 90)):
        for y, z, size in row:
            places.append((bone, rests[bone] @ at(0, y * g, (z + (0.012 if way < 0 else -0.012)) * t, (way, 0, 0), size), mirrored))
    parts.append(Part(f"teeth{side}", peg, 6, tv, (0.2, 0.08), paint_tooth, places, 0.8))
    return parts


def eye_parts(rests):
    stalk, sv = tube([(0.12, 0.545, -0.44), (0.132, 0.60, -0.52), (0.145, 0.632, -0.58), (0.149, 0.645, -0.60),
                      (0.149, 0.647, -0.605)], [0.045, 0.038, 0.043, 0.049, 0.001], up=(0, 0, 1))
    hood, hv = limb([(-0.05, 0, 0, 0.001, 0.001, 0.001, 2), (-0.04, 0, 0, 0.040, 0.026, 0.02, 2),
                     (0.01, 0, 0.006, 0.058, 0.036, 0.022, 2), (0.055, 0, 0.0, 0.040, 0.022, 0.02, 2),
                     (0.085, 0, -0.01, 0.001, 0.001, 0.001, 2)], hide(0.002, 15))
    brow = at(0.15, 0.706, -0.603, (-103, 0, 0)) @ at(turn=(0, 14, 0))
    brows = [("Eyes", brow, False), ("Eyes", at(size=(-1, 1, 1)) @ brow @ at(size=(-1, 1, 1)), True)]
    both = [("Eyes", np.eye(4), False), ("Eyes", np.eye(4), True)]
    ball, bv = limb([(-0.055, 0, 0, 0.001, 0.001, 0.001, 2), (-0.042, 0, 0, 0.034, 0.034, 0.034, 2),
                     (0, 0, 0, 0.05, 0.05, 0.05, 2), (0.042, 0, 0, 0.034, 0.034, 0.034, 2),
                     (0.055, 0, 0, 0.001, 0.001, 0.001, 2)])
    spots = [("Eyes", at(s * 0.15, 0.66, -0.62), s < 0) for s in (1, -1)]
    return ([Part("stalk", stalk, 8, sv, (0.3, 0.2), paint_stalk, both),
             Part("hood", hood, 8, hv, (0.24, 0.18), paint_hood, brows)],
            [Part("eye", ball, 10, bv, (0.1, 0.1), None, spots)])


# --- the hatch cover -----------------------------------------------------------------------------

def plank(seed, left, right, deep, thick, torn, bow):
    """A plank along x. left and right are its ends, torn how ragged each end is."""
    rng = np.random.default_rng(900 + seed)
    hz, hy, c = deep / 2, thick / 2, 0.013
    ring = [(-hz + c, hy), (-hz * 0.33, hy), (hz * 0.33, hy), (hz - c, hy), (hz, hy - c), (hz, -hy + c),
            (hz - c, -hy), (-hz + c, -hy), (-hz, -hy + c), (-hz, hy - c)]
    ring = np.array(ring + ring[:1])
    us = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(ring, axis=0).T))])
    us /= us[-1]
    ends = []
    for way, rough in zip((1, -1), torn):
        cut = rng.random(len(ring)) * rough
        cut[1:3] = rough * np.array([[0.05, 0.95], [0.9, 0.1]][rng.integers(2)])
        cut[-1] = cut[0]
        ends.append(cut)
    vs = np.array([0, 0.03, 0.34, 0.66, 0.97, 1.0])

    def surface(u, v):
        z, y = np.interp(u, us, ring[:, 0]), np.interp(u, us, ring[:, 1])
        t = np.clip((v - 0.03) / 0.94, 0, 1)
        a = left + np.interp(u, us, ends[0])
        b = right - np.interp(u, us, ends[1])
        x = a + (b - a) * t
        closed = np.maximum(smooth(0.03, 0.0, v), smooth(0.97, 1.0, v))
        # The cap sinks in, so a broken end is hollow between its splinters.
        x = x * (1 - closed) + closed * np.where(v < 0.5, left + torn[0] * 0.8, right - torn[1] * 0.8)
        y, z = y * (1 - closed), z * (1 - closed)
        p = np.stack([x, y, z], -1)
        fibre = noise(p + seed, (0.35, 0.012, 0.012), seed) * 0.0018
        crack = -0.005 * (1 - smooth(0.0, 0.07, np.abs(noise(p, (0.5, 0.034, 0.032), seed + 2))))
        p[..., 1] += bow[0] * (1 - (x / 0.6) ** 2) + bow[1] * x + bow[2] * z * x / 0.6
        p[..., 1] += np.sign(y) * (fibre + crack) * smooth(0.0, 0.01, np.abs(y))
        return p

    return surface, us, vs


PLANKS = [  # left, right, ragged left and right, bow, tone, green
    (-0.565, 0.565, (0.02, 0.02), (0.004, 0.00, 0.01), 0.1, 0.35),
    (-0.575, 0.56, (0.02, 0.03), (-0.008, 0.012, 0.03), -0.35, 0.5),
    (-0.57, 0.575, (0.02, 0.05), (0.010, -0.006, -0.02), 0.45, 0.1),
    (-0.58, 0.50, (0.03, 0.13), (-0.004, 0.022, 0.03), -0.1, 0.25),
    (-0.57, 0.30, (0.04, 0.17), (0.012, 0.03, -0.05), 0.55, 0.0),
    (-0.50, 0.585, (0.14, 0.08), (0.000, -0.018, 0.04), -0.2, 0.6),
]


def hatch_parts():
    parts = []
    hatch = [("Hatch", SEAT, False)]
    for i, (left, right, torn, bow, tone, green) in enumerate(PLANKS):
        surface, us, vs = plank(i, left, right, 0.18, 0.085, torn, bow)
        place = SEAT @ at(0.0, 0.012 * (i % 2), -0.48 + 0.192 * i)
        parts.append(Part(f"plank{i}", surface, us, vs, (0.5, 1.15), plank_painter(70 + 7 * i, 0.6, tone, green),
                          [("Hatch", place, False)], 1.15))
    # The raised edge: whole in front, snapped off half way along the right.
    for name, length, torn, place in (
            ("rim_front", 0.94, (0.03, 0.20), at(-0.6, 0.032, -0.598)),
            ("rim_left", 0.98, (0.01, 0.10), at(-0.592, 0.034, -0.57, (0, -90, 0))),
            ("rim_right", 0.66, (0.01, 0.20), at(0.575, 0.034, -0.57, (0, -90, 0)))):
        surface, us, vs = plank(len(parts) + 3, 0.0, length, 0.068, 0.15, torn, (0, 0, 0))
        parts.append(Part(name, surface, us, vs, (0.44, length), paint_coaming, [("Hatch", SEAT @ place, False)], 0.9))
    return parts + iron_parts(hatch) + rope_parts(hatch) + barnacles() + weed(hatch)


def strap(x, back, lift):
    """An iron strap down the planks; lift bends its back end up, torn loose."""
    zs = np.array([-0.56, -0.545, -0.3, 0.0, 0.3, back - 0.16, back - 0.015, back])
    y = 0.066 + lift * smooth(back - 0.3, back, zs)
    points = np.stack([np.full(8, x), y, zs], -1)
    wide = np.array([0.001, 0.046, 0.046, 0.046, 0.046, 0.046, 0.046, 0.001])
    high = np.array([0.001, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.001])
    corners = np.array([(-1, 0.3), (-0.8, 1), (0.8, 1), (1, 0.3), (1, -1), (-1, -1), (-1, 0.3)], float)
    us = np.concatenate([[0], np.cumsum(np.hypot(*(np.diff(corners, axis=0) * [0.046, 0.016]).T))])
    us /= us[-1]
    from scipy.interpolate import PchipInterpolator
    vs = np.concatenate([[0], np.cumsum(np.maximum(np.diff(zs), 0.02))])
    vs /= vs[-1]
    fit = PchipInterpolator(vs, np.concatenate([points, wide[:, None], high[:, None]], 1), axis=0)

    def surface(u, v):
        k = fit(np.clip(v, 0, 1))
        a, b = np.interp(u, us, corners[:, 0]), np.interp(u, us, corners[:, 1])
        p = np.stack([k[..., 0] + a * k[..., 3], k[..., 1] + b * k[..., 4], k[..., 2]], -1)
        p[..., 1] += 0.0025 * noise(p, 0.03, 81)
        return p

    return surface, us, vs


def iron_parts(hatch):
    parts = []
    for i, (x, back, lift) in enumerate(((-0.40, 0.585, 0.0), (0.335, 0.50, 0.05))):
        surface, us, vs = strap(x, back, lift)
        parts.append(Part(f"strap{i}", surface, us, vs, (0.24, 1.15), paint_iron, hatch, 0.8))
    bolt, bv = limb([(-0.004, 0, 0, 0.029, 0.029, 0.029, 2), (0.012, 0, 0, 0.026, 0.026, 0.026, 2),
                     (0.02, 0, 0, 0.001, 0.001, 0.001, 2)])
    bolts = [("Hatch", SEAT @ at(x, 0.082, z), False) for x, z in
             [(-0.40, -0.48), (-0.40, -0.10), (-0.40, 0.29), (-0.40, 0.48), (0.335, -0.48), (0.335, -0.10), (0.335, 0.20)]]
    parts.append(Part("bolt", bolt, 8, bv, (0.18, 0.05), paint_iron, bolts))
    # A ring lying half over in its staple.
    turn = np.linspace(0, 2 * np.pi, 15)
    lean = np.radians(58)
    ring = np.stack([-0.03 + 0.105 * np.cos(turn), 0.145 - 0.09 + 0.105 * (1 + np.sin(turn)) * math.cos(lean),
                     0.0 + 0.105 * (1 + np.sin(turn)) * math.sin(lean)], -1)
    surface, vs = tube(ring, 0.0185, closed=True, up=(0, math.sin(lean), -math.cos(lean)))
    parts.append(Part("ring", surface, 6, vs, (0.12, 0.66), paint_iron, hatch))
    staple, sv = tube([(-0.085, 0.03, 0.015), (-0.08, 0.08, 0.013), (-0.03, 0.1, 0.012), (0.02, 0.08, 0.013), (0.025, 0.03, 0.015)],
                      0.017, up=(0, 0, 1))
    return parts + [Part("staple", staple, 5, sv, (0.11, 0.2), paint_iron, hatch, 0.8)]


def rope_parts(hatch):
    def lay(u, v, _p):
        return 0.005 * np.cos(2 * np.pi * (3 * u + 26 * v))
    line = [(-0.06, 0.15, 0.135), (-0.03, 0.18, 0.17), (0.0, 0.12, 0.215), (0.02, 0.072, 0.26), (0.10, 0.07, 0.33),
            (0.13, 0.075, 0.41), (0.08, 0.072, 0.49), (0.015, 0.072, 0.55), (0.0, 0.05, 0.60), (-0.005, -0.04, 0.625),
            (-0.01, -0.13, 0.632), (-0.012, -0.19, 0.635), (-0.012, -0.235, 0.64)]
    rope, rv = tube(line, [0.02, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.024, 0.027, 0.036, 0.016], up=(1, 0.2, 0), bump=lay)
    # Two turns round the ring and the knot's lump.
    knot, kv = limb([(-0.04, 0, 0, 0.001, 0.001, 0.001, 2), (-0.03, 0, 0, 0.03, 0.03, 0.03, 2), (0, 0, 0, 0.044, 0.042, 0.042, 2),
                     (0.03, 0, 0, 0.03, 0.03, 0.03, 2), (0.04, 0, 0, 0.001, 0.001, 0.001, 2)], lay)
    return [Part("rope", rope, 6, rv, (0.16, 1.0), paint_rope, hatch),
            Part("knot", knot, 7, kv, (0.24, 0.12), paint_rope, [("Hatch", SEAT @ at(-0.045, 0.155, 0.15, (30, 0, 50)), False)])]


def barnacles():
    """Three close families: front left corner, right side, and a few on the hand of the big claw."""
    cone, cv = limb([(-0.1, 0, 0, 1.0, 1.0, 1.0, 2), (0.45, 0, 0, 0.74, 0.74, 0.74, 2), (0.95, 0, 0, 0.47, 0.47, 0.47, 2),
                     (0.92, 0, 0, 0.34, 0.34, 0.34, 2), (0.6, 0, 0, 0.001, 0.001, 0.001, 2)],
                    lambda u, v, p: 0.02 * np.cos(12 * np.pi * u))
    spots = [(-0.50, 0.050, -0.47, 0.062), (-0.415, 0.078, -0.44, 0.045), (-0.50, 0.048, -0.355, 0.052),
             (-0.42, 0.05, -0.325, 0.036), (-0.545, 0.102, -0.565, 0.046), (-0.455, 0.102, -0.60, 0.036), (-0.575, 0.105, -0.44, 0.034),
             (0.46, 0.05, 0.10, 0.058), (0.455, 0.056, -0.01, 0.045), (0.38, 0.082, 0.045, 0.036), (0.52, 0.055, 0.03, 0.034), (0.44, 0.055, -0.095, 0.032)]
    places = []
    rng = np.random.default_rng(11)
    for x, y, z, r in spots:
        lean = rng.uniform(-14, 14, 2)
        places.append(("Hatch", SEAT @ at(x, y - 0.006, z, (lean[0], rng.uniform(0, 360), lean[1]), (r, r * rng.uniform(0.85, 1.15), r)), False))
    return [Part("barnacle", cone, 8, cv, (1.3, 0.75), paint_barnacle, places, 0.25)]


def weed(hatch):
    """Bladderwrack in two clumps: over the front right of the edge, and trailing at the back left."""
    parts = []
    rng = np.random.default_rng(5)
    clumps = [((0.43, 0.105, -0.56), (0, -1), 4, 0.20), ((-0.46, 0.055, 0.47), (-0.25, 1), 4, 0.17)]
    for c, (root, way, count, drop) in enumerate(clumps):
        for i in range(count):
            spread = (i - (count - 1) / 2) * 0.06 + rng.uniform(-0.016, 0.016)
            long = drop * [0.65, 1.2, 0.5, 1.0][(i + c) % 4]
            out = np.array([way[0], 0, way[1]], float)
            out /= np.linalg.norm(out)
            across = np.array([out[2], 0, -out[0]])
            start = np.array(root) + across * spread * 0.7 - out * rng.uniform(0.04, 0.12)
            over = np.array(root) + across * spread + out * 0.095 + [0, 0.012, 0]
            down = over + out * 0.025 + across * spread * 0.4 + [0, -long * 0.5, 0]
            tip = down + across * (spread * 0.3 + rng.uniform(-0.03, 0.03)) + out * 0.012 + [0, -long * 0.5, 0]
            line = [start, (start + over) / 2 + [0, 0.02, 0], over, (over + down) / 2 + out * 0.012, down,
                    down * 0.66 + tip * 0.34 + out * 0.01, down * 0.3 + tip * 0.7 + out * 0.012, tip]
            wide = np.array([0.018, 0.034, 0.028, 0.046, 0.030, 0.048, 0.034, 0.008]) * rng.uniform(0.85, 1.1)
            flat = np.stack([wide, np.array([0.01, 0.012, 0.011, 0.013, 0.011, 0.015, 0.013, 0.004])], -1)
            surface, vs = tube(line, flat, up=(0, 1, 0.0) if c < 0 else tuple(out + [0, 1.0, 0]))
            parts.append(Part(f"weed{c}{i}", surface, 6, vs, (0.16, 0.45), paint_weed, hatch, 0.7))
    return parts


# --- all together --------------------------------------------------------------------------------

def main(argv):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    side = 2048
    if "--side" in argv:
        side = int(argv.pop(argv.index("--side") + 1))
        argv.remove("--side")
    out = Path(argv[0]) if argv else OUT
    out.parent.mkdir(parents=True, exist_ok=True)
    rig, rests = load_rig()
    stalks, eyes = eye_parts(rests)
    parts = leg_parts(rig, rests) + hull_parts() + claw_parts(rig, rests) + stalks + hatch_parts()
    rects, scale = pack(parts, side)
    colour = np.full((side, side, 3), SHELL, np.float32)
    mr = np.tile(np.array([1.0, 0.6, 0.0], np.float32), (side, side, 1))
    normal = np.tile(np.array([0.5, 0.5, 1.0], np.float32), (side, side, 1))
    for part in parts:
        x, y, w, h = rects[part]
        k, rough, metal, flat = paint_patch(part, rects[part], part_tangents(part, rects[part], side))
        patch = (slice(y, y + h), slice(x, x + w))
        colour[patch] = np.clip(k, 0, 1)
        mr[patch + (1,)], mr[patch + (2,)] = np.clip(rough, 0.05, 1), np.clip(metal, 0, 1)
        normal[patch] = flat * 0.5 + 0.5
    used = sum(r[2] * r[3] for r in rects.values()) / side ** 2
    for part in parts:
        each = int(part.keep.sum())
        print(f"{part.name:10} {each:5} x {len(part.places):2} = {each * len(part.places):5} triangles")

    skeleton = armature("ShellbackCrab", rests)
    import tempfile
    with tempfile.TemporaryDirectory() as folder:
        skin = material("ShellbackCrab", {
            "basecolor": picture("basecolor", colour, folder, True),
            "mr": picture("mr", mr, folder, False),
            "normal": picture("normal", normal, folder, False)})
        body = gather(parts, rects, side)
        ball = gather(eyes, {p: (0, 0, side, side) for p in eyes}, side)
        skinned("Body", body, skeleton, skin)
        skinned("Glow", ball, skeleton, material("Glow", {}))
        export(str(out))
    print(f"{len(body[3])} + {len(ball[3])} triangles, {len(body[0])} vertices, "
          f"{scale:.0f} texels a metre, {used:.0%} of the picture used -> {out}")


if __name__ == "__main__":
    main(sys.argv[1:])
