"""Fit the Warrior heavy kit (Gallowglass look) onto the universal body (script-only Blender).

python build_gear.py OUT_DIR [warrior|ranger|mage]    (reads OUT_DIR/base_body.blend)
Writes OUT_DIR/<class>_kit.blend and OUT_DIR/emberfall_<class>.glb.

Every worn piece is derived from, or skinned to, the base body, so it deforms
with the same skeleton (see ../character-rig-standard.md). Weapons are bone-parented (Godot BoneAttachment3D).
"""
import json
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

import bmesh  # noqa: E402  (bpy must load first)

OUT = sys.argv[1]
KIT = sys.argv[2] if len(sys.argv) > 2 else "warrior"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_profile as bp  # noqa: E402

bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, "base_body.blend"))
BODY = bpy.data.objects["Body"]
ARM = bpy.data.objects["Skeleton"]
# Pieces are modelled straight onto THIS body. Shells copy its surface; the hand-set heights and
# radii below are design numbers (first-body scale) that FIT lays onto this body's landmarks and
# cross-sections, keeping each point's ease outside the skin (body_profile.py).
FIT = bp.Fit(bp.load(bp.V1_PROFILE), bp.measure(BODY, ARM))


def arm_frame(side):
    """Shoulder, elbow, wrist and hand frame (f fingers, w thumb side, u back of hand) from the skeleton."""
    B = ARM.data.bones
    n = "Left" if side > 0 else "Right"
    sh, el, wr = (Vector(B[n + b].head_local) for b in ("UpperArm", "LowerArm", "Hand"))
    f = (Vector(B[n + "MiddleProximal"].head_local) - wr).normalized()
    across = Vector(B[n + "IndexProximal"].head_local) - Vector(B[n + "LittleProximal"].head_local)
    w = (across - f * across.dot(f)).normalized()
    u = w.cross(f) * side
    return sh, el, wr, f, w, u


def grip_rot(side):
    """Rest-pose grip: haft +Z runs forward (-Y) through the fist (what poses.GRIP_REST expects)."""
    return Matrix.Rotation(math.pi / 2, 4, "X")


def arm_pts(side):
    sh, el, wr, f, _, _ = arm_frame(side)
    tip = Vector(ARM.data.bones[("Left" if side > 0 else "Right") + "MiddleDistal"].tail_local)
    return sh, el, wr, wr + f * max(0.19, (tip - wr).length)


FINGER_BONES = {side + d + seg for side in ("Left", "Right")
                for d, segs in (("Thumb", ("Metacarpal", "Proximal", "Distal")),
                                ("Index", ("Proximal", "Intermediate", "Distal")),
                                ("Middle", ("Proximal", "Intermediate", "Distal")),
                                ("Ring", ("Proximal", "Intermediate", "Distal")),
                                ("Little", ("Proximal", "Intermediate", "Distal")))
                for seg in segs}


# ---------------------------------------------------------------- materials
def mat(name, base, rough=0.6, metal=0.0, bump=None, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit:
        p.inputs["Emission Color"].default_value = (*emit[0], 1)
        p.inputs["Emission Strength"].default_value = emit[1]
    if bump:
        kind, scale, strength = bump
        tc = nt.nodes.new("ShaderNodeTexCoord")
        if kind == "mail":
            t = nt.nodes.new("ShaderNodeTexVoronoi")
            t.feature = "DISTANCE_TO_EDGE"
            out = t.outputs["Distance"]
        elif kind == "quilt":
            t = nt.nodes.new("ShaderNodeTexWave")
            t.wave_type = "BANDS"
            t.bands_direction = "X"
            out = t.outputs["Fac"]
        elif kind == "wood":
            t = nt.nodes.new("ShaderNodeTexWave")
            t.wave_type = "RINGS"
            t.inputs["Distortion"].default_value = 4
            out = t.outputs["Fac"]
        else:
            t = nt.nodes.new("ShaderNodeTexNoise")
            t.inputs["Detail"].default_value = 8
            out = t.outputs["Fac"]
        t.inputs["Scale"].default_value = scale
        nt.links.new(tc.outputs["Object"], t.inputs["Vector"])
        b = nt.nodes.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = strength
        nt.links.new(out, b.inputs["Height"])
        nt.links.new(b.outputs["Normal"], p.inputs["Normal"])
        if kind == "mail":  # darken ring gaps
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.inputs["A"].default_value = (0.08, 0.08, 0.09, 1)
            mix.inputs["B"].default_value = (*base, 1)
            ramp = nt.nodes.new("ShaderNodeMapRange")
            ramp.inputs["From Max"].default_value = 0.12
            nt.links.new(out, ramp.inputs["Value"])
            nt.links.new(ramp.outputs[0], mix.inputs["Factor"])
            nt.links.new(mix.outputs["Result"], p.inputs["Base Color"])
    return m


M = {
    "mail": mat("Mail", (0.11, 0.11, 0.115), 0.7, 1.0, ("mail", 170, 0.22)),
    "steel": mat("Steel", (0.2, 0.2, 0.205), 0.55, 1.0, ("noise", 60, 0.08)),
    "quilt": mat("Aketon", (0.085, 0.065, 0.045), 0.95, 0.0, ("quilt", 22, 0.35)),
    "leather": mat("Leather", (0.05, 0.036, 0.026), 0.72, 0.0, ("noise", 45, 0.25)),
    "wool": mat("Wool", (0.04, 0.045, 0.042), 0.95, 0.0, ("noise", 120, 0.2)),
    "oak": mat("Oak", (0.09, 0.06, 0.036), 0.7, 0.0, ("wood", 6, 0.15)),
    "bronze": mat("Bronze", (0.2, 0.14, 0.075), 0.6, 1.0),
    "ember": mat("Ember", (1.0, 0.45, 0.12), 0.3, 0.0, None, ((1.0, 0.115, 0.015), 40)),
    # ^ glow redder than the target orange: Filmic lifts green, so (1, 0.42, 0.1) came out yellow (#71)
    "ember_stone": mat("EmberStone", (0.05, 0.02, 0.012), 0.3, 0.0, None, ((1.0, 0.115, 0.015), 1.0)),
}


def light_from_within(m, centre, half):
    """The ember as a coal, not a lamp: hottest in the heart, deep red at the rim, with cooler crust between
    glowing cracks. CENTRE and HALF (world) place the stone. The glow stays at or below 1, because
    bake_kit.py cuts brighter ones flat; the glb's own strength lifts it."""
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]

    def math_node(op, a, b=0.0):
        n = nt.nodes.new("ShaderNodeMath")
        n.operation = op
        n.use_clamp = True
        for socket, value in zip(n.inputs, (a, b)):
            if isinstance(value, float):
                socket.default_value = value
            else:
                nt.links.new(value, socket)
        return n.outputs[0]

    geo = nt.nodes.new("ShaderNodeNewGeometry")
    place = nt.nodes.new("ShaderNodeMapping")  # the stone's own frame: 0 in the middle, 1 at the rim
    place.vector_type = "TEXTURE"
    place.inputs["Location"].default_value = centre
    place.inputs["Scale"].default_value = (half[0], 1000.0, half[2])  # seen from the front
    nt.links.new(geo.outputs["Position"], place.inputs["Vector"])
    out = nt.nodes.new("ShaderNodeVectorMath")
    out.operation = "LENGTH"
    nt.links.new(place.outputs["Vector"], out.inputs[0])
    cells = nt.nodes.new("ShaderNodeTexVoronoi")
    cells.feature = "DISTANCE_TO_EDGE"
    cells.inputs["Scale"].default_value = 1.9
    nt.links.new(place.outputs["Vector"], cells.inputs["Vector"])
    crack = math_node("SUBTRACT", 1.0, math_node("MULTIPLY", cells.outputs["Distance"], 3.2))
    heart = math_node("SUBTRACT", 1.0, math_node("POWER", out.outputs["Value"], 2.2))
    glow = math_node("ADD", math_node("MULTIPLY", heart, 0.75), math_node("MULTIPLY", crack, 0.45))
    glow = math_node("ADD", math_node("MULTIPLY", glow, math_node("ADD", heart, 0.35)), 0.06)
    nt.links.new(glow, p.inputs["Emission Strength"])


# ---------------------------------------------------------------- helpers
def dominant(ob):
    names = [g.name for g in ob.vertex_groups]
    out = []
    for v in ob.data.vertices:
        best = max(v.groups, key=lambda g: g.weight, default=None)
        out.append(names[best.group] if best else "")
    return out


def link(ob, coll=None):
    (coll or bpy.context.scene.collection).objects.link(ob)


def rig_by_transfer(ob):
    """Copy skin weights from the nearest body surface, then bind to the skeleton."""
    for g in BODY.vertex_groups:
        if g.name not in ob.vertex_groups:
            ob.vertex_groups.new(name=g.name)
    dt = ob.modifiers.new("wt", "DATA_TRANSFER")
    dt.object = BODY
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.datalayout_transfer(modifier="wt")
    bpy.ops.object.modifier_apply(modifier="wt")
    bind(ob)


def bind(ob):
    for m in list(ob.modifiers):
        if m.type == "ARMATURE":
            ob.modifiers.remove(m)
    am = ob.modifiers.new("Skeleton", "ARMATURE")
    am.object = ARM
    ob.parent = ARM


def finish(ob, material, smooth=True):
    ob.data.materials.clear()
    ob.data.materials.append(material)
    for p in ob.data.polygons:
        p.use_smooth = smooth


def apply_all(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def tear(bm, depth, holes=0.0, seed=0, band=(-9.0, 9.0), rip=1.0):
    """Rags: eat the open edges back by an uneven amount (with the odd deep rip) and punch a few
    holes. depth in m; holes = share of the surface lost to holes (0..~0.1); only open edges
    with a height inside BAND (m, design scale) fray, so a waistband or tucked hem stays whole;
    RIP scales the deep rips."""
    import heapq

    from mathutils import noise

    off = Vector((seed * 3.7, seed * 1.3, seed * 2.1))
    bm.verts.ensure_lookup_table()
    dist = {}
    heap = []
    for v in bm.verts:
        if FIT.z(band[0]) < v.co.z < FIT.z(band[1]) and any(e.is_boundary for e in v.link_edges):
            dist[v] = 0.0
            heapq.heappush(heap, (0.0, v.index, v))
    lim = depth * 3
    while heap:
        d, _, v = heapq.heappop(heap)
        if d > dist.get(v, 1e9) or d > lim:
            continue
        for e in v.link_edges:
            w = e.other_vert(v)
            nd = d + e.calc_length()
            if nd < dist.get(w, 1e9):
                dist[w] = nd
                heapq.heappush(heap, (nd, w.index, w))

    def line(co):
        t = noise.noise(co * 22 + off) * 0.4 + noise.noise(co * 90 + off) * 0.25 + 0.5  # coarse + fine fray
        rip_ = max(0.0, noise.noise(co * 6 + off * 2) - 0.4) * 3.0 * rip  # deep rips every so often
        return depth * (0.25 + 0.75 * t + rip_)

    dead = []
    for f in bm.faces:
        c = f.calc_center_median()
        d = min(dist.get(v, 1e9) for v in f.verts)
        if d < line(c):
            dead.append(f)
        elif holes and noise.noise(c * 9 + off * 3) > 0.62 - holes * 2:
            dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    # drop crumbs: islands of a few faces left between rips
    bm.faces.ensure_lookup_table()
    seen = set()
    for f in list(bm.faces):
        if f in seen:
            continue
        isl, stack = [], [f]
        seen.add(f)
        while stack:
            g = stack.pop()
            isl.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        if len(isl) < 40:
            bmesh.ops.delete(bm, geom=isl, context="FACES")


def reach_from_edge(bm, where, limit):
    """For each vertex up to LIMIT m from the open edges WHERE(co) picks: how far it is, along the cloth,
    and which vertex of the edge it hangs from."""
    import heapq

    found = {v: (0.0, v) for v in bm.verts if v.is_boundary and where(v.co)}
    heap = [(0.0, n, v) for n, v in enumerate(found)]
    count = len(heap)
    while heap:
        d, _, v = heapq.heappop(heap)
        if d > found[v][0] or d > limit:
            continue
        for e in v.link_edges:
            w = e.other_vert(v)
            away = d + e.calc_length()
            if w not in found or away < found[w][0]:
                found[w] = (away, found[v][1])
                count += 1
                heapq.heappush(heap, (away, count, w))
    return found


def along_edge(verts):
    """How far along its hem each of these edge vertices is, in m; a new hem starts a metre further on."""
    left, at, start = dict.fromkeys(verts), {}, 0.0
    while left:
        v = next(iter(left))
        s = start
        while v is not None:
            del left[v]
            at[v] = s
            step = next((e for e in v.link_edges if e.is_boundary and e.other_vert(v) in left), None)
            if step:
                s += step.calc_length()
            v = step.other_vert(v) if step else None
        start = s + 1.0
    return at


def rip(bm, depth, seed=0, where=lambda co: True, rips=1.0, slit=None, cell=0.004):
    """Ragged cloth: cut the open edges WHERE(co) picks back along one uneven torn line. The cut runs
    through the faces, so shreds taper to points; tear() drops whole faces, which left square teeth.
    DEPTH m is the usual loss, RIPS scales the narrow rips that run further up the cloth, SLIT(co) is an
    extra cut (negative = gone) and CELL m how fine the cloth is made along the edge first."""
    from mathutils import noise

    rng = random.Random(seed)
    off = Vector((seed * 3.7, seed * 1.3, seed * 2.1))
    limit = depth * 3.5
    for _ in range(4):
        near = reach_from_edge(bm, where, limit)
        coarse = [e for e in bm.edges if e.calc_length() > cell and any(v in near for v in e.verts)]
        if not coarse:
            break
        bmesh.ops.subdivide_edges(bm, edges=coarse, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    near = reach_from_edge(bm, where, limit)
    along = along_edge([v for v, (d, _) in near.items() if d == 0.0])
    cuts, s = [], 0.02
    while s < max(along.values()):  # a rip every 4 to 12 cm: place, half width, how far up
        cuts.append((s, rng.uniform(0.003, 0.008), depth * rips * rng.uniform(0.7, 2.4)))
        s += rng.uniform(0.04, 0.12)

    def loss(co, s):
        wear = 0.5 + 0.45 * noise.noise(co * 16 + off) + 0.3 * noise.noise(co * 55 + off)
        thread = 0.16 * noise.noise(Vector((s * 210, seed, 0.0)))
        deep = max(up * (1.0 - abs(s - at) / half) for at, half, up in cuts)
        return depth * max(0.12, wear + thread) + max(0.0, deep)

    left = {}
    for v in bm.verts:
        left[v] = near[v][0] - loss(v.co, along[near[v][1]]) if v in near else depth
        if slit:
            left[v] = min(left[v], slit(v.co))
        if abs(left[v]) < 1e-5:
            left[v] = 1e-5
    cut = []
    for e in [e for e in bm.edges if left[e.verts[0]] * left[e.verts[1]] < 0]:
        a, b = e.verts
        _, v = bmesh.utils.edge_split(e, a, min(0.92, max(0.08, left[a] / (left[a] - left[b]))))
        left[v] = 0.0
        cut.append(v)
    bmesh.ops.connect_verts(bm, verts=cut)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if min(left[v] for v in f.verts) < 0], context="FACES")
    # drop crumbs: scraps the rips cut loose
    todo, scraps = set(bm.faces), []
    whole = len(todo)
    while todo:
        piece, stack = [], [todo.pop()]
        while stack:
            f = stack.pop()
            piece.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g in todo:
                        todo.discard(g)
                        stack.append(g)
        if len(piece) < whole * 0.05:
            scraps += piece
    bmesh.ops.delete(bm, geom=scraps, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=2e-4)


