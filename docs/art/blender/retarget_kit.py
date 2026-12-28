"""Fit pass for a class kit (script-only Blender); originally moved v1-body kits onto v2.

Since 19 Dec the kits are modelled on the final body (build_gear.py + body_profile.py), so the
normal run passes the same body on both sides: the transfer is identity, and this script does the
fit work (snug layers, reshelled hoods/helm/aventail, belt cinch, push-out, re-skin, held items).

python retarget_kit.py V1_DIR V2_DIR warrior|ranger|mage
  reads  V1_DIR/<kit>_kit.blend   (straight from build_gear.py, before game_ready.py)
         V2_DIR/base_body.blend   (build_body_mh.py output)
  writes V2_DIR/<kit>_kit.blend   (then run game_ready.py, bake_kit.py, cloth_bones.py on V2_DIR)

The kit pieces were modelled around the v1 body. Instead of re-tuning every hand-set height
and radius in build_gear.py, the kit rides the v1 skeleton into v2's proportions: each v1
bone is posed to span the matching v2 bone (stretched along it, scaled across it by the
local body-width ratio), the deformation is applied, and the pieces are then re-skinned
from the v2 body and pushed clear of its skin. Rigid pieces (weapons, shields, trinkets)
follow their bone and are re-parented to the v2 skeleton.
"""
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import autorig  # noqa: E402

V1, V2, KIT = sys.argv[1], sys.argv[2], sys.argv[3]
CLEAR = 0.004  # minimum gap between a worn piece and the v2 skin (m)


def body_width(ob, arm, bone):
    """Mean distance of the verts that a bone dominates from the bone's axis."""
    b = arm.data.bones[bone]
    h, t = Vector(b.head_local), Vector(b.tail_local)
    g = ob.vertex_groups.get(bone)
    if g is None:
        return None
    d = []
    for v in ob.data.vertices:
        for vg in v.groups:
            if vg.group == g.index and vg.weight > 0.6:
                p = v.co
                u = (t - h)
                k = max(0.0, min(1.0, (p - h).dot(u) / u.length_squared))
                d.append((p - (h + u * k)).length)
    return float(np.median(d)) if len(d) > 10 else None


# hard pieces keep their shape: mapped box-to-box from their body region on v1 to v2
HARD = {"Belt_": ("Hips", "Spine")}  # spaulders are now shaped on the deltoid (build_gear.deltoid_lame)


def region_box(body, keys, xz_only_side=None):
    names = [g.name for g in body.vertex_groups]
    P = []
    for v in body.data.vertices:
        if v.groups:
            g = max(v.groups, key=lambda g: g.weight)
            if any(k in names[g.group] for k in keys):
                P.append(body.matrix_world @ v.co)
    P = np.array(P)
    return P.min(0), P.max(0)


def hard_keys(name):
    return next((v for k, v in HARD.items() if name.startswith(k)), None)


EYE_Z = None  # set in main() from the v2 skeleton


def fit_hard(o, rest, box1, box2, bvh):
    """Map a hard piece box-to-box (its body region on v1 -> on v2), then grow it a little
    about its centre if it still touches the skin."""
    (lo1, hi1), (lo2, hi2) = box1, box2
    k = (hi2 - lo2) / np.maximum(hi1 - lo1, 1e-6)
    if o.name.startswith("Head_"):
        # helmets sit on the crown: one scale from the head's width/depth, anchored at the top
        k[:] = (k[0] + k[1]) / 2
        top1 = np.array([(lo1[0] + hi1[0]) / 2, (lo1[1] + hi1[1]) / 2, hi1[2]])
        top2 = np.array([(lo2[0] + hi2[0]) / 2, (lo2[1] + hi2[1]) / 2, hi2[2]])
        P = top2 + (rest - top1) * k
    else:
        P = lo2 + (rest - lo1) * k
    c = P.mean(0)
    need = 0.006 if o.name.startswith("Head_") else CLEAR  # helmets: a thin arming cap, no bucket
    for k in range(-15, 13):  # shrink to fit if it floats, grow if it cuts in
        s = 1 + 0.01 * k
        Q = c + (P - c) * s
        gaps = []
        for q in Q[::3]:
            loc, nrm, _, _ = bvh.find_nearest(Vector(q))
            if loc is not None:
                gaps.append((Vector(q) - loc).dot(nrm))
        # helmets: judge the shell by its 5th-percentile gap (rims near the nose may touch)
        worst = float(np.percentile(gaps, 5)) if o.name.startswith("Head_") else min(gaps)
        if worst >= need:
            break
    if o.name.startswith("Head_Bascinet") and EYE_Z is not None:
        # the brim (lowest point of the shell at the front centre) stays above the eyes
        front = Q[(np.abs(Q[:, 0] - c[0]) < 0.02) & (Q[:, 1] < c[1])]
        if len(front):
            lift = EYE_Z + 0.022 - front[:, 2].min()
            if lift > 0:
                Q = Q + np.array([0.0, 0.0, lift])
    for v, q in zip(o.data.vertices, Q):
        v.co = Vector(q)


