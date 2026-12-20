"""Close, low view at the fish weir as the flood tide runs up the channel (issue #47).
Same scene as 01, crouched camera. Run:
  python 02_low_at_the_weir.py -- out.png 40
  python tools/art/inspiration/blender/post.py out.png 02_low_at_the_weir.jpg
"""
import os, runpy, sys
os.environ["CAM"] = "low"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_channels_flood_tide.py"), run_name="__main__")
