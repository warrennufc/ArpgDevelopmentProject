"""Builds the each-uisce, the water-horse of Act 1, for the skeleton its script makes.

    python3 docs/art/blender/creatures/build_each_uisce.py
    python3 docs/art/blender/unpack_textures.py assets/models/creatures/each_uisce/each_uisce.glb

Writes assets/models/creatures/each_uisce/each_uisce.glb: one painted body (hide, kelp, chain,
teeth) and the eyes. Everything is made here, with fixed seeds: each_uisce_form.py sculpts the hide,
each_uisce_parts.py makes what it wears, each_uisce_paint.py paints both. Needs bpy, numpy, scipy
and scikit-image; takes under two minutes.

RIG is the rest pose of scripts/animation/mobs/each_uisce.gd; tests/unit/test_each_uisce_body.gd
fails if the two part ways.
"""
import sys
import tempfile
from pathlib import Path

import bpy  # first: it brings bmesh
import bmesh
import numpy as np
import scipy.sparse as sparse

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import each_uisce_form as form  # noqa: E402
import each_uisce_paint as paint  # noqa: E402
import each_uisce_parts as kit  # noqa: E402

OUT = HERE.parents[3] / "assets/models/creatures/each_uisce/each_uisce.glb"
HIDE_TRIANGLES = 8600
SEED = 157

# Joints of each leg in the creature's frame (y, z): left and right are mirrored in x.
FORE = (0.15, [(1.12, -0.58), (0.935241, -0.271046), (0.462463, -0.353989), (0.142574, -0.337412), (0.0, -0.43)])
HIND = (0.14, [(1.28, 0.52), (0.902056, 0.337678), (0.556923, 0.656714), (0.147224, 0.645), (0.0, 0.56)])
LEGS = [(-1, FORE), (1, FORE), (-1, HIND), (1, HIND)]


def rig():
    """Where every bone starts, by the names the game gives them."""
    rest = {}
    for i, (side, (x, joints)) in enumerate(LEGS):
        for k in range(4):
            rest["Leg%d_%d" % (i, k)] = np.array([side * x, *joints[k]])
    for name in ("Pelvis", "Chest", "Neck", "NeckTop", "Head", "Jaw"):
        rest[name] = np.zeros(3)
    for i in range(3):
        rest["Tail%d" % i] = np.array([0, 1.46 - 0.3 * i, 0.92])
    for i in range(9):
        rest["Chain%d" % i] = np.array([0, 1.57 - 0.13 * i, -1.4])
    return rest


REST = rig()
BONES = list(REST)
step = paint.step


