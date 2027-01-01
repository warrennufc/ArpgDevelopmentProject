"""Build the hero's hit reactions and deaths: flinches, staggers, deaths.

    eval "$(tools/animation/fetch_sources.sh /tmp/mocap)"   # sets UAL1, UAL2, STYLE100
    python tools/animation/hit_reactions.py --body emberfall_soldier_merged.glb

Runs retarget.py for the captures it needs, reads them out of Blender, builds every clip with
hit_recipes.py (plain Python) and writes, into assets/animation/:
- hero_hits.glb: the skeleton and the clips, no body mesh (Godot needs one skinned triangle to
  make a Skeleton3D);
- hero_hits.clips.json: the metadata the game reads.
--blend also keeps a .blend of the clips on the body for review renders.
"""
import argparse
import gzip
import json
import math
import os
import subprocess
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hit_motion as hm  # noqa: E402
import hit_recipes as recipes  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
# Jobs from hero_jobs.json and the frames of each that the recipes use (None = all of them).
CAPTURES = {"idle": (0, 1), "hit_chest": None, "hit_head": None, "hit_stagger": None, "land_crouch": (0, 21),
            "death": (0, 111), "swim_glide": (18, 19), "lay_to_idle": (0, 1)}
SWINGS = {"back_run": "Neutral_BR", "side_run": "Neutral_SR", "forward_run": "Neutral_FR"}
SWING_WINDOW = (300, 3300)
# Art's helper bones that carry the skin of the upper arm (docs/art/character-rig-standard.md)
ARM_HELPERS = {side + part: side + "UpperArm" for side in hm.SIDES
               for part in ("ShoulderHalf", "ArmUnrolled", "ArmHalfRolled")}


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--body", required=True)
    p.add_argument("--tune", help="changes for this body, such as shieldmaiden.json")
    p.add_argument("--jobs", default=os.path.join(HERE, "hero_jobs.json"))
    p.add_argument("--out", default=os.path.join(HERE, "..", "..", "assets", "animation"))
    p.add_argument("--name", default="hero_hits", help="name of the files in --out")
    p.add_argument("--work", default="/tmp/hero_hits")
    p.add_argument("--blend", help="also save the clips on the body here")
    p.add_argument("--save-capture", help="write the recipes' inputs here (.json.gz) for the tests")
    p.add_argument("--reuse", action="store_true", help="use --work's captures instead of retargeting again")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def rounded(v, n=6):
    return [round(x, n) for x in v]


def read_swings():
    """Average foot swings of the 100STYLE runs (Blender only imports the BVH)."""
    out = {}
    for name, clip in SWINGS.items():
        clear()
        path = os.path.expandvars(f"$STYLE100/Neutral/{clip}.bvh")
        bpy.ops.import_anim.bvh(filepath=path, global_scale=0.01, frame_start=1, use_fps_scale=False,
                                rotate_mode="NATIVE", axis_forward="-Z", axis_up="Y", update_scene_fps=False)
        arm = bpy.context.scene.objects[0]
        rows = {}
        a, b = SWING_WINDOW
        tracks = {j: [] for j in ("LeftAnkle", "LeftToe", "RightAnkle", "RightToe")}
        for f in range(a, min(b, int(arm.animation_data.action.frame_range[1]))):
            bpy.context.scene.frame_set(f)
            for j, t in tracks.items():
                t.append(tuple(arm.matrix_world @ arm.pose.bones[j].head))
        for s in hm.SIDES:
            rows[s], count = hm.swing_profile(tracks[s + "Ankle"], tracks[s + "Toe"])
            print(f"  {name} {s}: {count} swings, lift {max(r[1] for r in rows[s]) * 100:.1f} cm")
        out[name] = [rounded((x + y) / 2 for x, y in zip(p, q)) for p, q in zip(rows["Left"], rows["Right"])]
    return out


def read_skeleton(rig):
    bones = []
    for b in rig.data.bones:
        if b.name.startswith(("Skirt", "Cape")):  # cloth: ClothRig moves these in the game
            continue
        m = b.parent.matrix_local.inverted() @ b.matrix_local if b.parent else b.matrix_local
        bones.append((b.name, b.parent.name if b.parent else None, rounded(m.translation), rounded(m.to_quaternion())))
    return bones


def read_clip(rig, name):
    act = bpy.data.actions[name]
    rig.animation_data.action = act
    rig.animation_data.action_slot = act.slots[0]
    keyed = {fc.group.name for layer in act.layers for strip in layer.strips
             for bag in strip.channelbags for fc in bag.fcurves}
    out = []
    first, stop = CAPTURES[name] or (0, int(act.frame_range[1]) + 1)
    for f in range(first, stop):
        bpy.context.scene.frame_set(f)
        pose = {}
        for b in rig.pose.bones:
            q = b.matrix_basis.to_quaternion()
            if b.name in keyed and hm.angle_of(tuple(q)) > 1e-4:
                pose[b.name] = rounded(q, 5)
        out.append({"q": pose, "hips": rounded(rig.pose.bones["Hips"].head)})
    return out


