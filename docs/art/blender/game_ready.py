"""Make a character file game-ready for Godot (script-only Blender).

python game_ready.py OUT_DIR body                  fixes OUT_DIR/base_body.blend, re-exports the body glb
python game_ready.py OUT_DIR warrior|ranger|mage   fixes OUT_DIR/<class>_kit.blend in place (run before bake_kit.py)

What it does (found by importing the glbs into Godot 4.8, see ../character-rig-standard.md):
1. Eye meshes are named Body_EyeLeft / Body_EyeRight. A mesh called LeftEye clashed with the
   LeftEye bone, so Godot renamed the bone to LeftEye_2 and broke the humanoid profile.
2. Worn pieces are decimated to the slot budgets. Shells cloned from the 22k body came out at
   70k to 115k triangles per dressed character; the budget is 20k to 30k on top of a masked body.
3. Body faces hidden under the kit are removed (a body mask), so skin cannot poke through in
   motion and hidden triangles cost nothing.
"""
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import bmesh  # noqa: E402  (bpy must load first)
from skeleton_size import skeleton_size  # noqa: E402

OUT, WHAT = sys.argv[1], sys.argv[2]
EYES = {"LeftEye": "Body_EyeLeft", "RightEye": "Body_EyeRight"}

# Triangle budget per slot, shared by the pieces in that slot in proportion to their size.
SLOT_BUDGET = {"Head": 2600, "Shoulders": 2400, "Chest": 7000, "Hands": 1600, "Belt": 900,
               "Legs": 2200, "Feet": 1600, "Back": 2600}
KEEP = {"Chest_Ember", "Chest_EmberSetting", "Head_HairCards"}  # hand-built / alpha cards: keep exact
# the castaway base outfit is what the hero wears most and is seen closest: a denser budget
# (whole hero ~45k tris; see ../performance-budget.md)
HERO_BUDGET = {"Chest": 12000, "Legs": 6000, "Feet": 3200, "Head": 12000}  # Head = hair/beard volumes + scalp/stubble shells (cards kept apart)
HERO_BODY_BUDGET = 25800  # hands keep finger loops (~2.5k each) + subdivided face (~15.6k) + whole bare limbs (~2k)
HERO_CEILING = 109500  # just under the 110k of performance-budget.md; long hair can take a hero over it
if WHAT.startswith("castaway"):
    SLOT_BUDGET = dict(SLOT_BUDGET, **HERO_BUDGET)


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def rename_eyes():
    for old, new in EYES.items():
        ob = bpy.data.objects.get(old)
        if ob:
            ob.name = new
            ob.data.name = new