def leg_shares(p, joints, soft):
    """Shares of a leg's four bones, handed over across the middle of each joint."""
    at = np.array(joints)
    way = np.diff(at, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    left = np.ones(len(p))
    shares = []
    for k in range(3):
        across = way[k] + way[k + 1]
        across /= np.linalg.norm(across)
        over = step(-soft[k], soft[k], (p[:, 1:] - at[k + 1]) @ across)
        shares.append(left * (1 - over))
        left = left * over
    return shares + [left]


def near_line(p, a, b):
    a, b = np.array(a), np.array(b)
    t = np.clip((p[:, 1:] - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p[:, 1:] - a - t[:, None] * (b - a), axis=1)


def fore_mask(p):
    """How far a point goes with the foreleg: all below the elbow, a little at the blade."""
    joints = FORE[1]
    arm = step(0.19, 0.06, near_line(p, joints[0], joints[1]))
    blade = 0.3 * step(0.2, 0.05, near_line(p, joints[0], (1.42, -0.3)))
    low = step(0.91, 0.86, p[:, 1]) + step(0.16, 0.08, near_line(p, joints[1], joints[2])) * step(1.0, 0.9, p[:, 1])
    mask = np.maximum(np.maximum(arm, blade) * step(0.03, 0.11, np.abs(p[:, 0])), np.minimum(low, 1))
    return mask * (p[:, 2] < 0.1)


def hind_mask(p):
    high = step(1.48, 1.18, p[:, 1]) * step(0.20, 0.38, p[:, 2]) * step(0.0, 0.08, np.abs(p[:, 0]))
    low = step(1.06, 0.95, p[:, 1]) * step(0.17, 0.26, p[:, 2])
    return np.maximum(high, low)


def trunk_shares(p, out):
    z, y = p[:, 2], p[:, 1]
    chest = np.interp(z, [-0.46, -0.24, 0.0, 0.24, 0.48, 0.7], [1, 0.85, 0.6, 0.35, 0.1, 0])
    way = np.array([0.707, -0.707])
    base = step(-0.17, 0.17, (p[:, 1:] - [1.42, -0.56]) @ way)
    middle = step(-0.14, 0.14, (p[:, 1:] - [1.72, -0.88]) @ way)
    skull = step(-0.045, 0.045, -1.075 - z) * (y > 1.5)
    middle = np.maximum(middle * base, skull)
    base = np.maximum(base, skull)
    s, h = paint.face_coords(p)
    jaw = step(0.005, -0.005, h - form.mouth(s)[0])
    back = step(0.05, -0.06, h + 0.07) * step(0.04, form.MOUTH_BACK, s)
    jaw = np.where(s > form.MOUTH_BACK, jaw, np.minimum(back, step(0.03, -0.03, h + 0.07))) * skull
    dock = step(0.86, 0.93, z) * step(1.5, 1.40, y)
    rows = {
        "Pelvis": (1 - chest) * (1 - dock),
        "Tail0": (1 - chest) * dock,
        "Chest": chest * (1 - base),
        "Neck": chest * (base - middle),
        "NeckTop": chest * (middle - skull),
        "Head": chest * (skull - jaw),
        "Jaw": chest * jaw,
    }
    for name, share in rows.items():
        out[:, BONES.index(name)] += share


def weigh(p):
    """Shares of every bone at points on the hide."""
    body = np.zeros((len(p), len(BONES)))
    trunk_shares(p, body)
    for i, (side, (_, joints)) in enumerate(LEGS):
        mask = (fore_mask if i < 2 else hind_mask)(p) * (p[:, 0] * side > 0)
        body *= (1 - mask)[:, None]
        soft = (0.075, 0.045, 0.03) if i < 2 else (0.085, 0.05, 0.03)
        for k, share in enumerate(leg_shares(p, joints, soft)):
            body[:, BONES.index("Leg%d_%d" % (i, k))] += share * mask
    return body


def smooth_weights(w, p, faces, rounds=5):
    """Lets the shares flow over the hide; lower legs, skull and hooves keep theirs."""
    a = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    links = sparse.coo_matrix((np.ones(len(a)), (a[:, 0], a[:, 1])), (len(p), len(p))).tocsr()
    links = links + links.T
    links = sparse.diags(1 / np.maximum(np.asarray(links.sum(1)).ravel(), 1)) @ links
    free = step(0.55, 0.8, p[:, 1]) * step(-1.14, -1.02, p[:, 2])
    for _ in range(rounds):
        w = w + (links @ w - w) * (0.6 * free)[:, None]
    return w


def tail_shares(p):
    w = np.zeros((len(p), len(BONES)))
    down = (1.46 - p[:, 1]) / 0.3
    one, two = step(0.72, 1.28, down), step(1.72, 2.28, down)
    for name, share in (("Tail0", 1 - one), ("Tail1", one - two), ("Tail2", two)):
        w[:, BONES.index(name)] = share
    return w


def mane_shares(p):
    """A strand follows its root, so that the neck does not stretch it."""
    w = weigh(np.tile(p[:3].mean(0), (len(p), 1)) * [0, 1, 1])
    loose = weigh(np.stack([np.zeros(len(p)), p[:, 1] + 0.12, p[:, 2]], -1))
    t = np.linspace(0, 1, len(p))[:, None] * 0.5
    return w * (1 - t) + loose * t


def leg_weed_shares(p):
    i = (2 if p[0, 2] > 0 else 0) + (1 if p[0, 0] > 0 else 0)
    w = np.zeros((len(p), len(BONES)))
    for k, share in enumerate(leg_shares(p, LEGS[i][1][1], (0.05, 0.05, 0.03))):
        w[:, BONES.index("Leg%d_%d" % (i, k))] = share
    return w


def to_blender(p):
    return np.stack([p[:, 0], -p[:, 2], p[:, 1]], -1)


def new_mesh(name, points, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(to_blender(points).tolist(), [], np.asarray(faces).tolist())
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    thing.select_set(True)
    return thing


def read_points(mesh):
    co = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3).astype(float)
    return np.stack([co[:, 0], co[:, 2], -co[:, 1]], -1)


def thin_out(points, faces):
    """The sculpt at game weight: more triangles for head, joints and feet than for the barrel."""
    thing = new_mesh("Sculpt", points, faces)
    p = points
    s, _ = paint.face_coords(p)
    want = np.full(len(p), 0.25)
    want[(s > -0.16) & (p[:, 2] < -1.08)] = 1.0
    for joint, far in [((0.46, -0.35), 0.1), ((0.55, 0.66), 0.11), ((0.14, -0.34), 0.07), ((0.15, 0.64), 0.07), ((0.93, -0.27), 0.14), ((0.9, 0.33), 0.14)]:
        want = np.maximum(want, 0.75 * step(far * 1.3, far * 0.8, np.linalg.norm(p[:, 1:] - joint, axis=1)))
    group = thing.vertex_groups.new(name="want")
    for level in np.unique(np.round(want, 1)):
        group.add(np.nonzero(np.round(want, 1) == level)[0].tolist(), float(1 - 0.85 * level), "REPLACE")
    change = thing.modifiers.new("Thin", "DECIMATE")
    change.ratio = HIDE_TRIANGLES / len(faces)
    change.vertex_group, change.vertex_group_factor = "want", 2.0
    bpy.ops.object.modifier_apply(modifier="Thin")
    bm = bmesh.new()
    bm.from_mesh(thing.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0002)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(thing.data)
    bm.free()
    return thing


def piece_of(p, n):
    """Which piece of the unwrapped hide a face belongs to."""
    side = (p[:, 0] > 0).astype(int)
    neck = (p[:, 1:] - [1.5, -0.62]) @ [0.707, -0.707] > 0
    piece = side + 2 * neck
    for first, mask, (x, _) in ((10, fore_mask(p), FORE), (20, hind_mask(p), HIND)):
        leg = (mask > 0.6) & (p[:, 1] < (0.93 if first == 10 else 1.02))
        inner = np.abs(p[:, 0]) < x
        piece = np.where(leg, first + side * 2 + inner, piece)
    sole = (p[:, 1] < 0.012) & (n[:, 1] < -0.7)
    piece = np.where(sole, 30 + side + 2 * (p[:, 2] > 0), piece)
    s, h = paint.face_coords(p)
    middle, half = form.mouth(s)
    mouth = (np.abs(h - middle) < half + 0.001) & (s > form.MOUTH_BACK) & (p[:, 2] < -1.2) & (s < 0.62)
    piece = np.where(mouth, 40 + side * 2 + (h > middle), piece)
    ear = (s < 0.0) & (h > 0.072) & (np.abs(p[:, 0]) > 0.03) & (p[:, 2] < -1.0)
    return np.where(ear, 50 + side * 2 + (n[:, 2] < 0), piece)


def whole_pieces(bm, piece):
    """Numbers the joined-up pieces; scraps of a few faces go to a neighbour."""
    for _ in range(6):
        number = np.full(len(piece), -1)
        scraps = 0
        count = 0
        for first in bm.faces:
            if number[first.index] >= 0:
                continue
            number[first.index], todo, mine, beside = count, [first], [], []
            while todo:
                face = todo.pop()
                mine.append(face.index)
                for other in [g for e in face.edges for g in e.link_faces if g != face]:
                    if piece[other.index] != piece[first.index]:
                        beside.append(piece[other.index])
                    elif number[other.index] < 0:
                        number[other.index] = count
                        todo.append(other)
            count += 1
            if len(mine) < 7 and beside:
                piece[mine] = max(set(beside), key=beside.count)
                scraps += 1
        if scraps == 0:
            break
    return number


def unwrap(thing):
    """Cuts the hide along its middle and the legs inside and out, and lays the pieces flat."""
    mesh = thing.data
    points = read_points(mesh)
    faces = np.array([f.vertices[:] for f in mesh.polygons])
    a, b, c = (points[faces[:, i]] for i in range(3))
    n = np.cross(b - a, c - a)
    area = np.linalg.norm(n, axis=1)
    piece = piece_of((a + b + c) / 3, n / np.maximum(area[:, None], 1e-12))
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    for _ in range(4):  # a face alone among others joins them
        for face in bm.faces:
            near = [piece[g.index] for e in face.edges for g in e.link_faces if g != face]
            for other in set(near):
                if near.count(other) >= 2:
                    piece[face.index] = other
    number = whole_pieces(bm, piece)
    for edge in bm.edges:
        edge.seam = len({number[f.index] for f in edge.link_faces}) > 1
    bm.to_mesh(mesh)
    bm.free()
    mesh.uv_layers.new(name="UVMap")
    in_edit(lambda: bpy.ops.uv.unwrap(method="MINIMUM_STRETCH", margin=0.0, iterations=40))
    uv = get_uv(mesh).reshape(-1, 3, 2)
    for i in range(number.max() + 1):  # every piece at its true size
        mine = uv[number == i]
        e, f = mine[:, 1] - mine[:, 0], mine[:, 2] - mine[:, 0]
        flat = np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]).sum()
        uv[number == i] = (mine - mine.mean((0, 1))) * np.sqrt(area[number == i].sum() / max(flat, 1e-9)) * 0.1
    # The hide has a strip less than the whole width: pack it widened, then squeeze it back.
    set_uv(mesh, uv.reshape(-1, 2) * [1 / kit.STRIP, 1])
    in_edit(lambda: bpy.ops.uv.pack_islands(rotate=True, rotate_method="ANY", margin=0.005, shape_method="CONCAVE"))
    uv = get_uv(mesh) * [kit.STRIP - 0.004, 1]
    print("hide in %d pieces, %.0f%% of its picture" % (number.max() + 1, 100 * used(uv) / kit.STRIP))
    return points, faces, uv


