"""Check how the hero's skin deforms under every mocap clip.

Usage (bpy venv):
  python -I deform_check.py -- CLIPS.glb OUT_DIR [--step 2] [--sheet 8]

For each action it samples frames and measures, per joint (shoulders, elbows,
wrists, hips, knees):
  * collapse / bulge of the skin round the joint (deform_math.radius_ratios)
  * body skin poking out through the rags (deform_math.poke_mask)
Writes OUT_DIR/deform_report.json and, with --sheet N, renders the N worst
frames from the game camera (45 deg yaw, 35 deg pitch, ortho) with the bad
vertices painted red into OUT_DIR/deform_sheet.png.
"""

import json
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

_REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(_REPO, "tools", "art"))
import deform_math as dm  # noqa: E402

RIG = "mocap_rig"
BODY = "Body"
GARMENTS = ("Chest_Shirt", "Legs_Breeches", "Feet_Boots")
# name: (point A, joint J, point B) as (bone, "head"|"tail"); weights from bones
JOINTS = {}
for s in ("Left", "Right"):
    JOINTS[s + "Shoulder"] = (
        ((s + "Shoulder", "head"), (s + "UpperArm", "head"), (s + "UpperArm", "tail")),
        (s + "Shoulder", s + "UpperArm", s + "ShoulderHalf", s + "ArmUnrolled", s + "ArmHalfRolled"),
    )
    JOINTS[s + "Elbow"] = (
        ((s + "UpperArm", "head"), (s + "LowerArm", "head"), (s + "LowerArm", "tail")),
        (s + "UpperArm", s + "LowerArm", s + "ElbowHalf", s + "ArmUnrolled", s + "ArmHalfRolled"),
    )
    JOINTS[s + "Wrist"] = (
        ((s + "LowerArm", "head"), (s + "Hand", "head"), (s + "Hand", "tail")),
        (s + "LowerArm", s + "Hand", s + "WristHalf"),
    )
    JOINTS[s + "Hip"] = (
        (("Hips", "head"), (s + "UpperLeg", "head"), (s + "UpperLeg", "tail")),
        ("Hips", s + "UpperLeg"),
    )
    JOINTS[s + "Knee"] = (
        ((s + "UpperLeg", "head"), (s + "LowerLeg", "head"), (s + "LowerLeg", "tail")),
        (s + "UpperLeg", s + "LowerLeg", s + "KneeHalf"),
    )

TWIST_BONES = [s + p for s in ("Left", "Right") for p in dm.TWIST_BUDGET]


def world_coords(obj, dg):
    ev = obj.evaluated_get(dg)
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    m = np.array(ev.matrix_world)
    co = co @ m[:3, :3].T + m[:3, 3]
    bvh = BVHTree.FromPolygons([tuple(v) for v in co], [tuple(p.vertices) for p in me.polygons])
    ev.to_mesh_clear()
    return co, bvh


def joint_points(rig, spec):
    mw = rig.matrix_world
    out = []
    for bone, end in spec:
        pb = rig.pose.bones[bone]
        out.append(np.array(mw @ (pb.head if end == "head" else pb.tail)))
    return out


def group_weights(objs, names):
    out = []
    for obj in objs:
        idx = {obj.vertex_groups[n].index for n in names if n in obj.vertex_groups}
        w = np.zeros(len(obj.data.vertices))
        for v in obj.data.vertices:
            w[v.index] = sum(g.weight for g in v.groups if g.group in idx)
        out.append(w)
    return np.concatenate(out)


def surface(objs, dg):
    """World coords of every visible skinned mesh, stacked in one array."""
    return np.concatenate([world_coords(o, dg)[0] for o in objs])


def cloth_gaps(points, normals, bvhs, reach=0.05):
    """How far each skin point is from cloth, straight outward and straight inward (inf: none within reach)."""
    gaps = []
    for sign in (1.0, -1.0):
        gap = np.full(len(points), np.inf)
        for i, (p, n) in enumerate(zip(points, normals)):
            for bvh in bvhs:
                hit = bvh.ray_cast(Vector(p), Vector(n * sign), reach)
                if hit[0] is not None:
                    gap[i] = min(gap[i], hit[3])
        gaps.append(gap)
    return gaps


def skin_normals(co, faces):
    """Smooth normals of the skin, also across the seams where a glb splits vertices."""
    _, place = np.unique(np.round(co, 6), axis=0, return_inverse=True)
    place = place.ravel()
    n = np.cross(co[faces[:, 1]] - co[faces[:, 0]], co[faces[:, 2]] - co[faces[:, 0]])
    total = np.zeros((place.max() + 1, 3))
    for k in range(3):
        np.add.at(total, place[faces[:, k]], n)
    total /= np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12)
    return total[place]


