"""Crouched view past the castaway's brogues and bare footprints to the shirt on the wreck.
Same scene as 01, low camera. Run:
  python 02_brogues_and_the_trail.py -- out.png 40
  python tools/art/inspiration/blender/post.py out.png 02_brogues_and_the_trail.jpg
"""
import os, runpy, sys
os.environ["CAM"] = "low"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_rags_on_the_wreck.py"), run_name="__main__")
