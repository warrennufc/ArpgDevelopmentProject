"""How tall a skeleton is next to the male base every design height was drawn on (1.0 = the male base)."""
import json
import os

REST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "heroes", "skeleton_rest.json")


def skeleton_size(arm):
    base = json.load(open(REST))["Head"][0][2]
    size = arm.data.bones["Head"].head_local.z / base
    return 1.0 if abs(size - 1) < 0.005 else size  # the class kits' body differs by a hair; keep their heights