def activate(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def protect_hems(ob, rings=2):
    """Weight open edges (hems, cuffs) and the rings next to them so decimation keeps them clean."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    edge = {v.index for e in bm.edges if e.is_boundary for v in e.verts}
    grow = set(edge)
    bm.verts.ensure_lookup_table()
    for _ in range(rings):
        grow |= {n.index for i in list(grow) for e in bm.verts[i].link_edges for n in e.verts}
    bm.free()
    g = ob.vertex_groups.get("lod_keep") or ob.vertex_groups.new(name="lod_keep")
    g.add(range(len(ob.data.vertices)), 1.0, "REPLACE")
    g.add(list(grow), 0.0, "REPLACE")
    return g.name


def decimate_to_budget(budgets):
    worn = [o for o in bpy.data.objects if o.type == "MESH" and o.parent_type != "BONE"
            and "_" in o.name and o.name.split("_")[0] in SLOT_BUDGET and o.name not in KEEP]
    report = []
    for slot, budget in budgets.items():
        pieces = [o for o in worn if o.name.startswith(slot + "_")]
        total = sum(tris(o) for o in pieces)
        if total <= budget:
            continue
        for o in pieces:
            before = tris(o)
            target = max(64, budget * before / total)
            if before <= target:
                continue
            activate(o)
            arm = [m for m in o.modifiers if m.type == "ARMATURE"]
            d = o.modifiers.new("lod0", "DECIMATE")
            d.ratio = target / before
            d.use_collapse_triangulate = True
            d.vertex_group = protect_hems(o)
            d.invert_vertex_group = False  # weight 0 = protected
            d.vertex_group_factor = 1.0
            bpy.ops.object.modifier_move_to_index(modifier="lod0", index=0)
            bpy.ops.object.modifier_apply(modifier="lod0")
            for p in o.data.polygons:
                p.use_smooth = True
            o.vertex_groups.remove(o.vertex_groups["lod_keep"])
            report.append((o.name, before, tris(o)))
            assert arm, o.name  # the skeleton binding must survive
    return report


def even_trunk(ob, size, passes=4, clear=0.003):
    """Thinning a shirt leaves long triangles that dent it across shallow folds, and each dent bakes as a dark
    smudge with straight edges. Even out its outside between the hem and the collar, then draw the lining in
    behind it: on a full chest the lining showed through the evened cloth."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    middle = sum(v.co.y for v in bm.verts) / len(bm.verts)

    def away(co):
        return Vector((co.x, co.y - middle, 0.0)).normalized()

    trunk = [v for v in bm.verts if 1.07 * size < v.co.z < 1.38 * size and abs(v.co.x) < 0.16 * size]
    outside = [v for v in trunk if v.normal.dot(away(v.co)) > 0.3]
    lining = [v for v in trunk if v.normal.dot(away(v.co)) < -0.3]
    for _ in range(passes):
        bmesh.ops.smooth_vert(bm, verts=outside, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    faces = [f for f in bm.faces if f.normal.dot(away(f.calc_center_median())) > 0.0]
    cloth = BVHTree.FromPolygons([v.co for v in bm.verts], [[v.index for v in f.verts] for f in faces])
    back = 0.03 * size
    for v in lining:
        way = away(v.co)
        depth = cloth.ray_cast(v.co - way * back, way, back + clear * size)[3]
        if depth is not None:
            v.co -= way * (back + clear * size - depth)
    bm.to_mesh(ob.data)
    bm.free()


# Cloth that swings on the cloth bones (see cloth_bones.py) never hides anything:
# when it lifts, whatever is under it must still be there.
SWINGS = ("Chest_HauberkSkirt", "Chest_LeineSkirt", "Chest_RobeSkirt", "Chest_ShirtTail", "Belt_", "Back_", "Head_Cowl", "Head_Hood")

# ...and this one swings far enough to show its own inside, so that stays too.
LINED = ("Chest_ShirtTail",)

# Pieces the game hides under a hood or helmet (merge_kit.py HAIR) never hide anything either: the
# scalp shell and skin under them must be whole, or the bare head has see-through holes.
HIDEABLE = ("Head_Hair", "Head_HairTie")


def worn():
    return [o for o in bpy.data.objects if o.type == "MESH" and o.parent_type != "BONE"
            and o.name != "Body" and not o.name.startswith("Body_") and not o.name.endswith("Cards")]  # see-through


def occluders():
    """The worn pieces that always stay put over whatever they cover."""
    return [o for o in worn() if not o.name.startswith(SWINGS) and o.name not in HIDEABLE]


def mask_layers():
    """Remove faces of inner layers (an aketon under a hauberk) that outer layers hide,
    so they cannot poke through after decimation."""
    out = []
    for o in worn():
        occ = [g for g in occluders() if g is not o]
        if occ and o.name not in KEEP and o.name not in LINED:
            # layers bend apart in motion (the arms come down from the rest pose): mask an inner
            # layer wherever the outer one is near, even if a tilted ray slips past a curve
            a, b = mask_body(o, occ, reach=0.05, margin=1, need=0)
            if b < a:
                out.append((o.name, a, b))
    return out


def mask_body(body, gear=None, reach=0.06, margin=3, need=5):
    """Delete faces of `body` whose vertices are all covered by `gear` (rest pose)."""
    dg = bpy.context.evaluated_depsgraph_get()
    if gear is None:
        gear = occluders()
    trees = []
    for o in gear:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.transform(o.matrix_world)
        trees.append(BVHTree.FromBMesh(bm))
        bm.free()
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.normal_update()
    mw = body.matrix_world

    def hit(origin, d):
        return any(t.ray_cast(origin, d, reach)[0] is not None for t in trees)

    covered = set()
    for v in bm.verts:
        n = (mw.to_3x3() @ v.normal).normalized()
        p = mw @ v.co + n * 0.001
        # the normal and four tilted rays must all hit gear, so edges stay closed
        t1 = n.orthogonal().normalized()
        t2 = n.cross(t1)
        dirs = [n] + [(n + t * 0.7).normalized() for t in (t1, -t1, t2, -t2)]
        if hit(p, n) and sum(hit(p, d) for d in dirs) >= need:
            covered.add(v.index)
    bm.verts.ensure_lookup_table()
    for _ in range(margin):  # give back a margin of skin under hems and cuffs, so no gap opens in motion
        edge = {v.index for v in bm.verts if v.index in covered
                and any(n.index not in covered for e in v.link_edges for n in e.verts)}
        covered -= edge
    dead = [f for f in bm.faces if all(v.index in covered for v in f.verts)]
    before = len(bm.faces)
    bmesh.ops.delete(bm, geom=dead, context="FACES_ONLY")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(body.data)
    bm.free()
    body.data.update()
    del dg
    return before, len(body.data.polygons)


# Close-fitting legwear seals the skin under it: the thin gap collapses where knees bend, so the body
# faces under it are removed by bone rather than by rays. piece -> (bones it covers, lowest z it covers)
HAND_BONES = {s + n for s in ("Left", "Right") for n in
              ["Hand"] + [f + p for f in ("Thumb", "Index", "Middle", "Ring", "Little")
                          for p in ("Metacarpal", "Proximal", "Intermediate", "Distal")]}
TORSO = {"Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder"}
SEALS = {"Legs_Hose": ({"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"}, 0.30, 9.0),
         "Hands_Gloves": (HAND_BONES, 0.0, 9.0),
         # trews cover the hips and thighs: no skin at the groin or thigh in wide, bent-leg poses
         "Legs_Trews": ({"Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"}, 0.22, 1.05),
         # body shirts: the chest and back skin can't show through mail or cloth in motion
         "Chest_Hauberk": (TORSO, 1.0, 1.47), "Chest_Aketon": (TORSO, 1.0, 1.47),
         "Chest_Leine": (TORSO, 1.0, 1.47), "Chest_Robe": (TORSO, 1.0, 1.47),
         # castaway rags: torn edges only (no holes), so the skin under them can go; deep bends
         # in captured motion (knee ~120, shoulder ~160 deg) would push it through
         "Chest_Shirt": (TORSO | {"Hips"}, 0.95, 1.47),
         "Legs_Breeches": ({"Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"}, 0.52, 1.05)}
# The torn V at the front of a shirt (build_gear.open_collar) shows skin that its seal must leave:
# piece -> (half width, lowest z). Beside the V the seal still goes up to the shoulder seam.
OPEN_COLLARS = {"Chest_Shirt": (0.075, 1.4)}
# Between the neck and the shoulder seam the skin leans on the neck and the upper arm as much as on the
# torso, and a broad shoulder comes through the cloth when the arm is raised, so it goes by place instead:
# piece -> (from x, to x, lowest z, highest z at the first x, rising outward so the skin by the neck stays)
SHOULDER_SEALS = {"Chest_Shirt": (0.075, 0.2, 1.35, 1.545)}
# Arms raised overhead stretch the skin out of a sleeve or glove cuff: where a sleeve covers the
# whole upper arm and a glove or wrap meets that sleeve on the forearm, the arm skin is removed too.
UPPER_ARMS = {"LeftUpperArm", "RightUpperArm"}
LOWER_ARMS = {"LeftLowerArm", "RightLowerArm"}
ARM_SEALS = [("Chest_Aketon", UPPER_ARMS), ("Chest_Leine", UPPER_ARMS), ("Chest_Robe", UPPER_ARMS),
             (("Chest_Aketon", "Hands_Gloves"), LOWER_ARMS), (("Chest_Robe", "Hands_Wraps"), LOWER_ARMS)]  # stylised hands are big: knuckles pushed through the leather


# An inner layer fully hidden by an outer one loses its torso faces by bone: in motion the layers
# slide and the inner one shows through in patches. inner -> (outer, bones, z range kept hidden)
LAYER_SEALS = {"Chest_Aketon": ("Chest_Hauberk", {"Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder"},
                                (1.0, 1.5))}


def seal_layers():
    out = []
    objs = {o.name: o for o in worn()}
    for inner, (outer, bones, (z0, z1)) in LAYER_SEALS.items():
        if inner not in objs or outer not in objs:
            continue
        o = objs[inner]
        names = {g.index: g.name for g in o.vertex_groups}
        hide = set()
        for v in o.data.vertices:
            ws = {names[g.group]: g.weight for g in v.groups if g.weight > 0}
            z = (o.matrix_world @ v.co).z
            if ws and max(ws, key=ws.get) in bones and z0 < z < z1:
                hide.add(v.index)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        before = len(bm.faces)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v.index in hide for v in f.verts)], context="FACES_ONLY")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        o.data.update()
        out.append((inner, before, len(o.data.polygons)))
    return out