def thin_edges(ob, solid, where=lambda co: True, over=0.014, least=0.3):
    """Worn cloth is thinnest where it frays: SOLID, a Solidify modifier, tapers to LEAST of its
    thickness over the last OVER m before the open edges WHERE(co) picks."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    near = {v.index: d for v, (d, _) in reach_from_edge(bm, where, over).items() if d < over}
    bm.free()
    g = ob.vertex_groups.new(name="thick")
    g.add(range(len(ob.data.vertices)), 1.0, "REPLACE")
    for i, d in near.items():
        g.add([i], d / over, "REPLACE")
    solid.vertex_group = "thick"
    solid.thickness_vertex_group = least


def wrinkles(ob, strength, scale, name="wrinkle", depth=3, stretch=(1.0, 1.0, 1.0)):
    """Cloth/leather creases: a soft noise displacement along the normals. STRETCH > 1 on an axis
    draws the noise out along it, so hanging cloth gets long drape folds instead of blobs."""
    tex = bpy.data.textures.new(ob.name + "_" + name, "CLOUDS")
    tex.noise_scale = scale
    tex.noise_depth = depth
    tex.noise_basis = "ORIGINAL_PERLIN"
    d = ob.modifiers.new(name, "DISPLACE")
    d.texture = tex
    if stretch == (1.0, 1.0, 1.0):
        d.texture_coords = "GLOBAL"
    else:
        e = bpy.data.objects.new(ob.name + "_" + name + "_axes", None)
        link(e)
        e.scale = stretch
        d.texture_coords = "OBJECT"
        d.texture_coords_object = e
    d.mid_level = 0.5
    d.strength = strength
    return d


def drape(ob, pin, frames=48, stiff=12.0, bend=0.4, slack=0.09):
    """Real cloth drape: a short cloth simulation on the (still thin) piece, hanging from the
    vertices PIN(co) picks, colliding with the body, so it folds like cloth under gravity."""
    sc = bpy.context.scene
    g = ob.vertex_groups.new(name="pin")
    pinned = [v.index for v in ob.data.vertices if pin(ob.matrix_world @ v.co)]
    g.add(pinned, 1.0, "REPLACE")
    print("PIN", ob.name, len(pinned), len(ob.data.vertices))
    col = BODY.modifiers.get("collide") or BODY.modifiers.new("collide", "COLLISION")
    BODY.collision.thickness_outer = 0.004
    BODY.collision.cloth_friction = 4.0
    cl = ob.modifiers.new("cloth", "CLOTH")
    st = cl.settings
    st.quality = 6
    st.mass = 0.3
    st.tension_stiffness = st.compression_stiffness = stiff
    st.shear_stiffness = stiff * 0.5
    st.bending_stiffness = bend
    st.air_damping = 2.0
    st.shrink_min = -slack  # the cloth grows a little: the spare fabric buckles into real folds
    st.vertex_group_mass = "pin"
    cl.collision_settings.distance_min = 0.003
    cl.collision_settings.use_self_collision = False
    cl.point_cache.frame_start = 1
    cl.point_cache.frame_end = frames
    import numpy as np

    p0 = np.array([v.co[:] for v in ob.data.vertices])
    for _ in range(2):  # the very first solve in a session can come back empty: run it twice
        cl.point_cache.frame_end = frames
        sc.frame_set(0)
        bpy.context.view_layer.update()
        for f in range(1, frames + 1):
            sc.frame_set(f)
        dg = bpy.context.evaluated_depsgraph_get()
        moved = (ob.evaluated_get(dg).data.vertices[0].co - ob.data.vertices[0].co).length
        if moved > 1e-6 or len(ob.data.vertices) < 2:
            break
        cl.point_cache.frame_end = frames + 1  # touching the cache settings frees it
    activate_all([ob])
    bpy.ops.object.modifier_apply(modifier="cloth")
    p1 = np.array([v.co[:] for v in ob.data.vertices])
    print("DRAPE", ob.name, "moved mean %.1f mm, max %.1f mm" % (np.linalg.norm(p1 - p0, axis=1).mean() * 1000,
                                                              np.linalg.norm(p1 - p0, axis=1).max() * 1000))
    sc.frame_set(1)
    BODY.modifiers.remove(col)
    ob.vertex_groups.remove(ob.vertex_groups["pin"])


def shell(name, keep_bones, cuts, offset, thick, material, sub=0, relax=0, fill=0.0, rag=None,
          dense=0, wrinkle=None, hem=0.0, pin=None, ragged=None):
    """Clone the body surface for keep_bones, trim with planes, push out, thicken."""
    me = BODY.data.copy()
    ob = bpy.data.objects.new(name, me)
    link(ob)
    dom = dominant(BODY)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if dom[v.index] not in keep_bones], context="VERTS")
    if dense:  # more geometry for close-up cloth: finer tears, folds and hems (a clean subdivision;
        # bmesh edge splitting leaves faces the cloth solver rejects)
        bm.to_mesh(me)
        bm.free()
        sd = ob.modifiers.new("dense", "SUBSURF")
        sd.subdivision_type = "SIMPLE"
        sd.levels = dense
        apply_all(ob)
        bm = bmesh.new()
        bm.from_mesh(me)
    for point, normal, region in cuts:
        if region is ALL:  # design-space planes: heights and side cuts move onto this body
            point = (FIT.x(point[0]), point[1], FIT.z(point[2]))
        geom = [f for f in bm.faces if all(region(v.co) for v in f.verts)]
        geom_all = list({e for f in geom for e in f.edges}) + geom + list({v for f in geom for v in f.verts})
        if not geom:
            continue
        bmesh.ops.bisect_plane(bm, geom=geom_all, plane_co=Vector(point), plane_no=Vector(normal),
                               clear_outer=True)
    if rag:  # (depth, holes, seed)
        tear(bm, *rag)
    # drop tiny islands left by trimming
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges[:], dist=1e-5)
    bm.to_mesh(me)
    bm.free()
    me.validate(clean_customdata=False)
    if sub:
        ob.modifiers.new("sub", "SUBSURF").levels = sub
    if relax:  # cloth and mail drape over muscles instead of shrink-wrapping them
        sm = ob.modifiers.new("relax", "SMOOTH")
        sm.factor = 1.0
        sm.iterations = relax
    if wrinkle and not fill:  # (strength m, scale m): broad drape folds plus fine creases
        wrinkles(ob, wrinkle[0] * 1.6, wrinkle[1] * 1.6, "folds", 2, (1.0, 1.0, 5.0))  # long drape folds
        wrinkles(ob, wrinkle[0] * 0.35, wrinkle[1] * 0.6, "creases", 3)
    d = ob.modifiers.new("push", "DISPLACE")
    d.mid_level = 0.0
    d.strength = offset
    if pin:  # hang it for real: apply the shaping so far, then simulate the drape
        sw = ob.modifiers.new("clear", "SHRINKWRAP")  # start fully outside the skin, or the solver explodes
        sw.target = BODY
        sw.wrap_method = "NEAREST_SURFACEPOINT"
        sw.wrap_mode = "OUTSIDE_SURFACE"
        sw.offset = 0.009
        apply_all(ob)
        drape(ob, pin)
        if HERO:  # the tightest creases fold over themselves and open as pale slits when the body bends
            so = ob.modifiers.new("ease", "SMOOTH")
            so.factor, so.iterations = 0.5, 12
    if ragged:  # (depth, seed, where): torn last, or the smoothing above rounds the shreds off again
        apply_all(ob)
        bm = bmesh.new()
        bm.from_mesh(me)
        rip(bm, *ragged)
        bm.to_mesh(me)
        bm.free()
    s = ob.modifiers.new("thick", "SOLIDIFY")
    s.thickness = thick
    s.offset = 1.0
    s.use_rim = True
    if ragged:
        thin_edges(ob, s, ragged[2])
    if fill:  # footwear: voxel-fill the gaps between toes, then soften (a boot is one shape)
        rm = ob.modifiers.new("fill", "REMESH")
        rm.mode = "VOXEL"
        rm.voxel_size = fill
        sm2 = ob.modifiers.new("soft", "SMOOTH")
        sm2.factor = 0.8
        sm2.iterations = 6
        if wrinkle:
            wrinkles(ob, *wrinkle)
    if hem:  # rolled, thick edges instead of a knife-thin cut
        bv = ob.modifiers.new("hem", "BEVEL")
        bv.width = hem
        bv.segments = 2
        bv.limit_method = "ANGLE"
        bv.angle_limit = math.radians(50)
    apply_all(ob)
    if ragged:
        ob.vertex_groups.remove(ob.vertex_groups["thick"])
    finish(ob, material)
    if fill:
        rig_by_transfer(ob)
    else:
        bind(ob)
    ob["onbody"] = 1
    return ob


def deltoid_lame(name, side, t0, t1, offset, thick, material):
    """A plate over the shoulder cap: the body surface between t0..t1 metres along the upper arm
    (from the shoulder joint), upper/outer side only, smoothed into a plate and pushed out."""
    sh, el, _, _ = arm_pts(side)
    d = (el - sh).normalized()
    up = (Vector((0, 0, 1)) - d * d.z).normalized()
    pre = "Left" if side > 0 else "Right"
    keep = {pre + "Shoulder", pre + "UpperArm", "UpperChest"}
    me = BODY.data.copy()
    ob = bpy.data.objects.new(name, me)
    link(ob)
    dom = dominant(BODY)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()

    bmesh.ops.delete(bm, geom=[v for v in bm.verts if dom[v.index] not in keep], context="VERTS")
    # clean plate edges: cut with planes across the arm (t0, t1), above the armpit, and at the neck side
    for co, no in ((sh + d * t0, -d), (sh + d * t1, d), (sh - up * 0.035, -up),
                   (Vector((sh.x - 0.035 * side, 0, 0)), Vector((-side, 0, 0)))):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, clear_outer=True)
    bm.to_mesh(me)
    bm.free()
    # lift the patch out over the mail (at this distance the nearest-point projection is already a
    # smooth plate), then a light smoothing; heavy smoothing would shrink an open patch to a strip
    sw = ob.modifiers.new("lift", "SHRINKWRAP")
    sw.target = BODY
    sw.wrap_method = "NEAREST_SURFACEPOINT"
    sw.wrap_mode = "OUTSIDE_SURFACE"
    sw.offset = offset
    sm2 = ob.modifiers.new("plate", "SMOOTH")
    sm2.factor = 0.5
    sm2.iterations = 3
    so = ob.modifiers.new("thick", "SOLIDIFY")
    so.thickness = thick
    so.offset = 1.0
    so.use_rim = True
    bv = ob.modifiers.new("edge", "BEVEL")
    bv.width = 0.002
    bv.segments = 2
    bv.limit_method = "ANGLE"
    apply_all(ob)
    finish(ob, material)
    rig_by_transfer(ob)
    ob["onbody"] = 1
    return ob


ARM_X, LEG_Z = FIT.x(0.27), FIT.z(0.9)
ARM_L = lambda c: c.x > ARM_X  # noqa: E731
ARM_R = lambda c: c.x < -ARM_X  # noqa: E731
LEG_L = lambda c: c.z < LEG_Z and c.x > 0.0  # noqa: E731
LEG_R = lambda c: c.z < LEG_Z and c.x < 0.0  # noqa: E731
ALL = lambda c: True  # noqa: E731


def arm_cut(t, keep_outer=False):
    """Planes across both arms at fraction t from shoulder (0) to wrist (1)."""
    cuts = []
    for side, region in ((1, ARM_L), (-1, ARM_R)):
        sh, el, wr, _ = arm_pts(side)
        path = [sh, el, wr]
        p = sh.lerp(el, t * 2) if t <= 0.5 else el.lerp(wr, (t - 0.5) * 2)
        n = (el - sh).normalized() if t <= 0.5 else (wr - el).normalized()
        if keep_outer:
            n = -n
        cuts.append((p, n, region))
        del path
    return cuts


def leg_cut(z, keep_lower=False):
    n = (0, 0, 1) if keep_lower else (0, 0, -1)
    z = FIT.z(z)
    return [((0, 0, z), n, LEG_L), ((0, 0, z), n, LEG_R)]


def lathe(name, rings, seg=40, sy=1.0, center=(0, 0), folds=0.0):
    """Surface of revolution; rings = [(z, r), ...] top to bottom (open tube)."""
    bm = bmesh.new()
    loops = []
    z0 = rings[0][0]
    for z, r in rings:
        def rad(a, r=r, z=z):  # cloth folds deepen toward the hem
            return r + folds * min(1.0, (z0 - z) / 0.5) * math.sin(a * 9) * (0.6 + 0.4 * math.sin(a * 4 + 1))

        loop = [bm.verts.new((center[0] + math.cos(a) * rad(a), center[1] + math.sin(a) * rad(a) * sy, z))
                for a in (2 * math.pi * i / seg for i in range(seg))]
        loops.append(loop)
    for a, b in zip(loops, loops[1:]):
        for i in range(seg):
            bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    link(ob)
    return ob


def fray(ob, depth, notch=6):
    """Ragged, worn hem: the lowest ring of an open lathe tube is torn back by uneven amounts."""
    rng = random.Random(ob.name)
    zs = [v.co.z for v in ob.data.vertices]
    zmin = min(zs)
    for i, v in enumerate(v for v in ob.data.vertices if v.co.z < zmin + 0.001):
        tear = depth * rng.random() ** 1.6
        if rng.randrange(notch) == 0:
            tear = depth * (1.4 + rng.random())  # a deep rip every so often
        v.co.z += tear
    ob.data.update()


def thicken(ob, t, sub=1):
    if sub:
        ob.modifiers.new("sub", "SUBSURF").levels = sub
    s = ob.modifiers.new("thick", "SOLIDIFY")
    s.thickness = t
    s.offset = 0
    apply_all(ob)


def kit_warrior():
    """Warrior heavy kit, Gallowglass look."""
    # ---------------------------------------------------------------- kit pieces
    TORSO = {"Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder",
             "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg"}
    pieces = []

    trews = shell("Legs_Trews", {"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "Hips"},
                  leg_cut(0.16),
                  0.006, 0.004, M["wool"])
    pieces.append(trews)

    aketon = shell("Chest_Aketon", TORSO, arm_cut(0.72) + [((0, 0, 1.585), (0, 0, 1), ALL),
                   ((0, 0, 0.7), (0, 0, -1), ALL)], 0.016, 0.01, M["quilt"], relax=20)
    pieces.append(aketon)

    hauberk = shell("Chest_Hauberk", TORSO,
                    arm_cut(0.52) + [((0, 0, 1.56), (0, 0, 1), ALL), ((0, 0, 0.98), (0, 0, -1), ALL)],
                    0.034, 0.006, M["mail"], relax=30)
    pieces.append(hauberk)

    # mail skirt flaring from the waist to the knee, split front and back for stride
    skirt = lathe("Chest_HauberkSkirt", [(1.0, 0.19), (0.9, 0.222), (0.78, 0.25), (0.62, 0.285)],
                  seg=48, sy=0.78)
    bm = bmesh.new()
    bm.from_mesh(skirt.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.calc_center_median().x) < 0.02
                               and f.calc_center_median().z < 0.82], context="FACES")
    bm.to_mesh(skirt.data)
    bm.free()
    fray(skirt, 0.02, notch=9)
    thicken(skirt, 0.007)
    finish(skirt, M["mail"])
    rig_by_transfer(skirt)
    pieces.append(skirt)

    gloves = shell("Hands_Gloves", {"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"} | FINGER_BONES,
                   arm_cut(0.63, keep_outer=True), 0.009, 0.006, M["leather"])
    pieces.append(gloves)

    boots = shell("Feet_Boots", {"LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "LeftToes", "RightToes"},
                  leg_cut(0.36, keep_lower=True), 0.014, 0.012, M["leather"], relax=25, fill=0.009)
    pieces.append(boots)

    # bascinet: tall pointed helm with an open face
    helm = lathe("Head_Bascinet", [(1.935, 0.004), (1.91, 0.04), (1.87, 0.085), (1.82, 0.115),
                                   (1.77, 0.128), (1.72, 0.128), (1.68, 0.122)], seg=48, sy=1.1,
                 center=(0, 0.012))
    bm = bmesh.new()
    bm.from_mesh(helm.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < -0.04
                               and f.calc_center_median().z < 1.79
                               and abs(f.calc_center_median().x) < 0.075], context="FACES")
    bm.to_mesh(helm.data)
    bm.free()
    thicken(helm, 0.008)
    finish(helm, M["steel"])
    rig_by_transfer(helm)
    pieces.append(helm)

    # aventail: mail cape from the helm rim to the shoulders
    # mail aventail: a shell of the neck and shoulder tops, so it drapes like a mail collar
    # (the whole neck up to the jaw line, rising into the helmet)
    avent = shell("Head_Aventail", {"Neck", "UpperChest", "Chest", "LeftShoulder", "RightShoulder"},
                  [((0, 0, 1.43), (0, 0, -1), ALL),
                   ((0.21, 0, 0), (1, 0, 0), ALL), ((-0.21, 0, 0), (-1, 0, 0), ALL)],
                  0.046, 0.006, M["mail"], relax=20)
    pieces.append(avent)

    # belt + buckle
    # a flat, worn leather strap (retarget_kit.py cinches it round whatever is worn under it)
    belt = lathe("Belt_Leather", [(1.026, 0.214), (1.0, 0.217), (0.974, 0.214)], seg=56, sy=0.8, center=(0, 0.005))
    thicken(belt, 0.008, sub=0)
    finish(belt, M["leather"])
    rig_by_transfer(belt)
    pieces.append(belt)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.172, 1.0))
    buckle = bpy.context.object
    buckle.name = "Belt_Buckle"
    buckle.scale = (0.05, 0.012, 0.055)
    bpy.ops.object.transform_apply(scale=True)
    bev = buckle.modifiers.new("bev", "BEVEL")
    bev.width = 0.006
    apply_all(buckle)
    finish(buckle, M["bronze"], smooth=False)
    rig_by_transfer(buckle)
    pieces.append(buckle)

    # spaulders: three overlapping steel lames shaped on the deltoid itself (body patches pushed
    # out over the mail), each lower lame tucked under the one above it
    for side, sx in ((1, "_l"), (-1, "_r")):
        for i, (t0, t1, off) in enumerate(((-0.055, 0.035, 0.05), (0.02, 0.085, 0.045), (0.07, 0.13, 0.04))):
            sp = deltoid_lame("Shoulders_Lame%d%s" % (i, sx), side, t0, t1, off, 0.006, M["steel"])
            pieces.append(sp)

    # chest ember brooch (player identity: the only orange on the hero)
    hit, loc, nrm, _ = hauberk.ray_cast(Vector((0, -1.0, FIT.z(1.39))), Vector((0, 1, 0)))
    loc = loc if hit else Vector((0, -0.2, 1.39))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.022, location=loc + Vector((0, -0.004, 0)))
    ember = bpy.context.object
    ember.name = "Chest_Ember"
    ember.scale = (1, 0.55, 1.3)
    bpy.ops.object.transform_apply(scale=True)
    finish(ember, M["ember"], smooth=False)
    rig_by_transfer(ember)
    ember["onbody"] = 1
    pieces.append(ember)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.03, minor_radius=0.006, location=loc + Vector((0, -0.002, 0)),
                                     rotation=(math.pi / 2, 0, 0))
    ring = bpy.context.object
    ring.name = "Chest_EmberSetting"
    bpy.ops.object.transform_apply(rotation=True)
    finish(ring, M["bronze"])
    rig_by_transfer(ring)
    ring["onbody"] = 1
    pieces.append(ring)


    # ---------------------------------------------------------------- sparth axe
    def sparth():
        """Gallowglass long axe: 1.75 m oak haft, crescent head. Built at origin, haft on +Z."""
        parts = []
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.017, depth=1.62, location=(0, 0, 0.81))
        haft = bpy.context.object
        finish(haft, M["oak"])
        parts.append(haft)
        for z in (1.05, 1.13):  # leather grip wraps
            bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.02, depth=0.05, location=(0, 0, z))
            finish(bpy.context.object, M["leather"])
            parts.append(bpy.context.object)
        bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.02, radius2=0.004, depth=0.09, location=(0, 0, 1.665))
        finish(bpy.context.object, M["steel"])
        parts.append(bpy.context.object)
        # crescent blade outline in the XZ plane (blade faces -X)
        outer = [(-0.05 - 0.17 * math.sin(math.pi * t), 1.32 + 0.36 * t) for t in [i / 16 for i in range(17)]]
        inner = [(-0.03, 1.62), (-0.025, 1.52), (-0.03, 1.40), (-0.035, 1.32)]
        pts = outer + inner
        bm = bmesh.new()
        vs = [bm.verts.new((x, 0, z)) for x, z in pts]
        bm.faces.new(vs)
        me = bpy.data.meshes.new("blade")
        bm.to_mesh(me)
        bm.free()
        blade = bpy.data.objects.new("blade", me)
        link(blade)
        s = blade.modifiers.new("t", "SOLIDIFY")
        s.thickness = 0.012
        s.offset = 0
        b = blade.modifiers.new("b", "BEVEL")
        b.width = 0.003
        apply_all(blade)
        finish(blade, M["steel"], smooth=False)
        parts.append(blade)
        # socket + langets
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.024, depth=0.3, location=(0, 0, 1.47))
        finish(bpy.context.object, M["steel"])
        parts.append(bpy.context.object)
        bpy.ops.object.select_all(action="DESELECT")
        for p in parts:
            p.select_set(True)
        bpy.context.view_layer.objects.active = haft
        bpy.ops.object.join()
        axe = bpy.context.object
        axe.name = "MainHand_Sparth"
        return axe


    axe = sparth()
    GRIP = 1.09  # haft height held by the right hand
    # rest pose: the haft runs through the right palm along -Y (see poses.GRIP_REST)
    _, _, wr, ha = arm_pts(-1)
    palm = wr + (ha - wr) * 0.45
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # grip point -> palm, haft +Z -> -Y
    axe.data.transform(Matrix.Translation(palm) @ grip_rot(-1) @ Matrix.Translation((0, 0, -GRIP)))
    # bone parent to RightHand (Blender bone parents sit at the bone tail)
    hb = ARM.data.bones["RightHand"]
    axe.parent = ARM
    axe.parent_type = "BONE"
    axe.parent_bone = "RightHand"
    axe.matrix_parent_inverse = (ARM.matrix_world @ hb.matrix_local
                                 @ Matrix.Translation((0, hb.length, 0))).inverted()
    axe["onbody"] = 1
    pieces.append(axe)
    return pieces

# ---------------------------------------------------------------- shared kit helpers
def add_ember(chest_ob, z=1.39):
    """Chest ember brooch: the player's identity light, the only orange on the hero."""
    out = []
    hit, loc, _, _ = chest_ob.ray_cast(Vector((0, -1.0, FIT.z(z))), Vector((0, 1, 0)))
    loc = loc if hit else Vector((0, -0.2, z))
    middle = loc + Vector((0, -0.004, 0))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0, location=middle,
                                         rotation=(math.pi / 2, 0, 0))
    e = bpy.context.object
    e.name = "Chest_Ember"
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    half = (0.024, 0.0125, 0.0275)  # fills the setting: the old one left a dark gap either side
    e.scale = half
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bm = bmesh.new()
    bm.from_mesh(e.data)
    behind = [v for v in bm.verts if v.co.y > 0.001]  # inside the shirt, never seen
    bmesh.ops.delete(bm, geom=behind, context="VERTS")
    bm.to_mesh(e.data)
    bm.free()
    finish(e, M["ember_stone"])
    light_from_within(M["ember_stone"], middle, half)
    rig_by_transfer(e)
    out.append(e)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.03, minor_radius=0.006, location=loc + Vector((0, -0.002, 0)),
                                     rotation=(math.pi / 2, 0, 0))
    r = bpy.context.object
    r.name = "Chest_EmberSetting"
    bpy.ops.object.transform_apply(rotation=True)
    finish(r, M["bronze"])
    rig_by_transfer(r)
    out.append(r)
    for o in out:
        o["onbody"] = 1
    return out