def used(uv):
    t = uv.reshape(-1, 3, 2)
    e, f = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    return np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]).sum() / 2


def in_edit(work):
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    work()
    bpy.ops.object.mode_set(mode="OBJECT")


def get_uv(mesh):
    layer = mesh.uv_layers[0].data
    uv = np.empty(len(layer) * 2)
    layer.foreach_get("uv", uv)
    return uv.reshape(-1, 2)


def set_uv(mesh, uv):
    mesh.uv_layers[0].data.foreach_set("uv", uv.ravel())


def split_points(points, faces, corner_uv):
    """Points doubled along the cuts, as the game stores them."""
    key = np.concatenate([faces.reshape(-1, 1), np.round(corner_uv * 1e5)], 1)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return faces.reshape(-1)[first], corner_uv[first], back.reshape(-1, 3)


def stick_barnacles(parts, field, points, normals, faces, dice):
    """The biggest shells, in the thick of the painted patches."""
    noise = paint.Noise(11)
    centre = points[faces].mean(1)
    placed = []
    for i in dice.permutation(len(centre)):
        p, n = centre[i], normals[faces[i]].mean(0)
        best = max(1 - np.linalg.norm((p - at) / radii) for at, radii in paint.PATCHES)
        foot = 0.1 < p[1] < 0.36 and abs(p[0]) > 0.15
        if (best < 0.1 and not (foot and dice.random() < 0.3)) or paint.salt(p[None], noise)[0] < 0.8:
            continue
        size = dice.uniform(0.006, 0.010) if foot else dice.uniform(0.012, 0.030)
        # In knots of a few, not sown evenly.
        if noise(p[None], 11)[0] < 0.05 or any(np.linalg.norm(p - q) < (size + r) * 0.95 for q, r in placed):
            continue
        placed.append((p, size))
        w = smooth_nearest(points, p)
        kit.barnacle(parts, p, kit.unit(n), size, w, dice)
        if len(placed) == 42:
            break
    return len(placed)


