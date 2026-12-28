"""Add the shared cloth bone chains and hang loose gear on them (script-only Blender).

python cloth_bones.py OUT_DIR warrior|ranger|mage
Reads OUT_DIR/<class>_textured.blend, writes OUT_DIR/<class>_cloth.blend,
OUT_DIR/emberfall_<class>.glb and OUT_DIR/emberfall_<class>_merged.glb.

Every kit gets the same 32 extra bones, appended after the 56 humanoid bones so
existing animation keeps working:
  Skirt<Dir>1..3   8 chains round the hips (Front, FrontLeft, Left, BackLeft,
                   Back, BackRight, Right, FrontRight), hanging from Hips to the shins
  Hair1..4         only heroes with a long tail of hair: down the tail from Head
  Cape<Side>1..4   2 chains down the back from UpperChest (Left, Right)
Godot drives them with SpringBoneSimulator3D (scripts/art/cloth_rig.gd), so
skirts, robes, mantles and hoods swing, trail and settle under gravity.

Loose parts below the belt move onto the skirt chains, back panels below the
shoulder blades onto the cape chains. Up to 30% of the old leg weight stays near the belt (fading to none at the
shins) so cloth follows the legs when the simulation is off without long hems
kicking forward with the knees.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

from merge_kit import export_merged
from skeleton_size import skeleton_size

OUT, KIT = sys.argv[1], sys.argv[2]
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, KIT + "_textured.blend"))
ARM = bpy.data.objects["Skeleton"]

SKIRT_DIRS = ["Front", "FrontLeft", "Left", "BackLeft", "Back", "BackRight", "Right", "FrontRight"]
SKIRT_TOP, SKIRT_BOTTOM, SKIRT_SEGS = 0.95, 0.10, 3
SKIRT_RX, SKIRT_RY = 0.19, 0.16  # ellipse round the hips (front is -Y)
CAPE_TOP, CAPE_BOTTOM, CAPE_SEGS = 1.45, 0.70, 4
CAPE_X, CAPE_Y = 0.10, 0.18
SIZE = skeleton_size(ARM)  # the heights above are the male base's: a shorter body's chains start lower
SKIRT_TOP, SKIRT_BOTTOM, CAPE_TOP, CAPE_BOTTOM = (z * SIZE for z in (SKIRT_TOP, SKIRT_BOTTOM, CAPE_TOP, CAPE_BOTTOM))
HAIR_SEGS = 4  # a long tail of hair hangs on Hair1..4 from Head (build_gear.py stores where it is tied)
_cards = bpy.data.objects.get("Head_HairCards")
HAIR_TAIL = list(_cards.get("hair_tail", [])) if _cards else None  # x, y, z of the tie, length
KEEP_OLD = 0.3

# which pieces hang on which chains: name prefix -> (skirt, cape)
SKIRT_PIECES = ("Chest_HauberkSkirt", "Chest_Aketon", "Chest_LeineSkirt", "Chest_RobeSkirt", "Belt_RopeSash",
                "Chest_ShirtTail")
CAPE_PIECES = ("Back_Mantle", "Back_MantleFringe", "Head_Cowl", "Head_Hood")


def skirt_angle(i):
    return math.radians(45 * i)  # 0 = front, +90 = left (+X)


def add_bones():
    bpy.context.view_layer.objects.active = ARM
    bpy.ops.object.mode_set(mode="EDIT")
    eb = ARM.data.edit_bones
    seg = (SKIRT_TOP - SKIRT_BOTTOM) / SKIRT_SEGS
    for i, d in enumerate(SKIRT_DIRS):
        a = skirt_angle(i)
        x, y = math.sin(a) * SKIRT_RX, -math.cos(a) * SKIRT_RY
        parent = eb["Hips"]
        for s in range(SKIRT_SEGS):
            b = eb.new("Skirt%s%d" % (d, s + 1))
            b.head = (x, y, SKIRT_TOP - seg * s)
            b.tail = (x, y, SKIRT_TOP - seg * (s + 1))
            b.parent = parent
            b.use_connect = s > 0
            parent = b
    seg = (CAPE_TOP - CAPE_BOTTOM) / CAPE_SEGS
    for side, sx in (("Left", 1), ("Right", -1)):
        parent = eb["UpperChest"]
        for s in range(CAPE_SEGS):
            b = eb.new("Cape%s%d" % (side, s + 1))
            b.head = (sx * CAPE_X, CAPE_Y, CAPE_TOP - seg * s)
            b.tail = (sx * CAPE_X, CAPE_Y + 0.01 * (s + 1), CAPE_TOP - seg * (s + 1))
            b.parent = parent
            b.use_connect = s > 0
            parent = b
    if HAIR_TAIL:
        x, y, z, length = HAIR_TAIL
        parent = eb["Head"]
        for s in range(HAIR_SEGS):
            b = eb.new("Hair%d" % (s + 1))
            b.head = (x, y + 0.008 + 0.1 * length * s / HAIR_SEGS, z - length * s / HAIR_SEGS)
            b.tail = (x, y + 0.008 + 0.1 * length * (s + 1) / HAIR_SEGS, z - length * (s + 1) / HAIR_SEGS)
            b.parent = parent
            b.use_connect = s > 0
            parent = b
    bpy.ops.object.mode_set(mode="OBJECT")


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def chain_weights(prefix, t, segs):
    """Spread a vertex along a chain: t in bones (0 = top)."""
    t = max(0.0, min(segs - 1e-3, t))
    i = int(t)
    f = t - i
    w = {"%s%d" % (prefix, i + 1): 1 - f}
    if i + 1 < segs:
        w["%s%d" % (prefix, i + 2)] = f
    else:
        w["%s%d" % (prefix, i + 1)] = 1.0
    return w


def skirt_weights(co):
    a = math.atan2(co.x, -co.y) % (2 * math.pi)
    t = (SKIRT_TOP - co.z) / ((SKIRT_TOP - SKIRT_BOTTOM) / SKIRT_SEGS)
    out = {}
    for i, d in enumerate(SKIRT_DIRS):
        da = abs((a - skirt_angle(i) + math.pi) % (2 * math.pi) - math.pi)
        k = max(0.0, 1 - da / math.radians(45))
        if k > 0:
            for n, w in chain_weights("Skirt" + d, t, SKIRT_SEGS).items():
                out[n] = out.get(n, 0) + w * k
    return out


def cape_weights(co):
    wl = max(0.0, min(1.0, 0.5 + co.x / (2 * CAPE_X)))
    t = (CAPE_TOP - co.z) / ((CAPE_TOP - CAPE_BOTTOM) / CAPE_SEGS)
    out = {}
    for side, k in (("Left", wl), ("Right", 1 - wl)):
        if k > 0:
            for n, w in chain_weights("Cape" + side, t, CAPE_SEGS).items():
                out[n] = out.get(n, 0) + w * k
    return out


def hair_weights(co):
    return chain_weights("Hair", (HAIR_TAIL[2] - co.z) / (HAIR_TAIL[3] / HAIR_SEGS), HAIR_SEGS)


def hair_blend(co):  # only what hangs behind the tie: hair on the skull and nape stays on the head
    return smoothstep(HAIR_TAIL[2] - 0.004, HAIR_TAIL[2] - 0.035, co.z) if co.y > HAIR_TAIL[1] - 0.02 else 0.0


# Floor-length robes keep most of their leg weight all the way to the hem: in a wide lunge the front
# panels must spread with the legs (the kick pleat parts) instead of the legs pushing through them.
FOLLOW_LEGS = {"Chest_RobeSkirt": 0.65}
# A short shirt tail lies on the thighs: in front it goes with them, or they come through it in a run and
# even standing, and behind it is freer to swing. (in front, behind)
LIES_ON_LEGS = {"Chest_ShirtTail": (0.97, 0.7)}


def keep_old(name, co):
    for prefix, k in FOLLOW_LEGS.items():
        if name.startswith(prefix):
            return k
    for prefix, (front, behind) in LIES_ON_LEGS.items():
        if name.startswith(prefix):
            return front + (behind - front) * smoothstep(-0.02, 0.07, co.y)
    return KEEP_OLD * smoothstep(0.35 * SIZE, 0.85 * SIZE, co.z)


def reweight(ob, fn, blend):
    names = {g.index: g.name for g in ob.vertex_groups}
    new = {}
    for v in ob.data.vertices:
        co = ob.matrix_world @ v.co
        s = blend(co)
        if s <= 0:
            continue
        old = {names[g.group]: g.weight for g in v.groups if g.weight > 0}
        tot = sum(old.values()) or 1.0
        # leg weight fades out down the chain so long hems drape over the shins instead of kicking with them
        keep = keep_old(ob.name, co)
        mix = {n: w / tot * (1 - s + s * keep) for n, w in old.items()}
        cloth = fn(co)
        ct = sum(cloth.values()) or 1.0
        for n, w in cloth.items():
            mix[n] = mix.get(n, 0) + w / ct * s * (1 - keep)
        top = sorted(mix.items(), key=lambda kv: -kv[1])[:4]
        tt = sum(w for _, w in top)
        new[v.index] = [(n, w / tt) for n, w in top]
    for vi, ws in new.items():
        for g in ob.vertex_groups:
            g.remove([vi])
        for n, w in ws:
            g = ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)
            g.add([vi], w, "REPLACE")
    return len(new)


add_bones()
for ob in [o for o in bpy.data.objects if o.type == "MESH" and o.parent_type != "BONE"]:
    if ob.name.startswith(SKIRT_PIECES):
        n = reweight(ob, skirt_weights, lambda c: smoothstep(0.99 * SIZE, 0.86 * SIZE, c.z))
        print("SKIRT", ob.name, n)
    elif ob.name.startswith(CAPE_PIECES):
        n = reweight(ob, cape_weights,
                     lambda c: smoothstep(CAPE_TOP + 0.02, CAPE_TOP - 0.12, c.z) * smoothstep(-0.02, 0.06, c.y))
        print("CAPE", ob.name, n)

    elif HAIR_TAIL and ob.name == "Head_HairCards":
        print("HAIR", ob.name, reweight(ob, hair_weights, hair_blend))

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, KIT + "_cloth.blend"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_%s.glb" % KIT), export_format="GLB",
                          use_selection=False, export_skins=True, export_apply=False)
export_merged(OUT, KIT)  # few-mesh version: Character + Head_Hair
print("BONES", len(ARM.data.bones))
