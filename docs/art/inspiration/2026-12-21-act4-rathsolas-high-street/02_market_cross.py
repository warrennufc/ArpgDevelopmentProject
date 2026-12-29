"""02 The market cross: re-runs the High Street scene with the cross camera.

Run:
  python 02_market_cross.py -- out.png 48
  python ash_post.py out.png 02_the_market_cross.jpg 0.8 1.15
"""
import os
import runpy

os.environ["CAM"] = "cross"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_high_street.py"), run_name="__main__")