def seal_body(body):
    """Delete body faces whose vertices all lean on bones a sealing piece covers. The heights in SEALS are
    the male base's; on a shorter body they come down with it, or the skin in an open collar goes too."""
    size = skeleton_size(bpy.data.objects["Skeleton"])
    before = len(body.data.polygons)
    entries = list(SEALS.items()) + [(need, (bones, 0.0, 9.0)) for need, bones in ARM_SEALS]
    for piece, (bones, zmin, zmax) in entries:
        need = (piece,) if isinstance(piece, str) else piece
        if not all(any(o.name.startswith(p) for o in worn()) for p in need):
            continue
        zmin, zmax = zmin * size, zmax * size
        half, collar_z = (k * size for k in OPEN_COLLARS.get(need[0], (0.0, 9.0)))
        x0, x1, seam_z, seam_top = (k * size for k in SHOULDER_SEALS.get(need[0], (9.0, 9.0, 9.0, 0.0)))
        names = {g.index: g.name for g in body.vertex_groups}
        inside = set()
        for v in body.data.vertices:
            at = body.matrix_world @ v.co
            if at.y < 0 and abs(at.x) < half and at.z > collar_z:
                continue
            ws = {names[g.group]: g.weight for g in v.groups if g.weight > 0}
            on = sum(w for n, w in ws.items() if n in bones)
            seam = x0 < abs(at.x) < x1 and seam_z < at.z < seam_top + abs(at.x) - x0
            if seam or (on >= 0.6 * (sum(ws.values()) or 1) and zmin < at.z < zmax):
                inside.add(v.index)
        bm = bmesh.new()
        bm.from_mesh(body.data)
        dead = [f for f in bm.faces if all(v.index in inside for v in f.verts)]
        bmesh.ops.delete(bm, geom=dead, context="FACES_ONLY")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(body.data)
        bm.free()
        body.data.update()
    return before, len(body.data.polygons)


