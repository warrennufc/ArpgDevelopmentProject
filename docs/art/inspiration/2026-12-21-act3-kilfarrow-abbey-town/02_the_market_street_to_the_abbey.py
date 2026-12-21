"""Kilfarrow, view 2: the market street from just inside the gate, up past the market cross to the abbey's alms gate.
Same scene as 01; this runs it with the street camera.

Run:
  python 02_the_market_street_to_the_abbey.py -- out.png 40
  RAIN=0.25 SAT=1.0 python tools/art/inspiration/blender/post.py out.png 02_the_market_street_to_the_abbey.jpg
"""
import os, runpy

os.environ["CAM"] = "street"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_the_gate_of_kilfarrow.py"), run_name="__main__")
