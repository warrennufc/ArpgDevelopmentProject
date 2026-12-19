"""Export the second-setup weapons on the current base body (script-only Blender).

python export_weapons.py DIR
  reads  DIR/base_body.blend and DIR/<class>_alt_kit.blend (retarget_kit.py output)
  writes DIR/emberfall_weapons.glb: the Skeleton plus every rigid MainHand_/OffHand_ item,
  bone-parented where the alt kits hold them (Godot: BoneAttachment3D).
"""
import os
import sys

import bpy

D = sys.argv[1]
bpy.ops.wm.open_mainfile(filepath=os.path.join(D, "base_body.blend"))
arm = bpy.data.objects["Skeleton"]
keep = [arm]
for k in ("warrior", "ranger", "mage"):
    path = os.path.join(D, k + "_alt_kit.blend")
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith(("MainHand_", "OffHand_"))]
    for o in dst.objects:
        if o.parent_type != "BONE":
            continue
        bpy.context.scene.collection.objects.link(o)
        bone, pinv, basis = o.parent_bone, o.matrix_parent_inverse.copy(), o.matrix_basis.copy()
        o.parent = arm
        o.parent_type = "BONE"
        o.parent_bone = bone
        o.matrix_parent_inverse = pinv  # same skeleton rest as the alt kit (both are v2)
        o.matrix_basis = basis
        o["emberfall_class"] = k
        keep.append(o)
        print("WEAPON", k, o.name, bone)
bpy.ops.object.select_all(action="DESELECT")
for o in keep:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(D, "emberfall_weapons.glb"), export_format="GLB",
                          use_selection=True, export_skins=True)
