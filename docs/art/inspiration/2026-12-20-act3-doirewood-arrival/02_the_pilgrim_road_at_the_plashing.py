"""Doirewood, the pilgrim road inside the wood at the Kern plashing: re-runs 01_doirewood_from_the_cave.py with the road camera.

Run:
  python 02_the_pilgrim_road_at_the_plashing.py -- out.png 40
  RAIN=0 SAT=1.0 python tools/art/inspiration/blender/post.py out.png 02_the_pilgrim_road_at_the_plashing.jpg
"""
import os, runpy

os.environ["CAM"] = "road"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_doirewood_from_the_cave.py"), run_name="__main__")