BODY_BUDGET = 9000  # visible skin after the mask (body v2 is 26.8k whole)
DENSE_KEEP = ("Head", "Jaw", "Neck")  # face keeps its detail; boundaries of the mask stay clean
# hands and fingers are fully protected: thinned, the finger loops collapsed into three- or four-sided
# wedges and a closed fist read as claws (weapon thread, 21 Dec)
HAND_KEEP = ("Hand", "Thumb", "Index", "Middle", "Ring", "Little")
# the hero's bare arms and shins keep every loop: thinned like covered skin, a forearm came down to some
# 60 triangles, a straight tube with a corner for an elbow (27 Dec)
LIMB_KEEP = ("UpperArm", "LowerArm", "LowerLeg")


def decimate_body(body, budget=BODY_BUDGET, limbs=()):
    """Thin out the masked body to its budget, sparing the face, hands, LIMBS and the mask edges."""
    before = tris(body)
    if before <= budget:
        return before, before
    g = body.vertex_groups[protect_hems(body)]
    names = [vg.name for vg in body.vertex_groups]
    face, hand, limb = [], [], []
    for v in body.data.vertices:
        if v.groups:
            best = max(v.groups, key=lambda x: x.weight if names[x.group] != "lod_keep" else -1)
            bn = names[best.group]
            if bn in DENSE_KEEP:
                face.append(v.index)
            elif any(k in bn for k in HAND_KEEP) and "Half" not in bn:
                hand.append(v.index)
            elif any(k in bn for k in limbs):
                limb.append(v.index)
    g.add(face, 0.25, "REPLACE")  # face kept at near full detail (M, 21 Dec: much more face detail)
    g.add(hand, 0.3, "REPLACE")  # weight = how much may collapse: 0 keeps, 1 thins fully
    g.add(limb, 0.0, "REPLACE")
    activate(body)
    d = body.modifiers.new("lod0", "DECIMATE")
    d.ratio = budget / before
    d.use_collapse_triangulate = True
    d.vertex_group = g.name
    d.invert_vertex_group = False
    d.vertex_group_factor = 1.0
    bpy.ops.object.modifier_move_to_index(modifier="lod0", index=0)
    bpy.ops.object.modifier_apply(modifier="lod0")
    body.vertex_groups.remove(body.vertex_groups["lod_keep"])
    for p in body.data.polygons:
        p.use_smooth = True
    return before, tris(body)