# Snug fit: mid-surface gap to the skin (m) for close-fitting layers, inner to outer.
# Natural layering: trews/gloves on the skin, padding over it, mail over the padding.
# (the castaway shirt and breeches are cloth-simulated in build_gear.drape, so they keep their drape)
SNUG = {"Legs_Trews": 0.006, "Legs_Hose": 0.005, "Hands_Gloves": 0.006, "Hands_Wraps": 0.005, "Hands_Bracers": 0.012,
        "Chest_Aketon": 0.009, "Chest_Leine": 0.008, "Chest_Robe": 0.012, "Chest_Jerkin": 0.016,
        "Chest_Hauberk": 0.023, "Feet_Boots": 0.010, "Feet_Brogues": 0.008, "Feet_SoftBoots": 0.008}
# belt centre-line gap to the skin: over a gambeson (starter) or over mail (full kit)
BELT_GAP = {"starter": 0.026, "full": 0.04}
ONE_BONE = {"Head_HairTie": "Head"}  # small hard pieces that must not bend: all weight on one bone
KEEP_FOLDS = 0.35  # share of the small-scale shape (folds, quilting) kept around the new gap


# Pieces that follow the body surface so closely that a v1 -> v2 transfer misplaces them: they are
# rebuilt as a shell of the v2 body. name -> (bones it covers, lowest z as a share of body height,
# |x| limit, gap to the skin, thickness)
HOOD = {"Head", "Jaw", "Neck", "UpperChest", "LeftShoulder", "RightShoulder"}
# (..., face opening, crown peak (up, back) in m)
RESHELL = {"Head_Aventail": ({"Neck", "UpperChest", "Chest", "LeftShoulder", "RightShoulder"},
                             0.76, 0.21, 0.03, 0.006, False, (0.0, 0.0)),
           "Head_Hood": (HOOD, 0.77, 0.24, 0.05, 0.007, True, (0.035, 0.05)),
           "Head_Cowl": (HOOD, 0.75, 0.26, 0.065, 0.008, True, (0.035, 0.05)),
           # the bascinet hugs the skull over a thin arming cap and rises to a low point
           "Head_Bascinet": ({"Head", "Neck"}, 0.855, 0.2, 0.011, 0.006, True, (0.028, 0.006))}