def set_frame(rig, action, frame):
    rig.animation_data.action = action
    bpy.context.scene.frame_set(int(frame))
    return bpy.context.evaluated_depsgraph_get()


def measure(path, step):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    rig, body = bpy.data.objects[RIG], bpy.data.objects[BODY]
    garments = [bpy.data.objects[g] for g in GARMENTS if g in bpy.data.objects]
    if rig.animation_data is None:
        rig.animation_data_create()
    for t in rig.animation_data.nla_tracks[:]:
        rig.animation_data.nla_tracks.remove(t)
    rig.data.pose_position = "REST"
    dg = bpy.context.evaluated_depsgraph_get()
    surf = [body] + garments
    rest_s = surface(surf, dg)
    rest, _ = world_coords(body, dg)
    rest_g = [world_coords(g, dg)[1] for g in garments]
    body.data.calc_loop_triangles()
    faces = np.array([t.vertices for t in body.data.loop_triangles])
    rest_out, _ = cloth_gaps(rest, skin_normals(rest, faces), rest_g)
    rest_j, masks = {}, {}
    for name, (spec, bones) in JOINTS.items():
        rest_j[name] = joint_points(rig, spec)
        masks[name] = dm.ring_mask(rest_s, *rest_j[name], group_weights(surf, bones))
        if not masks[name].any():  # an empty ring would read as a perfect joint
            raise SystemExit("no skin found round %s: weights on a bone that JOINTS doesn't list?" % name)
    rig.data.pose_position = "POSE"
    covered = rest_out <= 0.025
    report = []
    for act in bpy.data.actions:
        if act.name.startswith("grip_"):
            continue
        f0, f1 = (int(x) for x in act.frame_range)
        for f in range(f0, f1 + 1, step):
            dg = set_frame(rig, act, f)
            posed_s = surface(surf, dg)
            posed = posed_s[: len(rest)]
            row = {"clip": act.name, "frame": f, "joints": {}, "poke": 0, "twist": {}}
            for bone in TWIST_BONES:
                q = rig.pose.bones[bone].matrix_basis.to_quaternion()
                tw = dm.bone_roll(q.w, q.x, q.y, q.z)
                if dm.over_budget(bone, tw) > 0:
                    row["twist"][bone] = round(tw)
            for name, (spec, _) in JOINTS.items():
                m = masks[name]
                r = dm.radius_ratios(rest_s[m], posed_s[m], rest_j[name], joint_points(rig, spec))
                p10, p90 = dm.joint_score(r)
                row["joints"][name] = [round(p10, 3), round(p90, 3), dm.flag(p10, p90)]
            if covered.any():
                bvhs = [world_coords(g, dg)[1] for g in garments]
                sub = np.flatnonzero(covered)
                out, behind = cloth_gaps(posed[sub], skin_normals(posed, faces)[sub], bvhs)
                poke = dm.poke_mask(rest_out[sub], out, behind)
                row["poke"] = int(poke.sum())
                row["poke_idx"] = sub[poke].tolist()
            report.append(row)
    return report, masks, surf


def badness(row):
    worst = min(j[0] for j in row["joints"].values())
    return max(0.0, 0.8 - worst) * 10 + row["poke"] / 20.0