def join(name, parts):
    activate_all(parts)
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob


def activate_all(obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def held(ob, bone, grip, side):
    """Bone-parent a weapon built along +Z (grip at height `grip`) so the haft runs
    through the palm along -Y in the rest pose."""
    _, _, wr, ha = arm_pts(side)
    palm = wr + (ha - wr) * 0.45
    activate_all([ob])
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    ob.data.transform(Matrix.Translation(palm) @ grip_rot(side) @ Matrix.Translation((0, 0, -grip)))
    rigid(ob, bone)
    ob["onbody"] = 1
    return ob


def rigid(ob, bone):
    b = ARM.data.bones[bone]
    ob.parent = ARM
    ob.parent_type = "BONE"
    ob.parent_bone = bone
    ob.matrix_parent_inverse = (ARM.matrix_world @ b.matrix_local
                                @ Matrix.Translation((0, b.length, 0))).inverted()


def cyl(r, depth, loc, mat_, rot=(0, 0, 0), verts=12, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc,
                                        rotation=rot)
    o = bpy.context.object
    finish(o, mat_)
    return o


def drop_faces(ob, pred):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if pred(f.calc_center_median())], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def open_collar(ob, neck, half=0.06, wobble=0.0025):
    """Tear a V down the front of a shirt from height NECK: HALF wide each side and as deep. The cloth
    is cut along the V first, so the edge is one line and not a staircase of whole faces; then the edge
    wanders by WOBBLE m, like cloth that was torn and has frayed since."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    apex = neck - half
    for sg in (1, -1):
        for co, no in (((0, 0, apex), (-sg, 0, 1)), ((sg * half, 0, 0), (1, 0, 0))):
            faces = [f for f in bm.faces if f.calc_center_median().y < 0
                     and all(v.co.z > apex - 0.02 and -0.02 < v.co.x * sg < half + 0.02 for v in f.verts)]
            geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
            bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=Vector(no).normalized())
    gone = [f for f in bm.faces if (c := f.calc_center_median()).y < 0 and abs(c.x) < half and c.z > apex + abs(c.x)]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    for v in {v for e in bm.edges if e.is_boundary for v in e.verts}:
        x, z = v.co.x, v.co.z
        if v.co.y < 0 and abs(x) < half + 0.004 and z > apex - 0.004:
            v.co.x += wobble * math.sin(z * 410 + 1.7 * math.sin(z * 173))
            v.co.z += wobble * math.sin(x * 370 + 2.1 * math.sin(x * 149))
    bm.to_mesh(ob.data)
    bm.free()


LEGS = {"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "Hips"}
FEET = {"LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "LeftToes", "RightToes"}
TORSO_ALL = {"Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder",
             "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg"}

M.update({
    "linen": mat("Linen", (0.1, 0.088, 0.068), 0.9, 0.0, ("noise", 160, 0.12)),
    "kernwool": mat("KernWool", (0.035, 0.045, 0.052), 0.95, 0.0, ("noise", 110, 0.25)),
    "fringe": mat("Fringe", (0.07, 0.068, 0.062), 0.95),
    "moss": mat("MossWool", (0.04, 0.05, 0.035), 0.95, 0.0, ("noise", 120, 0.2)),
    "robe": mat("SolasiRobe", (0.075, 0.072, 0.068), 0.95, 0.0, ("noise", 140, 0.1)),
    "wrap": mat("DarkWrap", (0.03, 0.028, 0.03), 0.9, 0.0, ("quilt", 70, 0.25)),
    "glyph": mat("Glyph", (0.5, 0.45, 1.0), 0.3, 0.0, None, ((0.55, 0.5, 1.0), 18)),
    "crystal": mat("Crystal", (0.75, 0.85, 1.0), 0.05, 0.0, None, ((0.7, 0.82, 1.0), 25)),
    "feather": mat("Feather", (0.16, 0.15, 0.13), 0.8),
})


# ---------------------------------------------------------------- Ranger
def kit_ranger():
    """Ranger kit, Kern look: léine, leather jerkin, fringed wool mantle and hood, bow."""
    P = []
    P.append(shell("Legs_Trews", LEGS | {"LeftFoot", "RightFoot"}, leg_cut(0.11), 0.005, 0.004, M["moss"], relax=6))
    leine = shell("Chest_Leine", TORSO_ALL, arm_cut(0.9) + [((0, 0, 1.58), (0, 0, 1), ALL),
                  ((0, 0, 0.95), (0, 0, -1), ALL)], 0.012, 0.006, M["linen"], relax=25)
    P.append(leine)
    skirt = lathe("Chest_LeineSkirt", [(1.0, 0.2), (0.88, 0.225), (0.76, 0.25), (0.66, 0.27)], seg=48, sy=0.8)
    drop_faces(skirt, lambda c: abs(c.x) > 0.17 and c.z < 0.85)  # side slits
    fray(skirt, 0.04)
    thicken(skirt, 0.005)
    finish(skirt, M["linen"])
    rig_by_transfer(skirt)
    P.append(skirt)
    jerkin = shell("Chest_Jerkin", TORSO_ALL - {"LeftLowerArm", "RightLowerArm"},
                   arm_cut(0.1) + [((0, 0, 1.53), (0, 0, 1), ALL), ((0, 0, 0.98), (0, 0, -1), ALL)],
                   0.026, 0.008, M["leather"], relax=30)
    P.append(jerkin)
    # bracers: leather on the outer forearm
    P.append(shell("Hands_Bracers", {"LeftLowerArm", "RightLowerArm"},
                   arm_cut(0.62, keep_outer=True) + arm_cut(0.94), 0.012, 0.006, M["leather"], relax=6))
    P.append(shell("Feet_Brogues", FEET, leg_cut(0.19, keep_lower=True), 0.01, 0.01, M["leather"], relax=12, fill=0.008))
    # mantle (brat): heavy fringed wool cloak hanging from the shoulders
    mantle = lathe("Back_Mantle", [(1.6, 0.13), (1.555, 0.22), (1.5, 0.3), (1.3, 0.3), (1.1, 0.305),
                                   (0.9, 0.315), (0.78, 0.32)], seg=72, sy=0.66, center=(0, 0.02), folds=0.018)
    drop_faces(mantle, lambda c: c.y < -0.02 and c.z < 1.5)  # open at the front below the shoulders
    fray(mantle, 0.05)
    thicken(mantle, 0.008)
    finish(mantle, M["kernwool"])
    rig_by_transfer(mantle)
    P.append(mantle)
    fr = []
    for i in range(44):  # fringe along the hem
        a = math.pi * (0.04 + 0.92 * i / 43)
        x, y = math.cos(a) * 0.315, 0.02 + math.sin(a) * 0.315 * 0.72
        fr.append(cyl(0.004, 0.07, (x, y, 0.745), M["fringe"], verts=5))
    fringe = join("Back_MantleFringe", fr)
    finish(fringe, M["fringe"])
    rig_by_transfer(fringe)
    P.append(fringe)
    # hood: soft cloth, open face, long point (liripipe) down the back
    hood = lathe("Head_Hood", [(1.93, 0.001), (1.905, 0.06), (1.86, 0.105), (1.8, 0.128), (1.74, 0.135),
                               (1.68, 0.135), (1.62, 0.15), (1.56, 0.19)], seg=48, sy=1.12, center=(0, 0.018))
    drop_faces(hood, lambda c: c.y < -0.035 and 1.66 < c.z < 1.83 and abs(c.x) < 0.085)
    thicken(hood, 0.007)
    finish(hood, M["kernwool"])
    rig_by_transfer(hood)
    P.append(hood)
    # belt, pouch and skean (long knife)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.012, major_segments=48, minor_segments=6,
                                     location=(0, 0.005, 1.0))
    belt = bpy.context.object
    belt.name = "Belt_Thin"
    belt.scale = (1.07, 0.84, 1.4)
    bpy.ops.object.transform_apply(scale=True)
    finish(belt, M["leather"])
    rig_by_transfer(belt)
    P.append(belt)
    pouch = cyl(0.045, 0.09, (0.17, -0.08, 0.95), M["leather"], verts=10)
    pouch.scale = (1, 0.55, 1)
    pouch.name = "Belt_Pouch"
    rig_by_transfer(pouch)
    P.append(pouch)
    k1 = cyl(0.012, 0.12, (-0.18, -0.05, 0.93), M["leather"], rot=(0, 0.25, 0), verts=8)
    k2 = cyl(0.016, 0.03, (-0.195, -0.05, 1.0), M["bronze"], rot=(0, 0.25, 0), verts=8)
    skean = join("Belt_Skean", [k1, k2])
    rig_by_transfer(skean)
    P.append(skean)
    P += add_ember(jerkin)
    # quiver on the back, rigid on UpperChest
    q = [cyl(0.045, 0.55, (0, 0, 0.275), M["leather"], verts=14)]
    for i in range(7):
        a = i * 0.9
        x, y = math.cos(a) * 0.022, math.sin(a) * 0.022
        q.append(cyl(0.004, 0.18, (x, y, 0.62), M["oak"], verts=5))
        q.append(cyl(0.012, 0.07, (x, y, 0.69), M["feather"], verts=3, r2=0.002))
    quiver = join("Back_Quiver", q)
    quiver.data.transform(Matrix.Translation((0.06, 0.17, 1.02)) @ Matrix.Rotation(-0.45, 4, "Y")
                          @ Matrix.Rotation(0.15, 4, "X"))
    rigid(quiver, "UpperChest")
    P.append(quiver)
    # longbow in the left (bow) hand: 1.6 m yew stave
    b = []
    segs = 24
    pts = []
    for i in range(segs + 1):
        t = i / segs * 2 - 1
        pts.append(Vector((0, 0.09 * (1 - t * t) - 0.02 * t ** 4, 0.8 * t)))
    for p0, p1, i in zip(pts, pts[1:], range(segs)):
        mid = (p0 + p1) / 2
        d = p1 - p0
        r = 0.016 - 0.008 * abs(i - segs / 2) / (segs / 2)
        o = cyl(r, d.length * 1.02, mid, M["oak"], verts=8)
        o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        b.append(o)
    b.append(cyl(0.0015, 1.6, (0, -0.02 * 1 + 0.0, 0), M["fringe"], verts=4))  # string
    b.append(cyl(0.02, 0.1, (0, 0.0, 0), M["leather"], verts=10))  # grip wrap
    bow = join("MainHand_Longbow", b)
    bow.data.transform(Matrix.Translation((0, 0, 0.8)))  # grip at height 0.8
    held(bow, "LeftHand", 0.8, 1)
    P.append(bow)
    return P


# ---------------------------------------------------------------- Castaway (base outfit)
def kit_castaway():
    """What the hero washes ashore in, before any gear: torn shirt, torn breeches, torn boots.
    Class-free; every class starts in it and gear goes on over it."""
    P = []
    M["sailcloth"] = mat("Sailcloth", (0.11, 0.096, 0.074), 0.95, 0.0, ("noise", 130, 0.18))  # unbleached, filthy
    M["breeches"] = mat("Breeches", (0.045, 0.043, 0.04), 0.95, 0.0, ("noise", 110, 0.2))
    M["oldleather"] = mat("OldLeather", (0.055, 0.04, 0.03), 0.8, 0.0, ("noise", 50, 0.3))
    shirt_bones = TORSO_ALL
    # sleeves torn off at different lengths, untucked hem over the hips, open neck
    sleeves = [c for c in arm_cut(0.37) if c[2] is ARM_L] + [c for c in arm_cut(0.31) if c[2] is ARM_R]
    shirt = shell("Chest_Shirt", shirt_bones, sleeves + [((0, 0, 1.585), (0, 0, 1), ALL),
                  ((0, 0, 0.97), (0, 0, -1), ALL)], 0.018, 0.005, M["sailcloth"], relax=90,
                  rag=(0.03, 0.0, 1, (1.48, 9.0)), dense=1, wrinkle=(0.006, 0.035),
                  pin=lambda c: c.z > FIT.z(1.45) and abs(c.x) < FIT.x(0.2),
                  ragged=(0.012, 5, lambda c: abs(c.x) > FIT.x(0.2) and c.z > FIT.z(1.1)))
    neck = FIT.z(1.5)
    open_collar(shirt, neck)
    P.append(shirt)
    # untucked shirt tail hanging loose over the waistband, hem torn (swings on the Skirt chains)
    rings = [(1.04, 0.19), (1.0, 0.2), (0.96, 0.208), (0.92, 0.214), (0.88, 0.219), (0.84, 0.223), (0.8, 0.227)]
    rings = [(z0 + (z1 - z0) * k / 3, r0 + (r1 - r0) * k / 3)
             for (z0, r0), (z1, r1) in zip(rings, rings[1:]) for k in range(3)] + rings[-1:]
    tail = lathe("Chest_ShirtTail", rings, seg=120, sy=0.74, folds=0.011)

    def slits(co):  # open at the hips and in front for the stride, each wider toward the hem
        wave = 0.004 * math.sin(co.z * 170)
        if abs(co.x) > 0.1:
            lean = 0.008 * math.sin(co.z * 70) + (0.015 if co.x > 0 else -0.02)
            return abs(co.y - lean) - ((0.93 if co.x > 0 else 0.9) - co.z) * 0.45
        # each thigh lifts its own half of the front: whole, the cloth stretched from one to the other
        return abs(co.x - 0.004 - wave) - (0.945 - co.z) * 0.2 if co.y < 0 else 1.0

    bm = bmesh.new()
    bm.from_mesh(tail.data)
    rip(bm, 0.02, 4, lambda c: c.z < 0.9, slit=slits)
    bm.to_mesh(tail.data)
    bm.free()
    wrinkles(tail, 0.02, 0.05, "folds", 2, (1.0, 1.0, 6.0))
    solid = tail.modifiers.new("thick", "SOLIDIFY")
    solid.thickness, solid.offset = 0.005, 0
    thin_edges(tail, solid, lambda c: c.z < 1.0)
    apply_all(tail)
    tail.vertex_groups.remove(tail.vertex_groups["thick"])
    finish(tail, M["sailcloth"])
    rig_by_transfer(tail)
    P.append(tail)
    # legs torn off below the knee, one longer than the other; the waistband stays whole
    legs = [((0, 0, 0.36), (0, 0, -1), LEG_L), ((0, 0, 0.44), (0, 0, -1), LEG_R)]
    breeches = shell("Legs_Breeches", LEGS, [(FIT.p(p), n, r) for p, n, r in legs], 0.009, 0.005, M["breeches"],
                     relax=30, rag=(0.035, 0.0, 2, (-9.0, 0.8), 0.35), dense=1, wrinkle=(0.006, 0.03),
                     pin=lambda c: c.z > FIT.z(0.86),
                     ragged=(0.016, 6, lambda c: c.z < FIT.z(0.7)))
    P.append(breeches)
    boots = shell("Feet_Boots", FEET, leg_cut(0.27, keep_lower=True), 0.013, 0.011, M["oldleather"],
                  relax=20, fill=0.006, rag=(0.025, 0.0, 3), dense=1, wrinkle=(0.008, 0.018))
    P.append(boots)
    P += castaway_hair()
    P += add_ember(shirt)
    return P


def strand_texture(path, base, seed=3, size=(1024, 2048), cols=4, grey=0.0):
    """Hair-card texture drawn in code (21 Dec redo, painted realism): each of the COLS columns is one
    LOCK of hair rather than a spray of single hairs. A lock is a solid, darker under-layer in a
    tapering envelope (so no speckled gaps let the scalp or volume show through) with ~50 coarse
    strands on top that converge toward the tip; strands are lighter in the middle of the lock and
    darker at its edges, tips are slightly sun-bleached and break up into a few ragged ends. The
    columns differ in tone (warm, neutral, sun-lightened, deep) so neighbouring cards vary in colour.
    GREY = share of strands gone grey, rising from column to column (salt and pepper hair).
    RGBA PNG at PATH; roots at the top (V = 1 in the card UVs), tips toward the bottom."""
    import numpy as np
    from PIL import Image

    rng = np.random.default_rng(seed)
    W, Hh = size
    cw = W // cols
    col = np.zeros((Hh, W, 3), np.float32)
    alpha = np.zeros((Hh, W), np.float32)
    t = (np.arange(Hh, dtype=np.float32) / (Hh - 1))[:, None]  # 0 root .. 1 tip
    xs = np.arange(cw, dtype=np.float32)[None, :] + 0.5
    base = np.array(base, np.float32)
    tones = [np.array(v, np.float32) for v in ((1.0, 1.0, 1.0), (1.05, 0.99, 0.93), (1.1, 1.07, 1.02),
                                               (0.9, 0.91, 0.92))]
    # sun-lightened tip colour (linear); on fair hair a little lighter than the hair itself
    bleach = np.maximum(np.array((0.16, 0.105, 0.065), np.float32), base * 1.2) if base.max() > 0.12 else \
        np.array((0.16, 0.105, 0.065), np.float32)
    for c in range(cols):
        cx = cw / 2 + rng.uniform(-0.04, 0.04) * cw
        # lock envelope: full width near the root, gathering to a point at the tip
        half = (0.46 - 0.2 * t ** 1.6) * cw
        tip_end = 0.86
        env = np.clip(1.0 - np.abs(xs - cx) / half, 0, 1)
        under = (env > 0.12) * (t < tip_end - 0.2 * (np.abs(xs - cx) / half) ** 2)
        # soft root: the under-layer starts a little way down, strands start at staggered heights,
        # so a card's root never shows as a hard line along the hairline
        under = under * (t > 0.06 + 0.04 * (0.5 + 0.5 * np.sin(xs * 0.21 + c)))
        tone = tones[c % len(tones)]
        cc = np.broadcast_to(base * tone * 0.8, (Hh, cw, 3)).copy()  # dark under-layer: depth
        ca = np.where(under, 0.75, 0.0).astype(np.float32)
        subs = cx + np.array([-0.2, 0.0, 0.19]) * cw + rng.uniform(-0.03, 0.03, 3) * cw  # tips split in 3
        for k in range(80 + 6 * c):
            u0 = rng.uniform(-1, 1)  # place across the lock at the root, -1..1
            end = rng.uniform(0.82, 1.0) if rng.random() > 0.3 else rng.uniform(0.55, 0.82)
            wid = rng.uniform(1.6, 4.2)
            amp, fr, ph = rng.uniform(0.5, 3.0), rng.uniform(0.6, 1.6), rng.uniform(0, 6.3)
            sub = subs[min(2, int((u0 + 1) * 1.5))]
            xr = cx + u0 * (0.44 - 0.12 * t) * cw
            g = np.clip((t - 0.3) / 0.6, 0, 1) ** 1.3
            xpos = xr + (sub + (xr - cx) * 0.25 - xr) * g + amp * np.sin(fr * 6.283 * t + ph)
            w = wid * (1 - 0.35 * np.clip(t / end, 0, 1) ** 3)
            a = np.clip(1.25 - np.abs(xs - xpos) / w, 0, 1) * (t < end)
            a *= np.clip((end - t) / 0.04, 0, 1) ** 0.5  # tapered tip
            a *= np.clip((t - rng.uniform(0.0, 0.08)) / 0.03, 0, 1)  # staggered root
            centre = 1.0 - 0.3 * abs(u0) ** 1.5  # lighter in the middle of the lock
            sh = rng.uniform(0.85, 1.15) * centre
            hue = base
            if grey and rng.random() < grey * (0.2 + 2.0 * c / max(1, cols - 1)):
                hue = np.array(GREY_COL, np.float32)
            sc = hue * tone * sh
            sc = sc + (np.maximum(bleach, hue) * tone - sc) * (0.45 * np.clip((t - 0.55) / 0.45, 0, 1))[..., None]
            sel = a > ca * 0.9
            cc = np.where(sel[..., None], sc, cc)
            ca = np.maximum(ca, a)
        alpha[:, c * cw:(c + 1) * cw] = ca
        col[:, c * cw:(c + 1) * cw] = cc
    a = np.clip(alpha, 0, 1)
    srgb = np.where(col <= 0.0031308, col * 12.92, 1.055 * np.power(np.clip(col, 1e-6, 1), 1 / 2.4) - 0.055)
    rgba = np.dstack([np.clip(srgb, 0, 1), a])
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(path)
    return path


def card_mat(name, base, path):
    """Alpha-clipped, two-sided hair-card material (exports as glTF alphaMode MASK)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    img = bpy.data.images.load(path)
    img.pack()
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    nt.links.new(t.outputs["Color"], p.inputs["Base Color"])
    cut = nt.nodes.new("ShaderNodeMath")
    cut.operation = "GREATER_THAN"
    cut.inputs[1].default_value = 0.4
    nt.links.new(t.outputs["Alpha"], cut.inputs[0])
    nt.links.new(cut.outputs[0], p.inputs["Alpha"])
    p.inputs["Roughness"].default_value = 0.55
    m.use_backface_culling = False
    if hasattr(m, "surface_render_method"):
        m.surface_render_method = "DITHERED"
    return m


