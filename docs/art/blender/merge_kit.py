"""Join a baked kit into few skinned meshes for fewer draw calls: `Character` (body + gear) and, when the
kit has hair, `Head_Hair` (locks, strand cards and tie), so a hood or helmet can hide the hair.

python merge_kit.py OUT_DIR warrior|ranger|mage   (reads <class>_textured.blend, writes emberfall_<class>_merged.glb)
"""
import os
import sys

import bpy

HAIR = ("Head_Hair", "Head_HairCards", "Head_HairTie")  # Head_HairBase (short scalp shell) stays on the body


def _join(objects, active, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active
    if len(objects) > 1:
        bpy.ops.object.join()
    active.name = name
    return active


def merge_skinned():
    """Joins every skinned mesh in the open file; returns the joined objects."""
    skinned = [o for o in bpy.data.objects if o.type == "MESH" and o.parent_type != "BONE"]
    for o in skinned:  # one shared UV name, or join drops the gear UVs
        o.data.uv_layers[0].name = "UVMap"
    hair = [o for o in skinned if o.name in HAIR]
    out = [_join([o for o in skinned if o not in hair], bpy.data.objects["Body"], "Character")]
    if hair:
        out.append(_join(hair, next((o for o in hair if o.name == HAIR[0]), hair[0]), HAIR[0]))
    for o in out:
        print("MERGED", o.name, len(o.data.polygons), "faces", len(o.material_slots), "materials")
    return out


def export_merged(out_dir, kit):
    merge_skinned()
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, "emberfall_%s_merged.glb" % kit), export_format="GLB",
                              use_selection=False, export_skins=True, export_apply=False)


if __name__ == "__main__":
    OUT, KIT = sys.argv[1], sys.argv[2]
    bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, KIT + "_textured.blend"))
    export_merged(OUT, KIT)