def reshell(o, body, spec):
    """Replace o's mesh by a relaxed, pushed-out, thickened shell of `body` over the given bones."""
    import bmesh

    bones, zmin, xlim, gap, thick, face, (peak_up, peak_back) = spec
    names = {g.index: g.name for g in body.vertex_groups}
    height = max((body.matrix_world @ v.co).z for v in body.data.vertices)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.transform(body.matrix_world)
    dl = bm.verts.layers.deform.active
    bm.verts.ensure_lookup_table()
    dom = {}
    for v in bm.verts:
        ws = v[dl]
        dom[v.index] = names[max(ws.keys(), key=lambda k: ws[k])] if ws else None
    head = [v.co for v in bm.verts if dom[v.index] in ("Head", "Jaw")]
    y0, y1 = min(c.y for c in head), max(c.y for c in head)
    chin = min(c.z for c in head if c.y < y0 + 0.3 * (y1 - y0))  # lowest point of the face
    # leave the forehead under the brim (a helm comes down to the eyebrows)
    brow = max(c.z for c in head) - (0.098 if "Bascinet" in o.name else 0.08)

    def in_face(c):  # hoods: an open oval over the face (front is -Y)
        return c.y < y0 + 0.5 * (y1 - y0) and chin - 0.01 < c.z < brow and abs(c.x) < 0.062

    def throat(c):  # a helm comes down behind the ears and over the nape, never over the throat
        return "Bascinet" in o.name and c.y < y0 + 0.55 * (y1 - y0) and c.z < chin + 0.01

    drop = [v for v in bm.verts if dom[v.index] not in bones or v.co.z < zmin * height
            or abs(v.co.x) > xlim or (face and in_face(v.co)) or throat(v.co)]
    bmesh.ops.delete(bm, geom=drop, context="VERTS")
    mats = [m for m in o.data.materials]
    bm.to_mesh(o.data)
    bm.free()
    o.data.materials.clear()
    for m in mats:
        o.data.materials.append(m)
    for p in o.data.polygons:
        p.material_index = 0
    o.matrix_world = Matrix.Identity(4)
    sm = o.modifiers.new("relax", "SMOOTH")
    sm.factor, sm.iterations = 1.0, 30 if face else 20
    d = o.modifiers.new("push", "DISPLACE")
    d.mid_level, d.strength = 0.0, gap
    so = o.modifiers.new("thick", "SOLIDIFY")
    so.thickness, so.offset, so.use_rim = thick, 1.0, True
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        if m.type in ("SMOOTH", "DISPLACE", "SOLIDIFY"):
            bpy.ops.object.modifier_apply(modifier=m.name)
    if peak_up or peak_back:  # hoods fall back into a soft peak; the helm rises to a low point
        top = max(v.co.z for v in o.data.vertices)
        for v in o.data.vertices:
            k = max(0.0, v.co.z - (brow - 0.02)) / max(top - brow + 0.02, 1e-6)
            v.co.z += peak_up * k ** (2 if face and peak_back > 0.02 else 4)
            v.co.y += peak_back * k * k
    # relaxing shrinks the shell over convex parts (the crown): push it back clear of the skin
    bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    for v in o.data.vertices:
        loc, nrm, _, _ = bvh.find_nearest(v.co)
        if loc is not None and (v.co - loc).dot(nrm) < gap * 0.7:
            v.co = loc + nrm * (gap * 0.7)
    o.data.shade_smooth()


def trunk_bvh(body, bones=("Hips", "Spine", "Chest", "LeftUpperLeg", "RightUpperLeg")):
    """BVH of the body faces that belong to the trunk and thighs (no arms or hands)."""
    names = {g.index: g.name for g in body.vertex_groups}
    trunk = set()
    for v in body.data.vertices:
        ws = {names[g.group]: g.weight for g in v.groups if g.weight > 0}
        if ws and max(ws, key=ws.get) in bones:
            trunk.add(v.index)
    mw = body.matrix_world
    verts = [mw @ v.co for v in body.data.vertices]
    polys = [list(p.vertices) for p in body.data.polygons if all(i in trunk for i in p.vertices)]
    return BVHTree.FromPolygons(verts, polys)


def snug(o, bvh, target, radius=0.02, smooth=True):
    """Pull a close layer onto the body: the locally averaged skin gap goes to TARGET, the
    shell's thickness and some of its fold detail stay. Feet keep their sole/toe shape."""
    from scipy.spatial import cKDTree

    P = np.array([v.co for v in o.data.vertices])
    D = np.zeros(len(P))
    Nn = np.zeros((len(P), 3))
    for i, p in enumerate(P):
        loc, nrm, _, _ = bvh.find_nearest(Vector(p))
        if loc is not None:
            D[i] = (Vector(p) - loc).dot(nrm)
            Nn[i] = nrm
    tree = cKDTree(P)
    Ds = np.array([D[ix].mean() for ix in tree.query_ball_point(P, radius)])  # spans both shell faces
    shift = target - Ds
    if o.name.startswith("Feet_"):
        shift = np.where(P[:, 2] < 0.06, 0.0, shift)  # soles and toes keep their shape
    P2 = P + Nn * shift[:, None]
    # fold detail: damp the deviation from the local mean surface
    dev = D - Ds
    P2 -= Nn * ((1 - KEEP_FOLDS) * np.clip(dev - 0.008, 0, None))[:, None]
    for v, q in zip(o.data.vertices, P2):
        v.co = Vector(q)
    # light smoothing takes the faceted, blocky look off (open hems stay put)
    import bmesh

    if smooth:
        smooth_pinned(o)
    for v in o.data.vertices:  # nothing may end up under the skin
        loc, nrm, _, _ = bvh.find_nearest(v.co)
        if loc is not None and (v.co - loc).dot(nrm) < CLEAR:
            v.co = loc + nrm * CLEAR
    after = []
    for v in o.data.vertices:
        loc, nrm, _, _ = bvh.find_nearest(v.co)
        if loc is not None:
            after.append((v.co - loc).dot(nrm))
    return float(np.median(Ds)), float(np.median(after))