BEARD = False  # M, 20 Dec 23:34: no beard. True brings back the long braided beard (512cf13)


HAIR_COL = (0.075, 0.046, 0.027)  # warm mid-brown (linear); near-black turns navy in the painted shadow
HAIRLINE = 0.026  # plane height above the brows (m); the sloped forehead puts the hairline ~6.5 cm up
# Hero variants (M, 21 Dec: male or female hero, picked at the start): EMBER_HERO = the same JSON
# build_body_mh.py read. It picks the hair style and colour; the default is the tied-back castaway.
#   tied      swept back, tied at the back of the head, short tail (default hero)
#   ponytail  swept back, tied a little higher, long tail down the back (TAIL m below the tie)
#   loose     no tie: falls from a parting over the skull and hangs to LENGTH m from the crown
#   crop      short, swept back, no tie
#   (loose + "tuck": true runs the hair back over the ears and behind them instead of over them)
HERO = json.load(open(os.environ["EMBER_HERO"])) if os.environ.get("EMBER_HERO") else {}
HAIR_COL = tuple(HERO.get("card_col", HERO.get("hair_col", HAIR_COL)))  # hair_col alone = the mock-up's strands
HAIR_GREY = HERO.get("grey", 0.0)  # share of grey strands
GREY_COL = (0.27, 0.265, 0.26)
HAIR_SHADE = HERO.get("scalp_shade", 1.0)  # scalp shell and volume next to the cards' texture colour; dark hair
# needs more, because the painterly shader the shell gets sinks dark colours to black
HAIRLINE = HERO.get("hairline", HAIRLINE)
HAIR_STYLE = HERO.get("hair", "tied")
HAIR_TAIL = HERO.get("tail", 0.075)  # tail length below the tie (m)
HAIR_LENGTH = HERO.get("length", 0.3)  # loose hair: crown to tips (m)
HAIR_PART = HERO.get("part", 0.0)  # loose hair: parting x offset (m), 0 = centre
# (0.052 gave a 9.5 cm forehead that read as receding in-game)