SKIN_WEIGHTS = []


def smooth_nearest(points, p):
    return SKIN_WEIGHTS[0][np.argmin(((points - p) ** 2).sum(1))]


def eyes():
    """Two almond eyes, on the skull."""
    parts = kit.Parts(BONES)
    for way in (-1, 1):
        at = form.head(way * (form.EYE[0] - 0.006), form.EYE[1], form.EYE[2])
        rows = []
        for a in np.linspace(0.0, np.pi, 7):
            b = np.linspace(0, 2 * np.pi, 10)[:, None]
            ring = np.sin(a) * (np.cos(b) * 0.021 * np.array([1.0, 0, 0]) * way + np.sin(b) * 0.019 * form.OFF_FACE)
            rows.append(at + ring + np.cos(a) * 0.030 * form.DOWN_FACE)
        points = np.concatenate(rows)
        faces = [[i * 10 + k, i * 10 + k + 1, i * 10 + k + 10] for i in range(6) for k in range(9)]
        faces += [[i * 10 + k + 1, i * 10 + k + 11, i * 10 + k + 10] for i in range(6) for k in range(9)]
        faces = np.array(faces)
        a, b, c = (points[faces[:, i]] for i in range(3))
        keep = np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-9
        faces = kit.outward(points, faces[keep], at[None])
        u, v = np.meshgrid(np.linspace(0, 1, 10), np.linspace(0, 1, 7))
        parts.add(points, faces, kit.tile("eye", u.ravel(), v.ravel()), "Head")
    return parts.done()


