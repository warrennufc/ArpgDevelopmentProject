"""Model, unwrap, paint and export a creature made of lofted parts, all in numpy.

A part is a surface S(u, v): u runs round it, v along it. The game mesh takes a few rows and
columns of S; the pictures evaluate the same S (with its fine detail) at every texel of the part's
own patch. So there is no high-poly sculpt to keep, no ray casting, and no seam: paint and bumps
are functions of the place on the body. Parts used more than once (legs, barnacles) share a patch.

Everything is in Godot's frame (y up, -z forward, metres); export() turns it for Blender.
Used by build_shellback_crab.py.
"""
import math

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter

PAD = 6  # texels round each patch that repeat its edge


# --- noise ---------------------------------------------------------------------------------------

_TABLE = np.random.default_rng(157).random(65536).astype(np.float32)


def _lattice(ix, iy, iz):
    return _TABLE[(ix * 73856093 ^ iy * 19349663 ^ iz * 83492791) & 65535]


def noise(p, scale, seed=0):
    """Smooth value noise, -1..1. p is (..., 3) in metres, scale in metres a bump (or three)."""
    q = (p / np.asarray(scale, np.float32) + seed * 17.31).astype(np.float32)
    base = np.floor(q)
    f = q - base
    f = f * f * (3 - 2 * f)
    i = base.astype(np.int64)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                share = ((f[..., 0] if dx else 1 - f[..., 0])
                         * (f[..., 1] if dy else 1 - f[..., 1])
                         * (f[..., 2] if dz else 1 - f[..., 2]))
                out = out + share * _lattice(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz)
    return out * 2 - 1


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t


# --- surfaces ------------------------------------------------------------------------------------

def rows_along(table):
    """v of each row of a profile, by length of the outline, so texels spread evenly."""
    t = np.asarray(table, float)
    step = np.hypot(np.diff(t[:, 0]), np.abs(np.diff(t[:, 3:6], axis=0)).max(1))
    at = np.concatenate([[0], np.cumsum(np.maximum(step, 1e-4))])
    return at / at[-1]


def limb(table, bump=None):
    """A hard segment on a bone. Rows: y, cx, cz, rx, rz+, rz-, power. +z is the back of the
    knee's bend (the upper side of a leg). power 2 is an ellipse, less has ridges, more is boxy."""
    t = np.asarray(table, float)
    vs = rows_along(t)
    fit = PchipInterpolator(vs, t, axis=0)

    def surface(u, v):
        k = fit(np.clip(v, 0, 1))
        a = 2 * np.pi * u
        c, s = np.cos(a), np.sin(a)
        r = (np.abs(c) ** k[..., 6] + np.abs(s) ** k[..., 6]) ** (-1 / k[..., 6])
        rz = np.where(s > 0, k[..., 4], k[..., 5])
        p = np.stack([k[..., 1] + k[..., 3] * r * c, k[..., 0], k[..., 2] + rz * r * s], -1)
        if bump is not None:
            size = np.minimum(1, np.minimum(k[..., 3], rz) / 0.02)
            out = np.stack([c, np.zeros_like(c), s], -1)
            p = p + out * (bump(u, v, p) * size)[..., None]
        return p

    return surface, vs


def tube(points, radii, sides=(1.0, 1.0), up=(0, 1, 0), closed=False, bump=None):
    """A rope, ring, strap or ribbon along points. radii per point; sides flattens it."""
    pts = np.asarray(points, float)
    n = len(pts)
    at = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    vs = at / at[-1]
    if closed:
        from scipy.interpolate import CubicSpline
        path = CubicSpline(vs, pts, axis=0, bc_type="periodic")
    else:
        path = PchipInterpolator(vs, pts, axis=0)
    rad = PchipInterpolator(vs, np.broadcast_to(np.asarray(radii, float), (n,)) if np.ndim(radii) < 2
                            else np.asarray(radii, float), axis=0)
    slope = path.derivative()
    up = np.asarray(up, float)

    def surface(u, v):
        v = np.clip(v, 0, 1)
        p, d = path(v), slope(np.clip(v, 1e-4, 1 - 1e-4))
        d = d / np.linalg.norm(d, axis=-1, keepdims=True)
        x = np.cross(d, np.broadcast_to(up, d.shape))
        x /= np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-6)
        z = np.cross(x, d)
        r = rad(v)
        rx, rz = (r * sides[0], r * sides[1]) if r.ndim == v.ndim else (r[..., 0], r[..., 1])
        a = -2 * np.pi * u
        out = x * (np.cos(a) * rx)[..., None] + z * (np.sin(a) * rz)[..., None]
        if bump is not None:
            far = np.maximum(np.linalg.norm(out, axis=-1, keepdims=True), 1e-6)
            out = out + out / far * (bump(u, v, p + out) * np.minimum(1, far[..., 0] / 0.01))[..., None]
        return p + out

    return surface, vs