def castaway_hair():
    """Norse-Gaelic castaway (M, 19 Dec; redone 21 Dec in a grounded painted-realism direction):
    natural long hair over the whole crown and sides, swept back over the skull and tied at the back
    of the head, with a short loose tail. Built from wide lock cards (strand_texture draws each card as
    a whole lock) gathered into clumps, over a solid hair volume of the same colour, with a soft, low
    hairline that fades into the skin. Clean-shaven (M, 20 Dec); eyebrows are painted into the skin
    (build_body_mh.brow_masks): cards that small read as black blocks in-engine."""
    # the volume under the cards: the cards' mid-tone, so gaps between cards read as hair, not holes
    # (a darker volume went near-black and navy under the painterly shadow tint)
    # darker reads navy at the parting. A hero's volume matches the cards as the game draws them, or fair hair
    # shows white slabs wherever the volume peeks out
    grey_mix = [c + (g - c) * HAIR_GREY for c, g in zip(HAIR_COL, GREY_COL)]
    luma = 0.3 * grey_mix[0] + 0.59 * grey_mix[1] + 0.11 * grey_mix[2]  # and duller: bare, it read orange
    M["hair"] = mat("Hair", tuple((c * 0.55 + luma * 0.45) * HAIR_SHADE for c in grey_mix) if "card_col" in HERO
                    else tuple(c * 1.85 for c in HAIR_COL), 0.7, 0.0)
    hb = ARM.data.bones["Head"]
    h0 = Vector(hb.head_local)
    top = max(v.co.z for v in BODY.data.vertices)
    H = top - h0.z  # skull height above the head joint
    cy = h0.y
    brow_z = max(ARM.data.bones[s + "Eye"].head_local.z for s in ("Left", "Right")) + 0.02
    zf, zb = brow_z + HAIRLINE, h0.z - 0.02
    yf, yb = cy - 0.1, cy + 0.1
    t = Vector((0, yb - yf, zb - zf)).normalized()
    n = Vector((0, -t.z, t.y))  # normal of the hairline plane, pointing down and forward
    if n.z > 0:
        n = -n
    side = lambda c: True  # noqa: E731  (body-space planes, not design-space)
    ear = h0.z + 0.33 * H
    # front hairline: level across the forehead, then dropping down the temples toward the ears (one
    # plane per side, tilted in x), so the sides are covered instead of shaved-looking
    xm, slope = 0.03, 0.5  # 0.8 with the lower hairline pulled the temples to the brows
    centre = lambda c: abs(c.x) <= xm  # noqa: E731
    left = lambda c: c.x >= xm  # noqa: E731
    right = lambda c: c.x <= -xm  # noqa: E731
    k = slope * abs(n.z)
    cuts = [(Vector((0, yf, zf)), n, centre),
            (Vector((xm, yf, zf)), (n + Vector((-k, 0, 0))).normalized(), left),
            (Vector((-xm, yf, zf)), (n + Vector((k, 0, 0))).normalized(), right),
            (Vector((0.0, cy - 0.02, ear + 0.012)), Vector((0, 0.25, -1)).normalized(), side)]
    full_back = HERO.get("sides", "short") == "low"  # hair down to the nape behind the ears (no short sides)
    if full_back:  # front cuts + a nape line; the ear plane is applied per face below (big back faces)
        ear_plane = cuts.pop()
        cuts.append((Vector((0.0, 0.0, h0.z - 0.045)), Vector((0, 0, -1)), side))  # nape hairline
    # ^ clear of the ears, but lower toward the face: the old plane rose toward the front and shaved
    # the temples into a receding M-shaped hairline
    # the scalp under the hair: a thin shell close to the skin with a finely broken edge
    # the back of the skull below the ears is Neck-weighted on this body: take it in for full-back styles
    base = shell("Head_HairBase", {"Head", "Neck"} if full_back else {"Head"}, cuts, 0.003, 0.0015, M["hair"], relax=6, rag=(0.0015, 0.0, 5))
    tie_h = HERO.get("tie_h", 0.42)  # tie height on the back of the skull (share of its height)
    back_y = max(v.co.y for v in BODY.data.vertices if abs(v.co.z - (h0.z + (tie_h + 0.03) * H)) < 0.01)
    tie = Vector((0, back_y + 0.012, h0.z + tie_h * H))  # where the hair is tied at the back
    # below the tie at the back the hair is short: painted on the skin (build_body_mh scalp), no shell
    # (a shell there showed as a navy rim under the tail)
    if not full_back:
        drop_faces(base, lambda c: c.z < tie.z - 0.005 and c.y > cy - 0.01)
    else:  # in front of the back of the ear the old ear plane; behind it the hair runs down to the nape
        ear_vs = [v.co for v in BODY.data.vertices if h0.z < v.co.z < h0.z + 0.45 * H and abs(v.co.x) > 0.06]
        ear_c = sum(ear_vs, Vector()) / max(1, len(ear_vs))
        ear_back = ear_c.y + 0.022
        p0, n0 = ear_plane[0], ear_plane[1]
        drop_faces(base, lambda c: (c.y < ear_back and (c - p0).dot(n0) > 0)
                   or ((c.y - ear_c.y) / 0.03) ** 2 + ((c.z - ear_c.z) / 0.04) ** 2 < 1.0)
    # roots over the whole scalp shell down to the tie (the nape below it stays short)
    top_roots = [(v.co.copy(), v.normal.copy()) for v in base.data.vertices
                 if full_back or ((v.co.z > tie.z - 0.015 or v.co.y < cy - 0.01)
                                  and not (v.co.y > back_y - 0.03 and v.co.z < tie.z + 0.03))]

    if HERO:  # the skull's mesh is dense at the face and coarse on the crown, and one lock per vertex left the
        top_roots = spread_roots(base, top_roots, Vector((0, cy, h0.z + 0.4 * H)))  # crown bald, in rows

    crown = Vector((HAIR_PART, cy + 0.01, top - 0.005))  # loose / crop hair falls away from here
    from mathutils.bvhtree import BVHTree
    skin_tree = BVHTree.FromObject(BODY, bpy.context.evaluated_depsgraph_get())
    neck_z = h0.z - 0.05

    # loose hair tucked behind the ears (hero key "tuck"): strands that reach the ear on the side of
    # the head run back over its top and fall behind it, instead of draping over it (a dark lump)
    tuck = bool(HERO.get("tuck")) and HAIR_STYLE == "loose"
    if tuck:
        tvs = [v.co for v in BODY.data.vertices if h0.z < v.co.z < h0.z + 0.45 * H and abs(v.co.x) > 0.06]
        tuck_c = sum(tvs, Vector()) / max(1, len(tvs))
        tuck_back, tuck_top, tuck_low = tuck_c.y + 0.026, tuck_c.z + 0.036, tuck_c.z - 0.05

    def loose_flow(p, nrm, d, i, rng):  # lies along the skull away from the parting, then hangs
        loc, n2, _, dist = skin_tree.find_nearest(p)
        if tuck and abs(p.x) > 0.045 and p.y < tuck_back and tuck_low < p.z < tuck_top + 0.012 \
                and p.y > cy - 0.075:  # on the side of the head in front of the ear's back: go back
            t = Vector((math.copysign(0.12, p.x), 1.0, -0.12 if p.z > tuck_top else 0.05))
            if n2 is not None:
                t = t - n2 * min(0.0, t.dot(n2))
            return (t.normalized() * 0.85 + d * 0.15).normalized()
        if dist is None or (dist > 0.02 and p.y > cy - 0.06) or p.z < ear - 0.01 and p.y > cy - 0.06:
            # off the skull behind the face: straight down, a little back
            return Vector((rng.uniform(-0.04, 0.04), 0.12, -1)).normalized()
        down = Vector((0, 0.15, -1))
        away = p - crown
        away.z = 0
        away = away.normalized() if away.length > 1e-4 else Vector((0, 1, 0))
        top_w = max(0.0, min(1.0, (p.z - (ear + 0.04)) / 0.05))  # near the parting: comb away from it
        t = down * (1 - 0.6 * top_w) + away * 0.6 * top_w
        if p.y < cy - 0.03 and p.z > brow_z - 0.01:  # the front is swept back over the temples,
            t = Vector((math.copysign(0.55, p.x - HAIR_PART), 0.8, -0.35))  # clear of the eyes and face
        t = t - n2 * t.dot(n2)  # along the skull surface, never out of it
        return (t.normalized() * 0.8 + d * 0.2).normalized()

    def crop_flow(p, nrm, d, i, rng):  # short, brushed up off the brow, back over the crown, down behind
        _loc, n2, _, _dist = skin_tree.find_nearest(p)
        n2 = n2 if n2 is not None else nrm
        r = p - Vector((0, cy + 0.01, h0.z + 0.45 * H))
        # round the skull from front to back. Spreading sideways only over the front and top: behind the
        # crown the two sides meet, else they part down the middle and show a pale stripe (QA, PR 145)
        fw = min(1.0, max(0.0, (cy + 0.02 - p.y) / 0.05))
        t = Vector((p.x * (1.2 * fw - 0.4 * (1 - fw)), r.z, -r.y)).normalized()
        side_w = min(1.0, max(0.0, (abs(p.x) - 0.025) / 0.055))  # the sides are brushed down and back
        t = t * (1 - side_w) + Vector((0, 0.55, -0.85)) * side_w
        t = t + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.22
        t = t - n2 * t.dot(n2)
        return (t.normalized() * 0.8 + d * 0.2).normalized()

    def top_flow(p, nrm, d, i, rng):  # sweep back over the skull toward the tie, then hang as a tail
        if HAIR_STYLE == "loose":
            return loose_flow(p, nrm, d, i, rng)
        if HAIR_STYLE == "crop":
            return crop_flow(p, nrm, d, i, rng)
        to = tie - p
        if to.length < 0.03 or (p.y > tie.y - 0.008 and p.z < tie.z + 0.01):  # past the tie: hang down,
            if HAIR_TAIL > 0.12:  # a long tail: drawn into a round rope that sways a little as it falls
                fall = tie.z - p.z
                y_mid = tie.y + 0.008 + 0.1 * fall
                return Vector((-p.x * 12 + 0.12 * math.sin(fall * 16) + rng.uniform(-0.1, 0.1),
                               0.1 - (p.y - y_mid) * 9 + 0.1 * math.sin(fall * 13 + 1), -1)).normalized()
            return Vector((-p.x * 14 + rng.uniform(-0.1, 0.1), 0.12, -1)).normalized()  # gathered in
        t = to.normalized()
        if t.dot(nrm) < 0:  # follow the skull's curve instead of diving into it (no crumpled cards)
            t = t - nrm * t.dot(nrm) * 0.85
        return (t.normalized() * 0.8 + d * 0.2).normalized()

    tex = strand_texture(os.path.join(OUT, "hair_strands.png"), HAIR_COL, grey=HAIR_GREY)
    M["haircards"] = card_mat("HairCardsCrop" if HAIR_STYLE == "crop" else "HairCards", HAIR_COL, tex)
    from mathutils.kdtree import KDTree

    rk = KDTree(len(top_roots))
    for k, (q0, _n) in enumerate(top_roots):
        rk.insert(q0, k)
    rk.balance()
    # skin around the hair: the hairline fades toward these
    hair_edge = [v.co.copy() for v in BODY.data.vertices
                 if v.co.z > h0.z + 0.2 * H and rk.find(v.co)[2] > (0.011 if HERO else 0.006)]  # roots sit on the shell, 5 mm out

    ek = KDTree(len(hair_edge))
    for k, q0 in enumerate(hair_edge):
        ek.insert(q0, k)
    ek.balance()

    def top_len(p, rng):  # every lock reaches the tie, then the same tail: the tail ends level
        if HAIR_STYLE == "loose":  # tips end on one soft line: crown-to-tip length, shorter at the face
            front = min(1.0, max(0.0, (cy - 0.04 - p.y) / 0.06))
            return max(0.06, HAIR_LENGTH - (top - p.z) - 0.1 * front) * rng.uniform(0.86, 1.08)
        if HAIR_STYLE == "crop":
            up = min(1.0, max(0.0, (p.z - (h0.z + 0.45 * H)) / 0.05))  # clipped sides and nape, longer on top
            return rng.uniform(0.009, 0.015) * (1 - up) + rng.uniform(0.02, 0.032) * up
        if HAIR_TAIL > 0.12:  # tips at different heights: the long tail thins to a point, not a cut end
            return (tie - p).length * 1.05 + HAIR_TAIL * rng.uniform(0.55, 1.0)
        return ((tie - p).length * 1.05 + HAIR_TAIL) * rng.uniform(0.95, 1.05)

    long_ = HAIR_STYLE == "loose" or HAIR_TAIL > 0.12
    if HAIR_STYLE == "loose":  # loose hair hangs below the skull as cards only (no slab under it)
        stop = lambda q: q.z < neck_z  # noqa: E731
    elif HAIR_STYLE == "crop":
        stop = None
    else:
        stop = lambda q: q.y > tie.y + 0.006 or (HAIR_TAIL > 0.12 and (q - tie).length < 0.022)  # noqa: E731
        # ^ the hanging tail is cards only
    if HAIR_STYLE == "crop":  # many small cards lying close: wide ones read as rows of shingles. No volume,
        def clip_width(p, rng):  # finer where it is clipped short, so the sides don't look like scales
            up = min(1.0, max(0.0, (p.z - (h0.z + 0.45 * H)) / 0.05))
            full = rng.uniform(0.002, 0.0032) * (1 - up) + rng.uniform(0.003, 0.0055) * up
            deep = min(1.0, max(0.0, (ek.find(p)[2] - 0.015) / 0.02))  # single fine tufts along the hairline
            return rng.uniform(0.0008, 0.0015) * (1 - deep) + full * deep

        def tone(p, rng):  # a man greys at the temples and sides first: they take the greyer columns
            side = min(1.0, max(0.0, (abs(p.x) - 0.045) / 0.02)) * min(1.0, max(0.0, (cy + 0.05 - p.y) / 0.03))
            return rng.choice((2, 3)) if rng.random() < 0.15 + 0.75 * side else rng.choice((0, 1))

        top_cards, = locks("Head_Hair", thin_hairline(top_roots, hair_edge), top_flow, count=7500, length=top_len,  # the scalp shell is it
                           width=clip_width, segs=3, lift=0.0032, seed=7, taper=0.3, kink=0.03, tip=1.6,
                           card=(M["haircards"], 4), edge=(hair_edge, 0.016), root=0.5, clump=0.2, clump_n=700,
                           column=tone)
        top_hair = None
    else:
        def long_width(p, rng):  # finer locks along the hairline
            deep = min(1.0, max(0.0, (ek.find(p)[2] - 0.012) / 0.025))
            return rng.uniform(0.008, 0.013) * (0.65 + 0.35 * deep)

        top_hair, top_cards = locks("Head_Hair", top_roots, top_flow, count=2100 if long_ else 3000, length=top_len,
                                    width=long_width if long_ else (0.01, 0.016), segs=12 if long_ else 8,
                                    lift=0.004 if long_ else 0.005,
                                    seed=7, taper=0.35, kink=0.012, tip=1.6, mass=(0.55, 3000) if long_ else (0.55, 4500),
                                    card=(M["haircards"], 4), edge=(hair_edge, 0.014 if long_ else 0.022), root=0.3,
                                    clump=0.3, clump_n=220, mass_stop=stop, uv0=0.1 if long_ else 0.0)
    # shade the cards like the volume under them: card normals taken from the smooth hair volume, so
    # neighbouring cards light together instead of each flat strip catching light like a plank
    dt = top_cards.modifiers.new("n", "DATA_TRANSFER")
    dt.object = top_hair or base
    dt.use_loop_data = True
    dt.data_types_loops = {"CUSTOM_NORMAL"}
    dt.loop_mapping = "POLYINTERP_NEAREST"
    bpy.context.view_layer.objects.active = top_cards
    bpy.ops.object.modifier_apply(modifier=dt.name)
    if HERO:
        top_cards = join("Head_HairCards", [top_cards] + hairline_wisps(top_roots, hair_edge, top_flow, h0, H, cy))
        bind(top_cards)
        # the shell's edge would show as a step along the hairline: keep it back from there
        back = 0.02 if HAIR_STYLE == "crop" else 0.012  # further on a crop, whose thin edge shows the skin
        drop_faces(base, lambda c: ek.find(c)[2] < back)
    if HAIR_STYLE == "ponytail":  # cloth_bones.py hangs the tail on its own swinging bones
        top_cards["hair_tail"] = [tie.x, tie.y, tie.z, HAIR_TAIL]
    # a band wrapped round the gathered hair at the tie, along the tail's direction
    tied = HAIR_STYLE in ("tied", "ponytail")
    knot = None
    if tied:
        knot = cyl(0.0105, 0.016, tie + Vector((0, 0.002, -0.01)), M["hair"], rot=(0.25, 0, 0),
                   verts=10)
        knot.name = "Head_HairTie"
        g = knot.vertex_groups.new(name="Head")
        g.add(list(range(len(knot.data.vertices))), 1.0, "REPLACE")
        bind(knot)
        knot["onbody"] = 1
    # the roots above are taken; now keep only the shell's outer layer. The snug fit presses both layers
    # together, where they flicker against each other as soon as a hood hides the hair over them
    bm = bmesh.new()
    bm.from_mesh(base.data)
    bm.normal_update()
    mid = Vector((0, cy, h0.z + 0.4 * H))
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.dot(f.calc_center_median() - mid) <= 0],
                     context="FACES")
    bm.to_mesh(base.data)
    bm.free()
    if HERO:  # lay the shell close to the skin, under the cards: it stood as high as a crop's roots
        for v in base.data.vertices:
            loc, n2, _, _ = skin_tree.find_nearest(v.co)
            if loc is not None:
                v.co = loc + n2 * 0.002
    if not BEARD:  # clean-shaven (M, 20 Dec: "remove the beard entirely"); beard code kept below
        top_cards.name = "Head_HairCards"
        top_cards.data.name = "Head_HairCards"
        return [o for o in (base, top_hair, top_cards, knot) if o]
    # beard: jaw, chin, cheeks and the throat under the jaw; lips and nose left clear
    jaw = ARM.data.bones.get("Jaw")
    mouth_z = (jaw.head_local.z if jaw else h0.z - 0.06) + 0.048
    front_y = cy - 0.02
    roots, beard_edge = [], []

    def cheek_line(x):  # smooth upper boundary of the beard: low at the moustache, rising to the ear
        return mouth_z + 0.012 + 0.025 * min(1.0, max(0.0, (abs(x) - 0.03) / 0.04)) ** 2

    def upper_lip(c):  # no moustache (M, 20 Dec: it blended into the nose): nothing above the mouth
        return abs(c.x) < 0.052 and c.z > mouth_z - 0.004

    for v in BODY.data.vertices:
        c = v.co
        if c.y > cy + 0.02 or c.z < h0.z - 0.13 or c.z > mouth_z + 0.07:
            continue
        lip = (c.x / 0.036) ** 2 + ((c.z - (mouth_z - 0.009)) / 0.016) ** 2 < 1 and c.y < cy - 0.09  # lower lip clear
        out = (c.y > front_y or c.z < h0.z - 0.1 or c.z > cheek_line(c.x) or lip or upper_lip(c)
               or (abs(c.x) > 0.075 and c.z < mouth_z - 0.03 + 0.4 * (abs(c.x) - 0.075)))  # neck sides
        if out:
            beard_edge.append(c.copy())
        elif c.z > cheek_line(c.x) - 0.008 and abs(c.x) > 0.035:
            # top band: roots slide up onto the cheek line so the card tops form one even edge
            roots.append((Vector((c.x, c.y, cheek_line(c.x) - 0.005)), v.normal.copy()))
        else:
            roots.append((c.copy(), v.normal.copy()))
    chin_z = mouth_z - 0.04

    stash = {"m": False}

    def is_moustache(p):  # upper lip, between the nostrils and the mouth corners
        return p.z > mouth_z and abs(p.x) < 0.045

    def beard_flow(p, nrm, d, i, rng):  # hangs down and a little forward; moustache sweeps out
        if i == 0:
            stash["m"] = is_moustache(p)
        if stash["m"]:
            # moustache: centre hairs fall onto the lip, outer ones sweep out and down past the
            # corners of the mouth into the beard (one combed mass, the mouth line stays clear)
            side = min(1.0, abs(p.x) / 0.032)
            out_ = math.copysign(0.2 + 0.75 * side, p.x or 1) * (1.0 if i < 3 else 0.5)
            w_ = 0.7 if i == 0 else 0.45  # once combed, a moustache hair keeps its line (no frizz)
            return (Vector((out_, -0.3, -1.0)).normalized() * w_ + d * (1 - w_)).normalized()
        # hangs down, curling in under the chin toward the throat at the ends
        # below the chin the sides gather in toward the middle: the beard narrows to a rounded tip
        gather = -p.x * 4.0 * min(1.0, max(0.0, (chin_z + 0.01 - p.z) / 0.04))
        return (Vector((gather + rng.uniform(-0.03, 0.03), -0.35 + 0.12 * i, -1)) * 0.6 + d * 0.4).normalized()

    def beard_len(p, rng):  # trimmed: every lock ends on one rounded line below the chin
        if is_moustache(p):
            side = min(1.0, abs(p.x) / 0.032)
            centre = max(0.006, (p.z - (mouth_z + 0.005)) * 1.0)  # stops at the edge of the upper lip
            k = side * side * (3 - 2 * side)
            return (centre * (1 - k) + 0.035 * k) * rng.uniform(0.92, 1.05)
        # rounded in front, and from the side the beard hangs lowest at the front, rising to the throat
        # long Norse beard (M, 20 Dec): down to the top of the chest, rounded, shortest at the throat
        bottom = chin_z - 0.1 + 12.0 * p.x * p.x + 0.5 * max(0.0, p.y - (cy - 0.07))
        return max(0.012, min(0.16, (p.z - bottom) * 1.05 + 0.01)) * rng.uniform(0.95, 1.05)

    beard, beard_cards = locks("Head_Beard", roots, beard_flow, count=2000, length=beard_len,
                               width=(0.007, 0.012), segs=6, lift=0.003, seed=9, taper=0.5, kink=0.04, tip=1.5,
                               mass=(1.0, 5000), card=(M["haircards"], 4), edge=(beard_edge, 0.03),
                               conform=0.0012, root=0.6,
                               inside=lambda q: not upper_lip(q) and (abs(q.x) < 0.035 or q.z < cheek_line(q.x) - 0.001),
                               clump=0.45, clump_n=90)
    beard = join("Head_Beard", [beard, braids([beard, beard_cards], chin_z)])
    # outline layer: short, thin, dense hairs lying flat along the cheek line, combed down and back
    # along the jaw, so the beard's top edge is a soft fringe on the skin instead of card ends
    rim = []
    for v in BODY.data.vertices:
        c = v.co
        if c.y > cy + 0.02 or abs(c.x) < 0.032 or c.y > front_y:
            continue
        cl = cheek_line(c.x)
        if cl - 0.012 < c.z < cl - 0.0005 and not upper_lip(c):
            rim.append((c.copy(), v.normal.copy()))

    def rim_flow(p, nrm, d, i, rng):
        return Vector((math.copysign(0.12, p.x), 0.3, -1)).normalized()

    rim_cards, = locks("Head_BeardRim", rim, rim_flow, count=500, length=(0.007, 0.013),
                       width=(0.0016, 0.0028), segs=3, lift=0.0007, seed=31, taper=0.6, kink=0.03, tip=1.2,
                       card=(M["haircards"], 4), hug=True,
                       inside=lambda q: q.z < cheek_line(q.x) - 0.0005 and not upper_lip(q))
    cards = join("Head_HairCards", [top_cards, beard_cards, rim_cards, eyebrows()])
    bind(cards)
    # no stubble shell: its cut edge showed as dark tabs along the cheek line; stubble is painted
    # into the skin (build_body_mh.paint_skin) and the beard volume fills gaps under the cards
    return [base, top_hair, beard, cards]