def dress_up(field, points, normals, faces):
    dice = np.random.default_rng(SEED)
    parts = kit.Parts(BONES)
    kit.mane(parts, field, mane_shares, dice)
    kit.tail(parts, tail_shares, dice)
    kit.feather(parts, field, leg_weed_shares, dice)
    kelp = sum(len(f) for f in parts.faces)
    kit.bridle(parts, field)
    kit.trailing_chain(parts, REST)
    iron = sum(len(f) for f in parts.faces) - kelp
    kit.teeth(parts, field, dice)
    stick_barnacles(parts, field, points, normals, faces, dice)
    rest = sum(len(f) for f in parts.faces) - kelp - iron
    print("triangles: kelp %d, iron %d, teeth and barnacles %d" % (kelp, iron, rest))
    return parts.done()


def skeleton():
    data = bpy.data.armatures.new("Rig")
    thing = bpy.data.objects.new("Rig", data)
    bpy.context.scene.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.mode_set(mode="EDIT")
    for name, at in REST.items():
        bone = data.edit_bones.new(name)
        bone.head = to_blender(at[None])[0]
        bone.tail = bone.head + bone.head.__class__((0, 0, 0.1))
    bpy.ops.object.mode_set(mode="OBJECT")
    return thing


def picture(name, pixels, folder, data=True):
    """A picture saved as a file, so that the glb packs just that."""
    high, wide, depth = pixels.shape
    image = bpy.data.images.new(name, wide, high, alpha=depth == 4)
    image.colorspace_settings.name = "Non-Color" if data else "sRGB"
    full = np.ones((high, wide, 4), np.float32)
    full[..., :depth] = np.clip(pixels, 0, 1)
    image.pixels.foreach_set(full[::-1].ravel())
    image.filepath_raw = str(folder / (name + ".png"))
    image.file_format = "PNG"
    image.save()
    return image