def read_skin(rig, bones):
    """For every bone, the skin's outermost points in 26 directions, in the bone's own frame."""
    names = {b[0] for b in bones}
    cloud = {}
    for ob in rig.children_recursive:
        if ob.type != "MESH" or ob.name.startswith(("Head_Hair", "Chest_ShirtTail")):
            continue
        groups = {g.index: g.name for g in ob.vertex_groups}
        to_rig = rig.matrix_world.inverted() @ ob.matrix_world
        for v in ob.data.vertices:
            if not v.groups:
                continue
            g = max(v.groups, key=lambda x: x.weight)
            name = groups[g.group]
            name = hm.HALF.get(name) or ARM_HELPERS.get(name, name)
            if g.weight >= 0.5 and name in names and not name.startswith("Hair"):  # a tail of hair lies as it falls
                cloud.setdefault(name, []).append(rig.data.bones[name].matrix_local.inverted() @ (to_rig @ v.co))
    dirs = [Vector((x, y, z)).normalized() for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if x or y or z]
    out = {}
    for name, pts in cloud.items():
        pick = {tuple(rounded(max(pts, key=d.dot), 4)) for d in dirs}
        out[name] = sorted(pick)
    return out


def capture(a):
    """Retarget the raw clips and read all inputs of the recipes into one plain dictionary."""
    path = os.path.join(a.work, "capture.json")
    if a.reuse and os.path.exists(path):
        return json.load(open(path))
    os.makedirs(a.work, exist_ok=True)
    raw = os.path.join(a.work, "raw.blend")
    subprocess.run([sys.executable, "-I", os.path.join(HERE, "retarget.py"), "--body", a.body, "--jobs", a.jobs,
                    "--only", ",".join(CAPTURES), "--blend", raw, "--own-collarbones"], check=True)
    swings = read_swings()
    bpy.ops.wm.open_mainfile(filepath=raw)
    rig = bpy.data.objects["mocap_rig"]
    bones = read_skeleton(rig)
    data = {"skeleton": bones, "skin": read_skin(rig, bones), "swings": swings,
            "clips": {n: read_clip(rig, n) for n in CAPTURES}}
    json.dump(data, open(path, "w"))
    return data


def key_clip(rig, name, frames, bones, hips=True, sole=0.0):
    """frames: [pose]. Keys every listed bone on every frame. sole: how far the poses stand above the rest pose."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    pb = rig.pose.bones
    rest = rig.data.bones["Hips"].matrix_local
    prev = {}
    for i, p in enumerate(frames):
        for b in bones:
            q = Quaternion(p["q"].get(b, hm.IDENT))
            if b in prev and q.dot(prev[b]) < 0:
                q = -q
            prev[b] = q
            pb[b].rotation_quaternion = q
            pb[b].keyframe_insert("rotation_quaternion", frame=i, group=b)
        if hips:
            pb["Hips"].location = rest.to_3x3().inverted() @ (Vector(hm.sub(p["hips"], (0.0, 0.0, sole))) - rest.translation)
            pb["Hips"].keyframe_insert("location", frame=i, group="Hips")
    return act


def export(rig, path):
    """Only the skeleton and the clips; one tiny skinned triangle makes Godot build a Skeleton3D."""
    for ob in [o for o in bpy.data.objects if o is not rig]:
        bpy.data.objects.remove(ob)
    me = bpy.data.meshes.new("SkinAnchor")
    me.from_pydata([(0, 0, 1), (0.0001, 0, 1), (0, 0.0001, 1)], [], [(0, 1, 2)])
    ob = bpy.data.objects.new("SkinAnchor", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.parent = rig
    ob.modifiers.new("Armature", "ARMATURE").object = rig
    ob.vertex_groups.new(name="Hips").add([0, 1, 2], 1.0, "REPLACE")
    rig.name = "Skeleton"  # as in the body's .glb, so animation paths match
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
    rig.animation_data.action = None
    for b in rig.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True, export_optimize_animation_size=True,
                              export_optimize_animation_keep_anim_armature=False, export_materials="NONE")


def main():
    a = args()
    data = capture(a)
    if a.save_capture:
        with open(a.save_capture, "wb") as fh:  # no name or time inside, so the same data is the same file
            with gzip.GzipFile("", "wb", 9, fh, mtime=0) as gz:
                gz.write(json.dumps(data, separators=(",", ":")).encode())
    tune = json.load(open(a.tune)) if a.tune else {}
    kit = recipes.Kit(data, tune.get("falls"))
    clips, meta = recipes.build_all(kit)
    bpy.ops.wm.open_mainfile(filepath=os.path.join(a.work, "raw.blend"))
    rig = bpy.data.objects["mocap_rig"]
    keep = {"idle"}
    for b in rig.pose.bones:
        b.rotation_mode = "QUATERNION"
    for name, (frames, bones, hips) in clips.items():
        key_clip(rig, name, frames, bones, hips, kit.sole)
        keep.add(name)
    for act in list(bpy.data.actions):
        if act.name not in keep:
            bpy.data.actions.remove(act)
    if a.blend:
        rig.animation_data.action = bpy.data.actions["idle"]
        bpy.ops.wm.save_as_mainfile(filepath=a.blend)
    bpy.data.actions.remove(bpy.data.actions["idle"])
    os.makedirs(a.out, exist_ok=True)
    glb = os.path.abspath(os.path.join(a.out, a.name + ".glb"))
    export(rig, glb)
    with open(os.path.join(a.out, a.name + ".clips.json"), "w") as fh:
        json.dump(meta, fh, indent=1, sort_keys=True)
        fh.write("\n")
    print(f"wrote {len(clips)} clips, {os.path.getsize(glb) / 1e6:.2f} MB: {glb}")


if __name__ == "__main__":
    main()
