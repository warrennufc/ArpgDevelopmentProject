"""Closes both fists of a mob's body round its oar and writes the fingers into oar_grip.json.

    python tools/animation/fit_oar_fist.py sluagh.glb

Run it again after a change to the "lean" in oar_grip.json, to the shaft or to the body's hands.
"""
import json
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402
import key_oar  # noqa: E402
import oar_hold  # noqa: E402
import retarget as rt  # noqa: E402

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "oar_grip.json")


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    body = rt.new_objects(lambda: bpy.ops.import_scene.gltf(filepath=sys.argv[1]))
    rig = next(o for o in body if o.type == "ARMATURE")
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    with open(PATH) as fh:
        spec = json.load(fh)
    spec["fingers"] = {}
    for side, hold in key_oar.grips_of(key_oar.rest_of(rig.data.bones), spec).items():
        shape = ("cyl", Vector(hold.centre), Vector(hold.shaft), oar_hold.RADIUS)
        fingers = grip.close_hand(rig, side, shape)
        spec["fingers"].update({name: [round(x, 5) for x in q] for name, q in fingers.items()})
    with open(PATH, "w") as fh:
        json.dump(spec, fh, indent=1, sort_keys=True)
        fh.write("\n")
    print({k: round(2 * 57.3 * __import__("math").acos(min(1, abs(v[0])))) for k, v in spec["fingers"].items()})


if __name__ == "__main__":
    main()