def material(name, pictures):
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    made.use_backface_culling = False
    nodes, links = made.node_tree.nodes, made.node_tree.links
    skin = nodes["Principled BSDF"]
    if pictures is None:
        skin.inputs["Base Color"].default_value = (0.713, 1.0, 0.227, 1.0)
        return made
    looks = []
    for image in pictures:
        node = nodes.new("ShaderNodeTexImage")
        node.image = image
        looks.append(node)
    links.new(looks[0].outputs["Color"], skin.inputs["Base Color"])
    links.new(looks[0].outputs["Alpha"], skin.inputs["Alpha"])
    parts = nodes.new("ShaderNodeSeparateColor")
    links.new(looks[1].outputs["Color"], parts.inputs["Color"])
    links.new(parts.outputs["Green"], skin.inputs["Roughness"])
    links.new(parts.outputs["Blue"], skin.inputs["Metallic"])
    bend = nodes.new("ShaderNodeNormalMap")
    links.new(looks[2].outputs["Color"], bend.inputs["Color"])
    links.new(bend.outputs["Normal"], skin.inputs["Normal"])
    return made


def skinned(name, whole, bones, look):
    points, faces, uv, weights, normals = whole
    thing = new_mesh(name, points, faces)
    mesh = thing.data
    layer = mesh.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", uv[faces.reshape(-1)].ravel())
    mesh.normals_split_custom_set(to_blender(normals)[faces.reshape(-1)].tolist())
    top = np.argsort(-weights, axis=1)[:, :4]
    share = np.take_along_axis(weights, top, 1)
    share[share < 0.01] = 0
    share /= share.sum(1, keepdims=True)
    groups = [thing.vertex_groups.new(name=b) for b in BONES]
    for i in range(len(points)):
        for k in range(4):
            if share[i, k] > 0:
                groups[top[i, k]].add([i], float(share[i, k]), "REPLACE")
    mesh.materials.append(look)
    thing.parent = bones
    thing.modifiers.new("Rig", "ARMATURE").object = bones
    return thing


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    field = form.build()
    thing = thin_out(*form.surface(field))
    points, faces, corner_uv = unwrap(thing)
    bpy.data.objects.remove(thing)
    points -= field.gradient(points) * np.clip(field.sample(points), -0.01, 0.01)[:, None]
    points[:, 1] = np.where(points[:, 1] < 0.004, 0.0, points[:, 1])
    weights = smooth_weights(weigh(points), points, faces)
    of, uv, split = split_points(points, faces, corner_uv)
    normals = field.gradient(points, 0.005)[of]
    SKIN_WEIGHTS[:] = [weights[of]]
    print("triangles: hide %d" % len(faces))
    worn = dress_up(field, points[of], normals, split)
    count = len(of)
    whole = [
        np.concatenate([points[of], worn[0]]),
        np.concatenate([split, worn[1] + count]),
        np.concatenate([uv, worn[2]]),
        np.concatenate([weights[of], worn[3]]),
        np.concatenate([normals, worn[4]]),
    ]
    size = paint.SIZE
    color, mr, normal = np.ones((size, size, 4)), np.ones((size, size, 3)), np.full((size, size, 3), 0.5)
    paint.paint_hide(field, points[of], normals, uv, split, (color, mr, normal))
    paint.paint_strip((color, mr, normal))
    half = mr.reshape(size // 2, 2, size // 2, 2, 3).mean((1, 3))
    print("triangles: all %d" % len(whole[1]))
    for thing in list(bpy.data.objects):
        bpy.data.objects.remove(thing)
    with tempfile.TemporaryDirectory() as folder:
        save(whole, (color, half, normal), Path(folder))


def save(whole, pixels, folder):
    images = [
        picture("basecolor", pixels[0], folder, data=False),
        picture("mr", pixels[1], folder),
        picture("normal", pixels[2], folder),
    ]
    bones = skeleton()
    made = [
        skinned("Body", whole, bones, material("hide", images)),
        skinned("Eyes", eyes(), bones, material("eyes", None)),
    ]
    for thing in [bones, *made]:
        thing.select_set(True)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT),
        export_format="GLB",
        use_selection=True,
        export_animations=False,
        export_image_format="AUTO",
        export_normals=True,
        export_skins=True,
        export_yup=True,
    )
    print("wrote", OUT)


if __name__ == "__main__":
    main()