# skirts are gathered in at the waist (under the belt) and hang free below: top-of-skirt gap (m)
GATHER = {"Chest_HauberkSkirt": 0.026, "Chest_LeineSkirt": 0.016, "Chest_RobeSkirt": 0.02, "Chest_ShirtTail": 0.022}


SEWN = {"Chest_ShirtTail": "Chest_Shirt"}  # loose parts of a garment and the part they belong to


def gather(o, bvh, target, band=0.12):
    """Pull the top BAND metres of a hanging skirt in to TARGET from the skin, fading to no
    change at the bottom of the band. Only ever pulls in; the local mean gap is used so the
    cloth keeps its thickness."""
    from scipy.spatial import cKDTree

    P = np.array([v.co for v in o.data.vertices])
    zt = P[:, 2].max()
    w = np.clip((P[:, 2] - (zt - band)) / band, 0.0, 1.0) ** 1.5
    D = np.zeros(len(P))
    N = np.zeros((len(P), 3))
    for i, p in enumerate(P):
        if w[i] <= 0:
            continue
        loc, nrm, _, _ = bvh.find_nearest(Vector(p))
        if loc is not None:
            D[i] = (Vector(p) - loc).dot(nrm)
            N[i] = nrm
    Ds = np.array([D[ix].mean() for ix in cKDTree(P).query_ball_point(P, 0.02)])
    pull = np.clip(Ds - target, 0.0, None) * w
    for v, p, n, s in zip(o.data.vertices, P, N, pull):
        v.co = Vector(p - n * s)
    o.data.update()
    top = w > 0.9
    return float(np.median(Ds[top] - pull[top])) if top.any() else 0.0


def sew(tail, shirt, legs, band=0.07, tuck=0.035, clear=0.006):
    """Make a shirt and its loose tail read as one garment. The tail's top edge comes to lie flush with
    the shirt's outside and leaves it again over BAND m; the shirt under it ends TUCK m further down,
    CLEAR m further in, so the two can't cut through each other. The waistband of LEGS stops lower than the
    seam, and the tail stays outside it all the way down: wide hips came through."""
    import bmesh

    out = BVHTree.FromObject(shirt, bpy.context.evaluated_depsgraph_get())
    top = max(v.co.z for v in tail.data.vertices)
    mid = Vector((0.0, sum(v.co.y for v in tail.data.vertices) / len(tail.data.vertices), 0.0))
    end = min(v.co.z for v in shirt.data.vertices) + 0.012  # no shirt to follow below this
    normals = [v.normal.copy() for v in tail.data.vertices]
    for v, n in zip(tail.data.vertices, normals):
        w = max(0.0, 1.0 - (top - v.co.z) / band)
        if w <= 0:
            continue
        w = w * w * (3 - 2 * w)
        away = Vector((v.co.x, v.co.y - mid.y, 0.0)).normalized()
        hit = out.ray_cast(Vector((v.co.x, v.co.y, max(end, v.co.z))) + away * 0.03, -away, 0.09)[0]
        if hit is not None:
            hit.z = v.co.z
            v.co = v.co.lerp(hit - away * (0.0 if n.dot(away) > 0 else 0.004), w)
    bm = bmesh.new()
    bm.from_mesh(legs.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, top - tuck * 0.6),
                           plane_no=(0, 0, 1), clear_outer=True)
    bm.to_mesh(legs.data)
    bm.free()
    under = BVHTree.FromObject(legs, bpy.context.evaluated_depsgraph_get())
    for v, n in zip(tail.data.vertices, normals):
        away = Vector((v.co.x, v.co.y - mid.y, 0.0)).normalized()
        hit = under.ray_cast(v.co + away * 0.05, -away, 0.1)[0]
        if hit is not None:
            short = (0.007 if n.dot(away) > 0 else 0.003) - (v.co - hit).dot(away)
            v.co += away * max(0.0, short)
    bm = bmesh.new()
    bm.from_mesh(shirt.data)
    for z, below in ((top - 0.001, False), (top - tuck, True)):
        faces = [f for f in bm.faces if any(v.co.z < top + 0.03 for v in f.verts)
                 and all(abs(v.co.x) < 0.3 for v in f.verts)]
        geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, z), plane_no=(0, 0, -1), clear_outer=below)
    for v in bm.verts:
        if v.co.z < top - 0.0005 and abs(v.co.x) < 0.3:
            away = Vector((v.co.x, v.co.y - mid.y, 0.0)).normalized()
            v.co -= away * clear * min(1.0, 0.4 + (top - v.co.z) / 0.01)
    bm.to_mesh(shirt.data)
    bm.free()


