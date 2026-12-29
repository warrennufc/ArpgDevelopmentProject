"""02 Through the breach: the same Rathsolas scene as 01, framed from the field outside the broken wall, looking
in over the rubble to the burning street, a merchant's tower house, the cathedral and the star-glass.

Run:
  python 02_through_the_breach.py -- out.png 48
  python ash_post.py out.png 02_through_the_breach.jpg
"""
import os, runpy, sys

os.environ["CAM"] = "breach"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_the_road_to_the_gate.py"), run_name="__main__")