def render_sheet(report, masks, surf, out, count, show=()):
    rig = bpy.data.objects[RIG]
    sizes = [len(o.data.vertices) for o in surf]
    cuts = np.cumsum(sizes)[:-1]
    for o in bpy.data.objects:
        if o.name.startswith(("MainHand_", "OffHand_", "Icosphere")):
            o.hide_render = True
    scn = bpy.context.scene
    scn.render.engine = "BLENDER_WORKBENCH"
    scn.display.shading.color_type = "VERTEX"
    scn.display.shading.light = "STUDIO"
    scn.render.resolution_x = scn.render.resolution_y = 512
    scn.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    world.color = (0.12, 0.14, 0.18)
    scn.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scn.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.4
    scn.camera = cam
    for o in bpy.data.objects:
        if o.type == "MESH" and "deform" not in o.data.color_attributes:
            a = o.data.color_attributes.new("deform", "FLOAT_COLOR", "POINT")
            a.data.foreach_set("color", [0.6, 0.6, 0.62, 1.0] * len(o.data.vertices))
            o.data.color_attributes.active_color = a
    worst = sorted(report, key=badness, reverse=True)
    picked, seen = [], set()
    for want in show:
        clip, frame, joint = want.split(":")
        row = next(r for r in report if r["clip"] == clip and r["frame"] == int(frame))
        picked.append(dict(row, focus=joint))
    for row in worst if not show else []:
        if row["clip"] in seen:
            continue
        seen.add(row["clip"])
        picked.append(row)
        if len(picked) == count:
            break
    tiles = []
    for i, row in enumerate(picked):
        col = np.tile([0.85, 0.72, 0.62, 1.0], (sum(sizes), 1))
        col[sizes[0] :] = [0.45, 0.42, 0.38, 1.0]
        for name, (_, _, verdict) in row["joints"].items():
            if verdict:
                col[masks[name]] = [0.95, 0.55, 0.05, 1.0]
        col[row.get("poke_idx", [])] = [1.0, 0.0, 0.0, 1.0]
        for obj, part in zip(surf, np.split(col, cuts)):
            obj.data.color_attributes["deform"].data.foreach_set("color", part.ravel())
        set_frame(rig, bpy.data.actions[row["clip"]], row["frame"])
        joint = row.get("focus") or min(row["joints"], key=lambda n: row["joints"][n][0])
        centre = Vector(joint_points(rig, JOINTS[joint][0])[1])
        yaw, pitch = np.radians(45), np.radians(35)
        d = Vector((np.sin(yaw) * np.cos(pitch), -np.cos(yaw) * np.cos(pitch), np.sin(pitch)))
        for k, (focus, scale) in enumerate(((rig.matrix_world @ rig.pose.bones["Hips"].head, 2.4), (centre, 0.7))):
            cam.data.ortho_scale = scale
            cam.location = focus + d * 10
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
            tile = os.path.join(out, "tile_%02d_%d.png" % (i, k))
            scn.render.filepath = tile
            bpy.ops.render.render(write_still=True)
            label = "%s f%d" % (row["clip"], row["frame"]) if k == 0 else "%s %.2f" % (joint, row["joints"][joint][0])
            tiles.append((tile, label))
    json.dump(tiles, open(os.path.join(out, "sheet_tiles.json"), "w"))


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :]
    path, out = argv[0], argv[1]
    step = int(argv[argv.index("--step") + 1]) if "--step" in argv else 2
    sheet = int(argv[argv.index("--sheet") + 1]) if "--sheet" in argv else 0
    # --show clip:frame:Joint,... renders exactly those frames (before/after pairs)
    show = argv[argv.index("--show") + 1].split(",") if "--show" in argv else []
    os.makedirs(out, exist_ok=True)
    report, masks, surf = measure(path, step)
    summary = {}
    for name in JOINTS:
        lo = min(report, key=lambda r: r["joints"][name][0])
        hi = max(report, key=lambda r: r["joints"][name][1])
        bad = sum(1 for r in report if r["joints"][name][2])
        summary[name] = {
            "worst_p10": lo["joints"][name][0],
            "at": "%s f%d" % (lo["clip"], lo["frame"]),
            "worst_p90": hi["joints"][name][1],
            "bulge_at": "%s f%d" % (hi["clip"], hi["frame"]),
            "flagged_frames": bad,
        }
    pokes = sorted(report, key=lambda r: -r["poke"])[:10]
    summary["poke_top"] = ["%s f%d: %d" % (r["clip"], r["frame"], r["poke"]) for r in pokes]
    summary["frames"] = len(report)
    twist = {}
    for r in report:
        for bone, tw in r["twist"].items():
            cur = twist.get(bone)
            if cur is None or abs(tw) > abs(cur[0]):
                twist[bone] = (tw, "%s f%d" % (r["clip"], r["frame"]))
    summary["twist_over_budget"] = {
        b: {"worst": t, "at": at, "budget": dm.TWIST_BUDGET[b.replace("Left", "").replace("Right", "")]}
        for b, (t, at) in sorted(twist.items())
    }
    summary["twist_clips"] = sorted({r["clip"] for r in report if r["twist"]})
    frames = [{k: v for k, v in r.items() if k != "poke_idx"} for r in report]
    json.dump({"summary": summary, "frames": frames}, open(os.path.join(out, "deform_report.json"), "w"), indent=1)
    print(json.dumps(summary, indent=1))
    if sheet or show:
        render_sheet(report, masks, surf, out, sheet, show)


if __name__ == "__main__":
    main()