def belts_over_layers(worn, clear=0.004, reach=0.05):
    """Belts, sashes and what hangs on them sit on top of every garment: wherever a skirt or
    tunic still lies outside a belt, the belt is moved out past it (the shift is spread along
    the belt so it stays one band)."""
    from scipy.spatial import cKDTree

    # garments a belt is worn over (cloaks and sleeves hang outside it)
    others = [o for o in worn if o.name.startswith(("Chest_", "Legs_")) and "Sleeve" not in o.name]
    belts = [o for o in worn if o.name.startswith("Belt_")]
    if not others or not belts:
        return
    dg = bpy.context.evaluated_depsgraph_get()
    trees = [BVHTree.FromObject(o, dg) for o in others]
    allP = np.array([v.co for o in belts for v in o.data.vertices])
    centre = allP.mean(0)
    shift = np.zeros(len(allP))
    who = [""] * len(allP)
    dirs = np.zeros((len(allP), 3))
    for i, p in enumerate(allP):
        d = Vector((p[0] - centre[0], p[1] - centre[1], 0.0))
        if d.length < 1e-6:
            continue
        d.normalize()
        dirs[i] = d
        far = 0.0
        for t, og in zip(trees, others):  # last garment surface outward of this belt point, within reach
            o = Vector(p)
            travelled = 0.0
            while travelled < reach:
                loc, _, _, dist = t.ray_cast(o, d, reach - travelled)
                if loc is None:
                    break
                travelled += dist + 1e-4
                if travelled > far:
                    far, who[i] = travelled, og.name
                o = loc + d * 1e-4
        if far > 0:
            shift[i] = far + clear
    if shift.max() <= 0:
        return
    i = int(shift.argmax())
    print("BELT worst at", np.round(allP[i], 3), who[i], round(float(shift[i]), 3))
    k = 0
    worst = 0.0
    for o in belts:
        n = len(o.data.vertices)
        P, S, Dd = allP[k:k + n], shift[k:k + n], dirs[k:k + n]
        k += n
        if S.max() <= 0:
            continue
        if any(t in o.name for t in ("Pouch", "Skean", "Buckle")):  # hanging items move as one
            move = Dd.mean(0) * S.max()
            Q = P + move
        else:  # bands: spread each local shift along the band, then soften it
            tree = cKDTree(P)
            m = np.array([S[ix].max() for ix in tree.query_ball_point(P, 0.025)])
            m = np.array([m[ix].mean() for ix in tree.query_ball_point(P, 0.05)])
            Q = P + Dd * m[:, None]
        for v, q in zip(o.data.vertices, Q):
            v.co = Vector(q)
        o.data.update()
        worst = max(worst, float(S.max()))
    print("BELTS OVER LAYERS max %.1f cm" % (worst * 100))


