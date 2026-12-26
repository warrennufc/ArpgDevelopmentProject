"""The grave cairn up close: re-runs 01_road_to_the_gap.py with the close camera.

Run:
  python 02_the_grave_cairn.py -- out.png 48
  python tools/art/inspiration/blender/post.py out.png 02_the_grave_cairn.jpg
"""
import os, runpy

os.environ["CAM"] = "cairn"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_road_to_the_gap.py"), run_name="__main__")