def spread_roots(scalp, roots, middle, count=9000):
    """Hair roots spread evenly by area over the outside of the scalp shell, within the area ROOTS cover."""
    from mathutils.kdtree import KDTree

    rng = random.Random(17)
    kd = KDTree(len(roots))
    for k, (p, _n) in enumerate(roots):
        kd.insert(p, k)
    kd.balance()
    scalp.data.calc_loop_triangles()
    vs = scalp.data.vertices
    tri = [[vs[i] for i in t.vertices] for t in scalp.data.loop_triangles
           if t.normal.dot(t.center - middle) > 0 and kd.find(t.center)[2] < 0.012]
    area = [(b.co - a.co).cross(c.co - a.co).length for a, b, c in tri]
    out = []
    for a, b, c in rng.choices(tri, area, k=count):
        u, v = sorted((rng.random(), rng.random()))
        w = (u, v - u, 1 - v)
        out.append((a.co * w[0] + b.co * w[1] + c.co * w[2],
                    (a.normal * w[0] + b.normal * w[1] + c.normal * w[2]).normalized()))
    return out


def thin_hairline(roots, hair_edge):
    """Fewer and fewer roots toward the hairline of a crop, with an uneven edge: at full density up to the
    last row, short hair ends in a hard saw-tooth line, like a cap. The painted hairline shows between them."""
    from mathutils import noise
    from mathutils.kdtree import KDTree

    rng = random.Random(29)
    kd = KDTree(len(hair_edge))
    for k, q in enumerate(hair_edge):
        kd.insert(q, k)
    kd.balance()
    out = []
    for p, n in roots:
        depth = kd.find(p)[2] - 0.011 + 0.004 * noise.noise(p * 90.0)
        if rng.random() < min(1.0, max(0.0, depth / 0.014)) + 0.06:
            out.append((p, n))
    return out


def hairline_wisps(roots, hair_edge, flow, h0, H, cy):
    """Fine short hairs along the front hairline and temples, so hero hair grows out of the skin thin
    and uneven instead of starting as a row of full locks; plus, for long styles ("tendrils" in the hero
    file), a few loose strands that have slipped out at the temples. Returns card objects."""
    from mathutils.kdtree import KDTree

    kd = KDTree(len(hair_edge))
    for k, q in enumerate(hair_edge):
        kd.insert(q, k)
    kd.balance()
    front = [(p, n) for p, n in roots if p.y < cy + 0.01 and kd.find(p)[2] < 0.013]
    crop = HAIR_STYLE == "crop"
    if crop:  # a wider, sparser fringe than long hair needs
        front = [(p, n) for p, n in roots if p.y < cy + 0.03 and kd.find(p)[2] < 0.02]
    out = list(locks("Head_Wisps", front, flow, count=2000 if crop else 900,
                     length=(0.008, 0.014) if crop else (0.035, 0.07),
                     width=(0.0008, 0.0016) if crop else (0.0014, 0.003), segs=2 if crop else 3,
                     lift=0.0016, seed=21, taper=0.5, kink=0.04, tip=1.3,
                     card=(M["haircards"], 4), root=0.4, hug=True))
    n = int(HERO.get("tendrils", 0) / 14)
    if n and not crop:
        temple = [(p, n_) for p, n_ in front if abs(p.x) > 0.052 and p.y < cy - 0.03 and p.z < h0.z + 0.62 * H]

        def fall(p, nrm, d, i, rng):  # down in front of the ear, with a slack curve
            return Vector((math.copysign(0.05, p.x), 0.16 + 0.22 * math.sin(i * 1.1), -1)).normalized()

        out += list(locks("Head_Tendrils", temple, fall, count=n, length=(0.06, 0.12), width=(0.0011, 0.002),
                          segs=8, lift=0.003, seed=5, taper=0.6, kink=0.05, tip=1.2, card=(M["haircards"], 4),
                          root=0.5, hug=True))
    return out


