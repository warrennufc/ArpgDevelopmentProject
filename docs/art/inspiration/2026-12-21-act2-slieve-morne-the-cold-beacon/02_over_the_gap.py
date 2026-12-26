"""02 Over the Gap: the same scene as 01_the_cold_beacon.py, from the north lip of the col looking down the far side.
Run: python 02_over_the_gap.py -- out.png 40   then   python snow_post.py out.png 02_over_the_gap.jpg"""
import os, runpy, sys

os.environ["CAM"] = "over"
sys.argv[0] = os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_the_cold_beacon.py")
runpy.run_path(sys.argv[0], run_name="__main__")