class Part:
    """surface(u, v) -> points; us and vs are the columns and rows the game mesh keeps (us runs
    0..1, its last column lies on its first); size is the patch in metres (round, along); paint
    gets a Look and returns colour, roughness, metal. places lists (bone, 4x4 matrix, mirrored)."""

    def __init__(self, name, surface, us, vs, size, paint, places, detail=1.0):
        self.name, self.surface, self.paint, self.places = name, surface, paint, places
        self.us = np.linspace(0, 1, us + 1) if np.ndim(us) == 0 else np.asarray(us, float)
        self.vs = np.asarray(vs, float)
        self.size = (size[0] * detail, size[1] * detail)
        self._mesh()

    def _mesh(self):
        nu, nv = len(self.us), len(self.vs)
        v, u = np.meshgrid(self.vs, self.us, indexing="ij")
        self.grid = self.surface(u, v)
        self.grid[:, -1] = self.grid[:, 0]
        self.uv = np.stack([u, v], -1).reshape(-1, 2)
        self.points = self.grid.reshape(-1, 3)
        at = np.arange(nu * nv).reshape(nv, nu)
        a, b, c, d = at[:-1, :-1], at[:-1, 1:], at[1:, 1:], at[1:, :-1]
        self.cells = np.stack([np.stack([a, c, b], -1), np.stack([a, d, c], -1)], 2)
        faces = self.cells.reshape(-1, 3)
        p = self.points
        cross = np.cross(p[faces[:, 1]] - p[faces[:, 0]], p[faces[:, 2]] - p[faces[:, 0]])
        # Which way out is, by the volume the surface closes.
        middle = p.mean(0)
        self.flip = np.sum(cross * (p[faces[:, 0]] - middle)) < 0
        if self.flip:
            faces = faces[:, ::-1]
            cross = -cross
            self.cells = self.cells[..., ::-1]
        # Normals weigh faces by area, so flats stay flat beside narrow bevels.
        _, same = np.unique(np.round(p, 5), axis=0, return_inverse=True)
        same = same.ravel()
        total = np.zeros((same.max() + 1, 3))
        for k in range(3):
            np.add.at(total, same[faces[:, k]], cross)
        total /= np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12)
        self.normals = total[same]
        self.keep = np.linalg.norm(cross, axis=1) > 2e-8
        self.faces = faces[self.keep]


class Look:
    """What a paint function sees of each texel of a patch."""

    def __init__(self, u, v, p, n, wide, fine):
        self.u, self.v, self.p, self.n = u, v, p, n
        self.wide, self.fine = wide, fine  # metres this spot stands proud of its surroundings
        self.x, self.y, self.z = p[..., 0], p[..., 1], p[..., 2]


# --- the pictures --------------------------------------------------------------------------------

def pack(parts, side):
    """Shelf-packs the patches, as big as fits. Returns {part: (x, y, w, h)} in texels."""
    order = sorted(parts, key=lambda q: -q.size[1])
    low, high = 20.0, 20000.0
    best = None
    for _ in range(40):
        scale = (low + high) / 2
        x = y = shelf = 0
        rects, fits = {}, True
        for part in order:
            w = int(part.size[0] * scale) + 2 * PAD
            h = int(part.size[1] * scale) + 2 * PAD
            if x + w > side:
                x, y, shelf = 0, y + shelf, 0
            if w > side or y + h > side:
                fits = False
                break
            rects[part] = (x, y, w, h)
            x, shelf = x + w, max(shelf, h)
        if fits:
            best, low = (rects, scale), scale
        else:
            high = scale
    return best


def atlas_uv(rect, uv, side):
    x, y, w, h = rect
    at = np.array([x + PAD, y + PAD]) + uv * np.array([w - 2 * PAD, h - 2 * PAD])
    return at / side


