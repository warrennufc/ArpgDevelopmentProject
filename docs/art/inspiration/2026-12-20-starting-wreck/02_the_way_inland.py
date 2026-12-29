"""From the castaway's camp, looking where you are going: the path up through the dunes past a rag tree
and a cairn, to a tower house with a fire in its window and a round tower beyond, in the fog.
Same scene as 01, camera inland. Run:
  python 02_the_way_inland.py -- out.png 48
  RAIN=0.5 SAT=1.0 python tools/art/inspiration/blender/post.py out.png 02_the_way_inland.jpg
"""
import os, runpy, sys
os.environ["CAM"] = "inland"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_wreck_on_the_strand.py"), run_name="__main__")