def braids(over, chin_z):
    """Two three-strand plaits hanging from the front of the beard below the chin, each ending in a
    leather tie and a short loose tuft (original Norse look; M asked for a Thor-like beard, 20 Dec).
    Built on top of the beard (volume and cards, OVER), then hanging free below it."""
    from mathutils.bvhtree import BVHTree

    dg = bpy.context.evaluated_depsgraph_get()
    vols = [BVHTree.FromObject(o, dg) for o in over]
    bm = bmesh.new()
    sides, n, length, rad = 6, 32, 0.13, 0.0058

    def front(x, z):  # frontmost hit on the beard (volume or cards) from the front, or None below it
        hits = [h[0] for h in (v.ray_cast(Vector((x, -0.5, z)), Vector((0, 1, 0))) for v in vols) if h[0]]
        return min(hits, key=lambda h: h.y) if hits else None

    def tube(pts, r0, r1):
        rings = []
        for i, c in enumerate(pts):
            tg = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            sd = tg.cross(Vector((0, 1, 0))).normalized()
            up = sd.cross(tg).normalized()
            r = r0 + (r1 - r0) * i / (len(pts) - 1)
            rings.append([bm.verts.new(c + (sd * math.cos(a) + up * math.sin(a)) * r)
                          for a in (2 * math.pi * k / sides for k in range(sides))])
        for a, b in zip(rings, rings[1:]):
            for k in range(sides):
                bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
        bmesh.ops.contextual_create(bm, geom=rings[-1])

    for sg in (1, -1):
        x0, z0 = 0.022 * sg, chin_z - 0.02
        top = front(x0, z0)
        if top is None:
            continue
        centre, y_off = [], top.y - rad * 0.6
        for i in range(n + 1):
            t = i / n
            z = z0 - length * t
            hit = front(x0 + 0.004 * sg * t, z)
            y = min(y_off, hit.y - rad * 0.6) if hit else y_off
            y_off = y  # never tucks back into the beard once it hangs free
            centre.append(Vector((x0 + 0.004 * sg * t, y - 0.01 * t * t, z)))
        rb = rad * 0.55  # three strands crossing over: phase-shifted helix around the centre line
        for k in range(3):
            pts = []
            for i, c in enumerate(centre):
                a = i / n * 2 * math.pi * 5.5 + k * 2 * math.pi / 3
                tw = 1.0 - 0.35 * (i / n)
                pts.append(c + Vector((math.cos(a) * rb * tw, math.sin(a) * rb * 0.8 * tw, 0)))
            tube(pts, rad * 0.62, rad * 0.45)
        tie = centre[-1]
        tube([tie + Vector((0, 0, 0.005)), tie - Vector((0, 0, 0.005))], rad * 1.05, rad * 1.05)  # leather tie
        for k in range(7):  # loose tuft below the tie
            a = k / 7 * 2 * math.pi
            o = Vector((math.cos(a), math.sin(a) * 0.7, 0)) * rad * 0.5
            tube([tie + o, tie + o * 1.6 - Vector((0, 0, 0.012)), tie + o * 2.0 - Vector((0, 0, 0.022))],
                 rad * 0.3, rad * 0.06)
    me = bpy.data.meshes.new("Head_Braids")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Head_Braids", me)
    link(ob)
    if "braid" not in M:  # warm mid-brown: near-black albedo turned navy under the painterly shadow tint
        M["braid"] = mat("HairBraid", (0.17, 0.085, 0.03), 0.8, 0.0, ("quilt", 420, 0.6))
    finish(ob, M["braid"])
    g = ob.vertex_groups.new(name="Head")
    g.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    bind(ob)
    ob["onbody"] = 1
    return ob


def eyebrows():
    """Eyebrows as short hair cards (same strand material as the hair), growing from the brow ridge,
    sweeping outward and a little up. Lashes are painted as a dark lid line in the skin instead:
    cards that small floated off the lid and read as specks."""
    from mathutils.kdtree import KDTree

    out = []
    for kind in ("brow",):
        roots = []
        for side in ("Left", "Right"):
            e = Vector(ARM.data.bones[side + "Eye"].head_local)
            sg = 1 if e.x > 0 else -1
            for v in BODY.data.vertices:
                c, n = v.co, v.normal
                if n.y > -0.35 or c.y > e.y + 0.012:
                    continue
                dx = (c.x - e.x) * sg
                nick = sg < 0 and abs(dx - 0.008) < 0.0014  # healed nick through the outer right brow
                if kind == "brow" and -0.017 < dx < 0.026 and e.z + 0.016 < c.z < e.z + 0.0235 - 0.15 * max(dx, 0) \
                        and not nick:
                    roots.append((c.copy(), n.copy()))
                if kind == "lash" and -0.011 < dx < 0.012 and e.z + 0.002 < c.z < e.z + 0.0055 and c.y < e.y - 0.009:
                    roots.append((c.copy(), n.copy()))

        if kind == "brow":
            eyes = {1: 0.0, -1: 0.0}
            for side in ("Left", "Right"):
                ex = ARM.data.bones[side + "Eye"].head_local.x
                eyes[1 if ex > 0 else -1] = ex
            rk = KDTree(len(roots))
            for k, (q0, _n) in enumerate(roots):
                rk.insert(q0, k)
            rk.balance()
            brow_edge = [v.co.copy() for v in BODY.data.vertices
                         if abs(v.co.z - roots[0][0].z) < 0.03 and v.normal.y < -0.3 and 0.003 < rk.find(v.co)[2] < 0.01]

            def flow(p, nrm, d, i, rng):  # inner hairs stand up and out, the rest comb out along the
                sg = 1 if p.x > 0 else -1  # brow, and the tail turns slightly down
                dx = (p.x - eyes[sg]) * sg
                t = min(1.0, max(0.0, (dx + 0.017) / 0.043))  # 0 inner end .. 1 tail
                up = 0.9 * (1 - t) ** 2 + 0.25 - 0.4 * t * t
                return Vector((sg, 0.0, up)).normalized()

            def blen(p, rng):  # longer in the head of the brow, short at the tail
                sg = 1 if p.x > 0 else -1
                t = min(1.0, max(0.0, ((p.x - eyes[sg]) * sg + 0.017) / 0.043))
                return (0.0095 - 0.004 * t) * rng.uniform(0.85, 1.1)
            def keep_gap(q):  # scattered roots must not fill the nick
                sg = 1 if q.x > 0 else -1
                return not (sg < 0 and abs((q.x - eyes[sg]) * sg - 0.008) < 0.0014)
            c = locks("Head_Brows", roots, flow, count=820, length=blen, width=(0.0009, 0.0015), segs=3,
                      inside=keep_gap, lift=0.0003, seed=21, taper=0.45, kink=0.02, tip=1.4, card=(M["haircards"], 4), hug=True,
                      root=0.6, edge=(brow_edge, 0.006))
        else:
            def flow(p, nrm, d, i, rng):  # lashes curl out from the lid, then up
                return Vector((0.15 if p.x > 0 else -0.15, -1.0, 0.25 + 0.35 * i)).normalized()
            c = locks("Head_Lashes", roots, flow, count=140, length=(0.003, 0.005), width=(0.001, 0.0016), segs=2,
                      lift=0.0005, seed=22, taper=0.6, kink=0.02, tip=1.0, card=(M["haircards"], 4))
        out.append(c[0])
    return out[0]


