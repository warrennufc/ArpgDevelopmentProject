"""Join a baked kit into one skinned mesh (body + gear, 2 materials) for fewer draw calls.

python merge_kit.py OUT_DIR warrior|ranger|mage   (reads <class>_textured.blend, writes emberfall_<class>_merged.glb)
"""
import sys, os, bpy
OUT, KIT = sys.argv[1], sys.argv[2]
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, KIT + "_textured.blend"))
skinned = [o for o in bpy.data.objects if o.type == "MESH" and o.parent_type != "BONE"]
for o in skinned:  # one shared UV name, or join drops the gear UVs
    o.data.uv_layers[0].name = "UVMap"
bpy.ops.object.select_all(action="DESELECT")
for o in skinned:
    o.select_set(True)
bpy.context.view_layer.objects.active = bpy.data.objects["Body"]
bpy.ops.object.join()
bpy.data.objects["Body"].name = "Character"
print("MERGED", len(skinned), "->", len(bpy.data.objects["Character"].material_slots), "materials")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_%s_merged.glb" % KIT), export_format="GLB",
                          use_selection=False, export_skins=True, export_apply=False)