def paint_patch(part, rect, tangents):
    """Colour (sRGB), roughness and metal, and the tangent normal of one patch."""
    _, _, w, h = rect
    u = (np.arange(w) + 0.5 - PAD) / (w - 2 * PAD)
    v = np.clip((np.arange(h) + 0.5 - PAD) / (h - 2 * PAD), 0, 1)
    vv, uu = np.meshgrid(v, u, indexing="ij")
    turn = np.mod(uu, 1.0)
    p = part.surface(turn, vv)
    du, dv = np.gradient(p, axis=1), np.gradient(p, axis=0)
    dv[:PAD], dv[-PAD:] = dv[PAD], dv[-PAD - 1]
    n = np.cross(du, dv)
    far = np.linalg.norm(n, axis=-1, keepdims=True)
    n_low, t_low, sign = low_frame(part, turn, vv, tangents)
    n = np.where(far > 1e-9, n / np.maximum(far, 1e-12), n_low)
    n = np.where((n * n_low).sum(-1, keepdims=True) < 0, -n, n)
    good = smooth(0.2, 0.6, (n * n_low).sum(-1))[..., None]
    n = n * good + n_low * (1 - good)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    texel = max(part.size[1] / max(h - 2 * PAD, 1), 1e-6)

    def proud(metres):
        spread = max(metres / texel, 1.0)
        near = np.stack([gaussian_filter(p[..., k], spread, mode=("nearest", "wrap")) for k in range(3)], -1)
        return ((p - near) * n_low).sum(-1)

    look = Look(turn, vv, p.astype(np.float32), n, proud(0.03), proud(0.006))
    colour, rough, metal = part.paint(look)
    b_low = np.cross(n_low, t_low) * sign[..., None]
    frame = np.stack([t_low, b_low, n_low], -1)
    flat = np.linalg.solve(frame + np.eye(3) * 1e-6, n[..., None])[..., 0]
    flat /= np.maximum(np.linalg.norm(flat, axis=-1, keepdims=True), 1e-9)
    shape = turn.shape
    return (np.broadcast_to(colour, shape + (3,)), np.broadcast_to(rough, shape),
            np.broadcast_to(metal, shape), flat)


def low_frame(part, u, v, tangents):
    """The game mesh's own normal and tangent at each texel, as the shader will see them."""
    i = np.clip(np.searchsorted(part.us, u, side="right") - 1, 0, len(part.us) - 2)
    j = np.clip(np.searchsorted(part.vs, v, side="right") - 1, 0, len(part.vs) - 2)
    a = (u - part.us[i]) / (part.us[i + 1] - part.us[i])
    b = np.clip((v - part.vs[j]) / (part.vs[j + 1] - part.vs[j]), 0, 1)
    upper = b > a  # which triangle of the cell
    which = upper.astype(int)
    # Shares of the corners (0,0) (1,0) (1,1) (0,1)
    w00 = np.where(upper, 1 - b, 1 - a)
    w11 = np.where(upper, a, b)
    other = np.where(upper, b - a, a - b)
    corner = {0: w00, 2: w11}
    nu = len(part.us)
    cell = part.cells[j, i, which]  # vertex ids, three per texel
    normal, tangent = 0.0, 0.0
    slots = tangents["t"].reshape(len(part.vs) - 1, nu - 1, 2, 3, 4)[j, i, which]
    for k in range(3):
        vi = cell[..., k]
        right, above = (vi % nu) > i, (vi // nu) > j
        share = np.where(right & above, corner[2], np.where(~right & ~above, corner[0], other))
        normal = normal + part.normals[vi] * share[..., None]
        tangent = tangent + slots[..., k, :3] * share[..., None]
    length = np.linalg.norm(normal, axis=-1, keepdims=True)
    normal = normal / np.maximum(length, 1e-9)
    size = np.linalg.norm(tangent, axis=-1, keepdims=True)
    spare = np.cross(normal, np.roll(normal, 1, -1) + [0.3, 0.1, 0.0])
    tangent = np.where(size > 0.05, tangent / np.maximum(size, 1e-9), spare)
    tangent = tangent - normal * (normal * tangent).sum(-1, keepdims=True)
    tangent /= np.maximum(np.linalg.norm(tangent, axis=-1, keepdims=True), 1e-9)
    sign = np.where(slots[..., 0, 3] == 0, 1, slots[..., 0, 3])
    return normal, tangent, sign


# --- Blender -------------------------------------------------------------------------------------

def _blender(p):
    """Godot's y up to Blender's z up."""
    return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)


def make_mesh(name, points, normals, uvs, faces):
    import bpy
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(_blender(points).tolist(), [], faces.tolist())
    layer = mesh.uv_layers.new(name="UVMap")
    loops = faces.ravel()
    flipped = np.stack([uvs[loops, 0], 1 - uvs[loops, 1]], -1)
    layer.data.foreach_set("uv", flipped.ravel().astype(np.float32))
    mesh.polygons.foreach_set("use_smooth", np.ones(len(faces), bool))
    mesh.normals_split_custom_set(_blender(normals)[loops].tolist())
    return mesh