def smooth_pinned(o):
    """Light Laplacian smoothing (takes the faceted look off) with open hems held still.
    Not for closed rings such as belts: smoothing shrinks a ring and volume preservation then
    blows it back up, off the body."""
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(o.data)
    hem = {v.index for e in bm.edges if e.is_boundary for v in e.verts}
    bm.verts.ensure_lookup_table()
    for _ in range(2):
        hem |= {n.index for i in list(hem) for e in bm.verts[i].link_edges for n in e.verts}
    bm.free()
    g = o.vertex_groups.new(name="snug_w")
    g.add(range(len(o.data.vertices)), 1.0, "REPLACE")
    g.add(list(hem), 0.0, "REPLACE")
    m = o.modifiers.new("snug_smooth", "LAPLACIANSMOOTH")
    m.iterations, m.lambda_factor, m.use_volume_preserve = 3, 0.4, True
    m.vertex_group = g.name  # hems and their next rings stay put
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)
    o.vertex_groups.remove(o.vertex_groups["snug_w"])  # g is stale after the apply


def limb_frame(arm, bone):
    """Anatomical frame (rest, armature space) for a rigid item's parent bone, plus a size.

    Hands: origin at the wrist, Y to the middle-finger knuckle, X across the knuckles toward
    the index finger. Forearms: Y from elbow to wrist, X the same across-knuckle direction.
    Built from joint positions, so bone roll conventions (which differ between bodies) drop out.
    Returns (Matrix 4x4, size) or None for other bones."""
    side = "Left" if bone.startswith("Left") else "Right"
    B = arm.data.bones
    if not all(side + n in B for n in ("Hand", "MiddleProximal", "IndexProximal", "LittleProximal")):
        return None
    wrist = B[side + "Hand"].head_local
    across = B[side + "IndexProximal"].head_local - B[side + "LittleProximal"].head_local
    if bone == side + "Hand":
        o, y = wrist, B[side + "MiddleProximal"].head_local - wrist
    elif bone == side + "LowerArm":
        o, y = B[side + "LowerArm"].head_local, wrist - B[side + "LowerArm"].head_local
    else:
        return None
    size = y.length
    y = y.normalized()
    x = (across - y * across.dot(y)).normalized()
    z = x.cross(y)
    F = Matrix((x, y, z)).transposed().to_4x4()
    F.translation = o
    return F, size