def locks(name, roots, flow, count, length, width, segs=6, lift=0.006, seed=7, taper=0.85, flat=0.4,
          kink=0.18, tip=1.0, mass=None, card=None, edge=None, conform=0.0, hug=False, root=0.25,
          inside=None, clump=0.0, clump_n=60, mass_stop=None, uv0=0.0, column=None):
    """Hair locks: tapered, flattened three-sided tubes grown from ROOTS (point, normal), each step
    steered by FLOW(p, n, d, i, rng) and kept just off the skin. LENGTH is a (min, max) range or a
    function (p, rng). Rigid on the Head bone.
    FLAT squashes the cross-section into a ribbon (1 = round); the ribbon's up axis is carried along
    the lock (no twisting where it leaves the skin). KINK is the wobble per step, mostly from a smooth
    field over the head so neighbouring locks bend together. TIP > 1 keeps the lock full for longer.
    MASS = (scale, tris): a solid hair volume under the locks, grown from the same paths (fat tubes,
    voxel-merged, decimated to TRIS), so the locks read as the surface of a head of hair rather than
    separate strings with gaps between them.
    CARD = (material, columns): grow textured hair cards instead of tubes (a flat strip per lock,
    lying along the skin at a random height in LIFT..2.5*LIFT so cards stack in layers, UVs on one
    random column of the strand texture). Returns (volume, cards) then; the volume needs MASS.
    EDGE = (outside points, width): locks within WIDTH of the nearest outside point get thinner and
    shorter, so the outline of a beard or hairline fades out smoothly instead of ending in clumps.
    CONFORM = gap in m: after the volume is built, card points that sit inside it are pushed out onto
    its surface (gap plus a per-card layer offset), so a thick volume (a full beard) carries the cards
    on its outside like real hair lying on a beard, instead of hiding them.
    HUG keeps every point within about twice its gap of the skin (short hairs on a curved surface,
    such as brows, follow the curve instead of leaving it on a tangent). ROOT is the card width at
    the root as a share of the full width (narrow roots soften a hairline; wider ones avoid a
    sawtooth along a beard's cheek line). INSIDE(q) -> bool rejects scattered roots outside a line.
    UV0 starts the cards within EDGE that far down the strand texture: its roots fade in over the first
    tenth, which on a half-metre card would leave 5 cm of bare scalp behind the hairline. Cards further in
    keep most of the fade, or each one starts with a square end on top of the others.
    COLUMN(p, rng) picks each card's column of the strand texture (random by default).
    MASS_STOP(q) -> bool ends the volume at the first point past which it is true, so loose hair (a
    hanging tail) is cards only and no solid slab shows between the strands."""
    from mathutils.bvhtree import BVHTree

    rng = random.Random(seed)
    dg = bpy.context.evaluated_depsgraph_get()
    skin = BVHTree.FromObject(BODY, dg)
    roots = list(roots)
    rng.shuffle(roots)
    base_roots = list(roots)
    kd = None
    if edge and edge[0]:
        from mathutils.kdtree import KDTree

        kd = KDTree(len(edge[0]))
        for k, q0 in enumerate(edge[0]):
            kd.insert(q0, k)
        kd.balance()
        kr = KDTree(len(base_roots))
        for k, (q0, _n) in enumerate(base_roots):
            kr.insert(q0, k)
        kr.balance()
    tries = 0
    while len(roots) < count and base_roots and tries < count * 4:  # more locks than root points: scatter
        tries += 1
        p, nrm = base_roots[tries % len(base_roots)]
        t = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.006
        q = p + t - nrm * t.dot(nrm)
        if (kd is not None and kd.find(q)[2] < kr.find(q)[2]) or (inside and not inside(q)):
            continue  # jittered across the boundary: keep the outline clean
        roots.append((q, nrm))
    bm = bmesh.new()
    mb = bmesh.new() if mass else None
    sides = 3

    def field(q, i):  # smooth wobble shared by neighbouring locks (waves through the hair)
        f = 38.0
        return Vector((math.sin(q.y * f + q.z * 21 + i * 0.7), math.sin(q.z * f + q.x * 27 + 1.3),
                       math.sin(q.x * f + q.y * 23 + i * 0.5 + 2.1)))

    def tube(b, pts, ups, w, n_sides, fl, shrink):
        rings, up = [], ups[0]
        for i, c in enumerate(pts):
            tg = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            up = (up - tg * up.dot(tg))  # parallel transport: no flips away from the skin
            up = up.normalized() if up.length > 1e-6 else ups[i]
            sd = tg.cross(up).normalized()
            r = w * (1 - taper * (i / segs) ** tip) * shrink * min(1.0, 0.25 + 2.5 * i / segs)  # thin roots
            rings.append([b.verts.new(c + sd * math.cos(a) * r + up * math.sin(a) * r * fl)
                          for a in (2 * math.pi * k / n_sides for k in range(n_sides))])
        for a, c in zip(rings, rings[1:]):
            for k in range(n_sides):
                b.faces.new((a[k], a[(k + 1) % n_sides], c[(k + 1) % n_sides], c[k]))

    uvs = []

    def strip(pts, ups, w, colm, start, thin):  # flat textured card, up axis carried along like the tubes
        up, prev = ups[0], None
        for i, c in enumerate(pts):
            tg = (pts[min(i + 1, segs)] - pts[max(i - 1, 0)]).normalized()
            up = (up - tg * up.dot(tg))
            up = up.normalized() if up.length > 1e-6 else ups[i]
            sd = tg.cross(up).normalized()
            r = w * (1 - taper * (i / segs) ** tip)
            r *= min(1.0, thin + (2.5 if thin == root else 1.6) * i / segs)  # narrow at the root: soft hairline, no card edges
            ring = (bm.verts.new(c - sd * r), bm.verts.new(c + sd * r))
            if prev:
                bm.faces.new((prev[0], prev[1], ring[1], ring[0]))
                u0, u1 = colm / card[1], (colm + 1) / card[1]
                v0, v1 = (1 - start - (1 - start) * k / segs for k in (i - 1, i))
                uvs.append(((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
            prev = ring

    paths = []
    for p, nrm in roots[:count]:
        if nrm.length < 0.5:
            continue
        fade = 1.0
        if kd is not None:
            t_ = min(1.0, kd.find(p)[2] / edge[1])
            fade = t_ * t_ * (3 - 2 * t_)
        if card:  # stacked in layers; thinner stacks where the hair starts (hairline, cheek line)
            lift_i = lift * rng.uniform(1.0, 2.0)
        L = length(p, rng) if callable(length) else rng.uniform(*length)
        w = width(p, rng) if callable(width) else rng.uniform(*width)
        L *= 0.3 + 0.7 * fade
        w *= 0.3 + 0.7 * fade
        d = flow(p, nrm, Vector((0, 0.3, -1)).normalized(), 0, rng)
        d = (d - nrm * d.dot(nrm) * 0.7).normalized()
        lf = lift_i if card else lift
        q = p + nrm * lf
        pts, ups = [], []
        for i in range(segs + 1):
            loc, n2, _, _ = skin.find_nearest(q)
            if n2 is None:
                n2 = nrm
            gap = lf + 0.003 * i / segs
            if loc is not None and ((q - loc).dot(n2) < gap or (hug and (q - loc).length > gap * 2)):
                q = loc + n2 * gap
            pts.append(q.copy())
            ups.append(n2.copy())
            jit = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * kink * 0.35
            jit += field(q, i) * kink * 0.65
            d = (flow(q, n2, d, i + 1, rng) * 0.75 + d * 0.25 + jit).normalized()
            q = q + d * (L / segs)
        col = 0 if not card else column(p, rng) if column else rng.randrange(card[1])
        paths.append((pts, ups, w, fade, col))
    if clump > 0 and len(paths) > clump_n:
        # clumps: each lock bends toward the nearest of a few guide locks, more toward the tip, so the
        # hair gathers into coherent locks instead of separate strips
        from mathutils.kdtree import KDTree

        gi = list(range(0, len(paths), max(1, len(paths) // clump_n)))
        gk = KDTree(len(gi))
        for k, j in enumerate(gi):
            gk.insert(paths[j][0][0], k)
        gk.balance()
        for pts, ups, w, fade, col in paths:
            g = paths[gi[gk.find(pts[0])[1]]][0]
            off = pts[0] - g[0]
            for i in range(1, segs + 1):
                t = i / segs
                tgt = g[min(i, len(g) - 1)] + off * (1 - 0.6 * t)
                pts[i] = pts[i].lerp(tgt, clump * t ** 0.8)
                loc, n2, _, _ = skin.find_nearest(pts[i])
                if loc is not None and (pts[i] - loc).dot(n2) < lift:
                    pts[i] = loc + n2 * lift
    for pts, ups, w, fade, col in paths:
        if card:
            edge_card = uv0 and fade < 1  # long hair: one fine strand at the hairline, a full lock over the crown
            strip(pts, ups, w, col, uv0 if edge_card else uv0 * 0.25, 0.1 if edge_card else root)
        else:
            tube(bm, pts, ups, w, sides, flat, 1.0)
        if mb is not None:  # the volume follows the lock but stops short of its tip
            sunk = [c - u * w * 0.6 for c, u in zip(pts, ups)]  # sits under the locks, toward the skin
            n_m = len(pts)
            if mass_stop:  # keep one point past the stop so the volume's end tucks under the cards
                n_m = next((i + 1 for i in range(2, len(pts)) if mass_stop(pts[i])), n_m)
            # near the outline the volume thins and sinks so its edge hides under the cards
            tube(mb, ([pts[0] - ups[0] * lift * (2 - fade)] + sunk[1:])[:n_m], ups[:n_m], w, 6, 0.7,
                 mass[0] * (0.12 + 0.88 * fade ** 1.5))
    me = bpy.data.meshes.new(name + ("Cards" if card else ""))
    if card:
        uvl = bm.loops.layers.uv.new("UVMap")
        for f, uv in zip(bm.faces, uvs):
            for lp, xy in zip(f.loops, uv):
                lp[uvl].uv = xy
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(me.name, me)
    link(ob)
    finish(ob, card[0] if card else M["hair"])
    if card:
        ob["card_segs"] = segs  # each card = 2 * (segs + 1) verts in order (mock-up strand renders read it)
        cards, ob = ob, None
    if mb is not None:
        mm = bpy.data.meshes.new(name + "_mass")
        mb.to_mesh(mm)
        mb.free()
        mo = bpy.data.objects.new(name + "_mass", mm)
        link(mo)
        rm = mo.modifiers.new("r", "REMESH")
        rm.mode = "VOXEL"
        rm.voxel_size = 0.004
        sm = mo.modifiers.new("s", "SMOOTH")
        sm.factor, sm.iterations = 1.0, 16
        apply_all(mo)
        dec = mo.modifiers.new("d", "DECIMATE")
        dec.ratio = min(1.0, mass[1] / max(1, sum(len(f.vertices) - 2 for f in mm.polygons)))
        apply_all(mo)
        if kd is not None:  # the volume thins to nothing toward the outline: no wall, no ragged rim
            for v in mo.data.vertices:
                loc, n2, _, _ = skin.find_nearest(v.co)
                if loc is None:
                    continue
                t_ = min(1.0, kd.find(loc)[2] / edge[1])
                f = t_ * t_ * (3 - 2 * t_)
                h = (v.co - loc).dot(n2)
                if h > 0:
                    v.co = v.co - n2 * h * (1 - max(f, 0.08))
        if card and conform > 0:
            # lift whole rings (both card edges together, smoothed along the card) so a card lies on
            # the volume as one flat strip; pushing single vertices crumpled the cards into flakes
            vol = BVHTree.FromObject(mo, bpy.context.evaluated_depsgraph_get())
            vs, nr = cards.data.vertices, segs + 1
            for k in range(len(vs) // (2 * nr)):
                g = conform * (1.0 + 2.5 * (k * 0.618034 % 1.0))  # layered: cards stack
                ids = [(2 * (k * nr + i), 2 * (k * nr + i) + 1) for i in range(nr)]
                offs, nrms = [], []
                for a, b in ids:
                    c = (vs[a].co + vs[b].co) * 0.5
                    loc, nv, _, _ = vol.find_nearest(c)
                    if loc is None or nv.z > 0.3:  # not over the upper rim (stood cards up into spikes)
                        offs.append(0.0)
                        nrms.append(Vector((0, 0, 0)))
                    else:
                        offs.append(max(0.0, g - (c - loc).dot(nv)))
                        nrms.append(nv)
                for _ in range(2):
                    offs = [max(offs[i], (offs[max(i - 1, 0)] + offs[i] + offs[min(i + 1, nr - 1)]) / 3)
                            for i in range(nr)]
                for i, (a, b) in enumerate(ids):
                    nv = nrms[i] if nrms[i].length > 0.5 else next((q for q in nrms if q.length > 0.5), None)
                    if nv is not None and offs[i] > 0:
                        vs[a].co += nv * offs[i]
                        vs[b].co += nv * offs[i]
        finish(mo, M["hair"])
        ob = join(name, [ob, mo]) if ob else mo
        ob.name = name
    out = [o for o in (ob, cards if card else None) if o]
    for o in out:
        g = o.vertex_groups.new(name="Head")
        g.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
        bind(o)
        o["onbody"] = 1
    return tuple(out) if card else ob


# ---------------------------------------------------------------- Mage
def kit_mage():
    """Mage kit, Solasi look: long pale robe, deep cowl, dark wraps with glyphs, staff."""
    P = []
    # dark hose under the robe: a wide lunge parts the kick pleat, and bare legs must not show
    P.append(shell("Legs_Hose", LEGS, leg_cut(0.26), 0.004, 0.003, M["wrap"], relax=6))
    robe = shell("Chest_Robe", TORSO_ALL, arm_cut(0.85) + [((0, 0, 1.6), (0, 0, 1), ALL),
                 ((0, 0, 0.96), (0, 0, -1), ALL)], 0.014, 0.006, M["robe"], relax=30)
    P.append(robe)
    skirt = lathe("Chest_RobeSkirt", [(1.0, 0.205), (0.8, 0.25), (0.5, 0.3), (0.25, 0.33), (0.07, 0.35)],
                  seg=72, sy=0.82, folds=0.014)
    drop_faces(skirt, lambda c: c.y < -0.2 and abs(c.x) < 0.02 and c.z < 0.28)  # short kick pleat at the hem
    fray(skirt, 0.045)
    thicken(skirt, 0.006)
    finish(skirt, M["robe"])
    rig_by_transfer(skirt)
    P.append(skirt)
    # bell sleeves over the forearms
    for side, sx in ((1, "Left"), (-1, "Right")):
        sh, el, wr, ha = arm_pts(side)
        d = (wr - el).normalized()
        sl = lathe("Chest_Sleeve" + sx, [(0.0, 0.055), (-0.12, 0.07), (-0.2, 0.09)], seg=24)
        fray(sl, 0.03)
        thicken(sl, 0.005)
        sl.data.transform(Matrix.Translation(el + d * 0.08) @ d.to_track_quat("-Z", "Y").to_matrix().to_4x4())
        finish(sl, M["robe"])
        rig_by_transfer(sl)
        sl["onbody"] = 1
        P.append(sl)
    wraps = shell("Hands_Wraps", {"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"},
                  arm_cut(0.7, keep_outer=True), 0.007, 0.004, M["wrap"], relax=4)
    P.append(wraps)
    for side in (1, -1):  # glowing knotwork bands on the wraps (Solasi glyph-scars)
        sh, el, wr, ha = arm_pts(side)
        d = (wr - el).normalized()
        for t in (0.78, 0.86):
            p = el.lerp(wr, t)
            bpy.ops.mesh.primitive_torus_add(major_radius=0.036 - 0.006 * (t - 0.78) * 10, minor_radius=0.0028,
                                             major_segments=32, minor_segments=6, location=p)
            g = bpy.context.object
            g.rotation_mode = "QUATERNION"
            g.rotation_quaternion = d.to_track_quat("Z", "Y")
            g.name = "Hands_Glyph"
            bpy.ops.object.transform_apply(rotation=True)
            finish(g, M["glyph"])
            rig_by_transfer(g)
            g["onbody"] = 1
            P.append(g)
    P.append(shell("Feet_SoftBoots", FEET, leg_cut(0.3, keep_lower=True), 0.01, 0.01, M["wrap"], relax=14, fill=0.008))
    # deep cowl and short shoulder cape
    cowl = lathe("Head_Cowl", [(1.97, 0.001), (1.94, 0.07), (1.89, 0.12), (1.82, 0.145), (1.74, 0.15),
                               (1.67, 0.15), (1.6, 0.17), (1.53, 0.24), (1.45, 0.3), (1.36, 0.31)],
                 seg=56, sy=1.05, center=(0, 0.02))
    drop_faces(cowl, lambda c: c.y < -0.03 and 1.64 < c.z < 1.86 and abs(c.x) < 0.09)
    thicken(cowl, 0.008)
    finish(cowl, M["robe"])
    rig_by_transfer(cowl)
    P.append(cowl)
    # rope sash with hanging tails
    bpy.ops.mesh.primitive_torus_add(major_radius=0.205, minor_radius=0.014, major_segments=48, minor_segments=8,
                                     location=(0, 0.005, 1.01))
    sash = bpy.context.object
    sash.scale = (1.06, 0.84, 1.0)
    bpy.ops.object.transform_apply(scale=True)
    t1 = cyl(0.01, 0.4, (0.06, -0.17, 0.8), M["wrap"], verts=8)
    t2 = cyl(0.01, 0.34, (0.09, -0.16, 0.83), M["wrap"], verts=8)
    finish(sash, M["wrap"])
    sash = join("Belt_RopeSash", [sash, t1, t2])
    rig_by_transfer(sash)
    P.append(sash)
    P += add_ember(robe)
    # staff: 1.85 m blackthorn, open knotwork ring head with a hovering starglass shard
    s = [cyl(0.018, 1.7, (0, 0, 0.85), M["oak"], verts=10)]
    for z, r in ((1.7, 0.026), (1.2, 0.022), (0.02, 0.02)):
        s.append(cyl(r, 0.04, (0, 0, z), M["bronze"], verts=10))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.08, minor_radius=0.012, major_segments=32, minor_segments=8,
                                     location=(0, 0, 1.8), rotation=(math.pi / 2, 0, 0))
    ring = bpy.context.object
    finish(ring, M["bronze"])
    s.append(ring)
    staff = join("MainHand_Staff", s)
    held(staff, "RightHand", 1.15, -1)
    P.append(staff)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.035, location=(0, 0, 1.8))
    shard = bpy.context.object
    shard.name = "MainHand_StaffShard"
    shard.scale = (0.7, 0.7, 1.4)
    finish(shard, M["crystal"], smooth=False)
    held(shard, "RightHand", 1.15, -1)
    P.append(shard)
    return P


def lay_on_body(pieces):
    """Lathed and primitive pieces were drawn in design space: move every point onto this body
    (landmark heights, same ease outside the skin), then take skin weights from this body."""
    for p in pieces:
        if p.get("onbody"):
            continue
        mw = p.matrix_world.copy()
        inv = mw.inverted()
        for v in p.data.vertices:
            v.co = inv @ Vector(FIT.p(tuple(mw @ v.co)))
        p.data.update()
        if p.parent_type != "BONE":
            rig_by_transfer(p)
        print("LAID", p.name)


# ---------------------------------------------------------------- build, save + export
# Gear gets heavier as the hero progresses (M, 19 Dec). The full kits above are tier 2; a starter
# kit ("<class>_starter") is the same build with the heavy pieces left off: worn cloth and leather only.
STARTER_DROP = {
    "warrior": ("Chest_Hauberk", "Head_Bascinet", "Head_Aventail", "Shoulders_", "Hands_Gloves"),
    "ranger": ("Chest_Jerkin", "Hands_Bracers", "Back_Mantle"),
    "mage": ("Head_Cowl", "Belt_"),
}
STARTER_TAKE_IN = {"warrior": {"Belt_": 0.9}}

if __name__ == "__main__":
    CLASS, _, TIER = KIT.partition("_")
    pieces = {"warrior": kit_warrior, "ranger": kit_ranger, "mage": kit_mage, "castaway": kit_castaway}[CLASS]()
    lay_on_body(pieces)
    if TIER == "starter":
        for p in [p for p in pieces if p.name.startswith(STARTER_DROP[CLASS])]:
            pieces.remove(p)
            bpy.data.objects.remove(p)
        # the Warrior's belt was sized over the mail; pull it in to the gambeson
        for prefix, f in STARTER_TAKE_IN.get(CLASS, {}).items():
            group = [p for p in pieces if p.name.startswith(prefix)]
            pts = [p.matrix_world @ v.co for p in group for v in p.data.vertices]
            c = sum(pts, Vector()) / len(pts)
            for p in group:
                m = p.matrix_world.inverted() @ Matrix.Translation(c) @ Matrix.Diagonal((f, f, 1, 1)) \
                    @ Matrix.Translation(-c) @ p.matrix_world
                p.data.transform(m)
                p.data.update()
    for e in [o for o in bpy.data.objects if o.type == "EMPTY" and o.name.endswith("_axes")]:
        bpy.data.objects.remove(e)  # wrinkle texture axes, used only while shaping
    for p in pieces:
        tris = sum(len(f.vertices) - 2 for f in p.data.polygons)
        print("PIECE", p.name, tris)
    total = sum(sum(len(f.vertices) - 2 for f in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("TOTAL_TRIS", total)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, KIT + "_kit.blend"))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_" + KIT + ".glb"), export_format="GLB",
                              use_selection=False, export_skins=True, export_apply=False)
    print("EXPORTED")