def part_tangents(part, rect, side):
    """MikkTSpace tangents of one part, as the glTF exporter will write them."""
    import bpy
    mesh = make_mesh("frame", part.points, part.normals, atlas_uv(rect, part.uv, side), part.faces)
    mesh.calc_tangents()
    n = len(mesh.loops)
    t, s = np.zeros(n * 3, np.float32), np.zeros(n, np.float32)
    mesh.loops.foreach_get("tangent", t)
    mesh.loops.foreach_get("bitangent_sign", s)
    t = t.reshape(-1, 3)
    back = np.stack([t[:, 0], t[:, 2], -t[:, 1]], -1)
    whole = np.zeros((part.keep.size, 3, 4))
    whole[part.keep] = np.concatenate([back, s[:, None]], 1).reshape(-1, 3, 4)
    bpy.data.meshes.remove(mesh)
    return {"t": whole}


def gather(parts, rects, side):
    """All the parts in all their places as one mesh, each corner on one bone."""
    points, normals, uvs, faces, bones = [], [], [], [], []
    start = 0
    for part in parts:
        uv = atlas_uv(rects[part], part.uv, side)
        for bone, matrix, mirrored in part.places:
            p, n, f = part.points.copy(), part.normals.copy(), part.faces
            if mirrored:
                p[:, 0] *= -1
                n[:, 0] *= -1
                f = f[:, ::-1]
            turn = matrix[:3, :3]
            n = n @ np.linalg.inv(turn)
            n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
            points.append(p @ turn.T + matrix[:3, 3])
            normals.append(n)
            uvs.append(uv)
            faces.append(f + start)
            bones += [bone] * len(p)
            start += len(p)
    return (np.concatenate(points), np.concatenate(normals), np.concatenate(uvs),
            np.concatenate(faces), np.array(bones))


def picture(name, pixels, folder, colour):
    """An 8-bit png beside the glb's other pictures, packed for the export."""
    import bpy
    side = pixels.shape[0]
    image = bpy.data.images.new(name, side, side, alpha=False)
    if not colour:
        image.colorspace_settings.name = "Non-Color"
    full = np.ones((side, side, 4), np.float32)
    full[..., :3] = pixels[::-1]
    image.pixels.foreach_set(full.ravel())
    image.filepath_raw = f"{folder}/{name}.png"
    image.file_format = "PNG"
    image.save()
    return image


def material(name, pictures):
    import bpy
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    if not pictures:
        return mat
    images = {}
    for key, image in pictures.items():
        images[key] = nodes.new("ShaderNodeTexImage")
        images[key].image = image
    links.new(images["basecolor"].outputs["Color"], shader.inputs["Base Color"])
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(images["mr"].outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], shader.inputs["Roughness"])
    links.new(split.outputs["Blue"], shader.inputs["Metallic"])
    bend = nodes.new("ShaderNodeNormalMap")
    links.new(images["normal"].outputs["Color"], bend.inputs["Color"])
    links.new(bend.outputs["Normal"], shader.inputs["Normal"])
    return mat


def armature(name, rests):
    import bpy
    from mathutils import Matrix
    rig = bpy.data.objects.new(name, bpy.data.armatures.new(name))
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bone_name, rest in rests.items():
        bone = rig.data.edit_bones.new(bone_name)
        bone.length = 0.1
        place = np.eye(4)
        place[:3, :3] = _blender(rest[:3, :3].T).T
        place[:3, 3] = _blender(rest[:3, 3])
        bone.matrix = Matrix(place.tolist())
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def skinned(name, made, rig, mat):
    import bpy
    points, normals, uvs, faces, bones = made
    mesh = make_mesh(name, points, normals, uvs, faces)
    mesh.materials.append(mat)
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    for bone in dict.fromkeys(bones):
        group = thing.vertex_groups.new(name=bone)
        group.add(np.nonzero(bones == bone)[0].tolist(), 1.0, "REPLACE")
    thing.modifiers.new("Rig", "ARMATURE").object = rig
    thing.parent = rig
    return thing


def export(path):
    import bpy
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", export_yup=True, export_tangents=True,
        export_skins=True, export_animations=False, export_image_format="AUTO",
        export_influence_nb=4, export_def_bones=False)