def total_tris():
    return sum(tris(o) for o in bpy.data.objects if o.type == "MESH")


def spare_the_ceiling():
    """A hero with more hair than most pays for it with the shirt, which has the most to spare."""
    over = total_tris() - HERO_CEILING
    if over > 0:
        shirt = sum(tris(o) for o in worn() if o.name.startswith("Chest_") and o.name not in KEEP)
        for name, a, b in decimate_to_budget({"Chest": shirt - over}):
            print("DECIMATE for the hair", name, a, "->", b)


if WHAT == "body":
    path = os.path.join(OUT, "base_body.blend")
    bpy.ops.wm.open_mainfile(filepath=path)
    rename_eyes()
    bpy.ops.wm.save_as_mainfile(filepath=path)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_base_body.glb"), export_format="GLB",
                              use_selection=False, export_skins=True, export_apply=False)
    print("BODY_FIXED")
else:
    path = os.path.join(OUT, WHAT + "_kit.blend")
    bpy.ops.wm.open_mainfile(filepath=path)
    rename_eyes()
    body = bpy.data.objects["Body"]
    for name, a, b in decimate_to_budget(SLOT_BUDGET):
        print("DECIMATE", name, a, "->", b)
    if WHAT.startswith("castaway"):
        even_trunk(bpy.data.objects["Chest_Shirt"], skeleton_size(bpy.data.objects["Skeleton"]))
    for name, a, b in mask_layers():
        print("MASK layer", name, a, "->", b)
    for name, a, b in seal_layers():
        print("SEAL layer", name, a, "->", b)
    f0, f1 = mask_body(body)
    print("MASK body faces", f0, "->", f1)
    print("SEAL body faces", *seal_body(body))
    hero = WHAT.startswith("castaway")
    print("DECIMATE body", *(decimate_body(body, HERO_BODY_BUDGET, LIMB_KEEP) if hero else decimate_body(body)))
    if hero:
        spare_the_ceiling()
    print("TOTAL_TRIS", total_tris())
    bpy.ops.wm.save_as_mainfile(filepath=path)