def main():
    bpy.ops.wm.open_mainfile(filepath=os.path.join(V1, KIT + "_kit.blend"))
    body1, arm1 = bpy.data.objects["Body"], bpy.data.objects["Skeleton"]
    with bpy.data.libraries.load(os.path.join(V2, "base_body.blend"), link=False) as (src, dst):
        dst.objects = list(src.objects)
    for o in dst.objects:
        bpy.context.scene.collection.objects.link(o)
    arm2 = next(o for o in dst.objects if o.type == "ARMATURE")
    body2 = next(o for o in dst.objects if o.type == "MESH" and o.name.startswith("Body") and "Eye" not in o.name)
    # the v2 data came in with ".001" names; rename after the v1 originals are gone
    N = {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in arm2.data.bones}
    girth = {}
    for b in arm1.data.bones:
        if b.name in N:
            w1, w2 = body_width(body1, arm1, b.name), body_width(body2, arm2, b.name)
            if w1 and w2:
                girth[b.name] = 1.0 if "Hand" in b.name else min(1.4, max(0.7, w2 / w1))
    EYES = ("Body_EyeLeft", "Body_EyeRight", "LeftEye", "RightEye")
    scale0 = {o.name: o.matrix_world.to_scale() for o in bpy.data.objects}
    # where each bone-parented item sits with the skeleton at REST (the kit file may be posed)
    rest_mw = {}
    for o in bpy.data.objects:
        if o.parent_type == "BONE" and o.parent is not None:
            bb = o.parent.data.bones[o.parent_bone]
            rest_mw[o.name] = (o.parent.matrix_world @ bb.matrix_local @ Matrix.Translation((0, bb.length, 0))
                               @ o.matrix_parent_inverse @ o.matrix_basis)
    frames1 = {o.name: limb_frame(arm1, o.parent_bone) for o in bpy.data.objects
               if o.parent_type == "BONE" and o.parent is arm1}
    # pose the v1 skeleton onto the v2 joints; girth defaults to the stretch for unlisted bones
    # how far each worn vertex sits off the v1 skin (rest pose), to keep layers in order
    dg = bpy.context.evaluated_depsgraph_get()
    bvh1 = BVHTree.FromObject(body1, dg)
    off1, rest1, box1 = {}, {}, {}
    for o in bpy.data.objects:
        if o.type == "MESH" and o is not body1 and o.parent_type != "BONE" and o.name not in EYES:
            me = o.evaluated_get(dg).to_mesh()
            d = []
            for v in me.vertices:
                p = o.matrix_world @ v.co
                loc, nrm, _, _ = bvh1.find_nearest(p)
                d.append((p - loc).dot(nrm) if loc is not None else 1.0)
            off1[o.name] = np.array(d)
            rest1[o.name] = np.array([o.matrix_world @ v.co for v in me.vertices])
            if hard_keys(o.name):
                box1[o.name] = region_box(body1, hard_keys(o.name))
            o.evaluated_get(dg).to_mesh_clear()
    autorig.pose_proxy(arm1, {k: v for k, v in N.items() if k in arm1.data.bones}, girth, uniform=("Head",),
                        no_rotate=("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "Jaw", "LeftEye", "RightEye"))
    dg = bpy.context.evaluated_depsgraph_get()
    pieces = [o for o in bpy.data.objects if o.type == "MESH" and o not in (body1, body2)
              and o.name not in EYES and o.users_collection]
    pieces = [o for o in pieces if o.parent is arm1 or o.find_armature() is arm1]
    worn, rigid = [], []
    for o in pieces:
        mw = o.matrix_world.copy()
        if o.parent_type == "BONE":
            loc, rot, _ = mw.decompose()  # follow the bone but drop its stretch
            mw = Matrix.LocRotScale(loc, rot, scale0[o.name])
            rigid.append((o, o.parent_bone, mw))
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        o.modifiers.clear()
        me.transform(mw)  # a piece placed by its object transform (the hair tie) keeps its place
        old = o.data
        o.data = me
        bpy.data.meshes.remove(old)
        o.parent = None
        o.matrix_world = Matrix()
        worn.append(o)
    # swap in the v2 body and skeleton
    for o in [o for o in bpy.data.objects if o.name in EYES and o not in dst.objects]:
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.objects.remove(body1, do_unlink=True)
    bpy.data.objects.remove(arm1, do_unlink=True)
    for o in dst.objects:
        if o.name.endswith(".001"):
            o.name = o.name[:-4]
        if o.data is not None and o.type in ("MESH", "ARMATURE"):
            o.data.name = o.name
    body2, arm2 = bpy.data.objects["Body"], bpy.data.objects["Skeleton"]
    for m in bpy.data.materials:  # v2's Skin/Eye came in as .001 beside the v1 ones
        if m.name.endswith(".001") and m.name[:-4] in ("Skin", "Eye"):
            old = bpy.data.materials.get(m.name[:-4])
            if old is not None and old.users == 0:
                bpy.data.materials.remove(old)
            m.name = m.name[:-4]
    bvh = BVHTree.FromObject(body2, bpy.context.evaluated_depsgraph_get())
    global EYE_Z
    if "LeftEye" in arm2.data.bones:
        EYE_Z = (arm2.matrix_world @ arm2.data.bones["LeftEye"].head_local).z
    pushed = 0
    belt_move = None
    worn.sort(key=lambda o: o.name in SEWN)  # what is sewn on comes after what it is sewn to
    for o in worn:
        if o.name in box1 and len(rest1[o.name]) == len(o.data.vertices):
            fit_hard(o, rest1[o.name], box1[o.name], region_box(body2, hard_keys(o.name)), bvh)
            d1 = None
            verts_to_push = []
        else:
            d1 = off1.get(o.name)
            verts_to_push = o.data.vertices
        for v in verts_to_push:
            loc, nrm, _, _ = bvh.find_nearest(v.co)
            if loc is None:
                continue
            want = CLEAR
            if d1 is not None and v.index < len(d1) and 0 < d1[v.index] < 0.05:
                want = max(CLEAR, d1[v.index])  # close-fitting layer: keep its v1 gap
            d = (v.co - loc).dot(nrm)
            if d < want:  # only ever push out, along the skin normal, so shapes survive
                v.co = v.co + nrm * (want - d)
                pushed += 1
        if o.name in RESHELL:
            reshell(o, body2, RESHELL[o.name])
            print("RESHELL", o.name, len(o.data.polygons))
        if o.name == "Belt_Leather":  # the belt cinches over whatever is under it, all the way round
            P0 = np.array([v.co for v in o.data.vertices])
            # measured against the trunk only: in the rest pose the hands hang beside the belt
            before, after = snug(o, trunk_bvh(body2), BELT_GAP["starter" if "starter" in KIT else "full"],
                                 radius=0.05, smooth=False)
            belt_move = (P0, np.array([v.co for v in o.data.vertices]) - P0)
            print("BELT gap %.1f -> %.1f cm" % (before * 100, after * 100))
        elif o.name.startswith("Belt_Buckle") and belt_move is not None:
            from scipy.spatial import cKDTree

            P0, dP = belt_move
            c = np.mean([v.co for v in o.data.vertices], axis=0)
            _, ix = cKDTree(P0).query(c, k=8)
            shift = Vector(dP[ix].mean(0))
            for v in o.data.vertices:
                v.co += shift
        if o.name in GATHER:
            print("GATHER", o.name, "gap %.1f cm" % (gather(o, trunk_bvh(body2), GATHER[o.name]) * 100))
        if o.name in SEWN:
            sew(o, bpy.data.objects[SEWN[o.name]], bpy.data.objects["Legs_Breeches"])
        key = next((k for k in SNUG if o.name.startswith(k)), None)
        if key and o.name not in box1 and "Skirt" not in o.name and "Tail" not in o.name:  # skirts hang
            before, after = snug(o, bvh, SNUG[key], radius=0.008 if o.name.startswith("Hands_") else 0.02)
            print("SNUG", o.name, "gap %.1f -> %.1f cm" % (before * 100, after * 100))
        o.vertex_groups.clear()
        autorig.transfer_weights(body2, o)
        if o.name in ONE_BONE:
            o.vertex_groups.clear()
            o.vertex_groups.new(name=ONE_BONE[o.name]).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        if o.name.startswith("Head_") and min(v.co.z for v in o.data.vertices) < arm2.data.bones["Hips"].head_local.z:
            raise SystemExit("%s sits below the hips: its place on the head was lost" % o.name)
        o.parent = arm2
        m = o.modifiers.new("Skeleton", "ARMATURE")
        m.object = arm2
    belts_over_layers(worn)
    for o, bone, mw in rigid:
        f1, f2 = frames1.get(o.name), limb_frame(arm2, bone)
        if f1 and f2:
            # move the item by the shift of its anchor (palm or mid-forearm) from v1 to v2;
            # orientation is kept, because the rig standard fixes it (haft along -Y at rest)
            (F1, s1), (F2, s2) = f1, f2
            anchor = Vector((0, 0.9 * s1, 0)) if bone.endswith("Hand") else Vector((0, 0.5 * s1, 0))
            p1 = F1 @ anchor
            p2 = F2 @ (anchor * (s2 / s1))
            mw = Matrix.Translation(p2 - p1) @ rest_mw[o.name]
        # otherwise the bone moved with the pose, so mw is already in v2 space: keep it
        o.parent = arm2
        o.parent_type = "BONE"
        o.parent_bone = bone
        bb = arm2.data.bones[bone]
        o.matrix_parent_inverse = (arm2.matrix_world @ bb.matrix_local
                                   @ Matrix.Translation((0, bb.length, 0))).inverted()
        o.matrix_world = mw
    print("RETARGET", KIT, "worn", len(worn), "rigid", len(rigid), "pushed", pushed,
          "girth", {k: round(v, 2) for k, v in girth.items() if "Thumb" not in k and "Index" not in k
                    and "Middle" not in k and "Ring" not in k and "Little" not in k})
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(V2, KIT + "_kit.blend"))


if __name__ == "__main__":
    main()
