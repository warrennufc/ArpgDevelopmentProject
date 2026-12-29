"""Barrowdeep 02, the threshold: re-runs 01_the_barrow_mouth.py with the close camera (CAM=kerb).
Run: python 02_the_threshold.py -- out.png 48"""
import os, runpy, sys
os.environ["CAM"] = "kerb"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_the_barrow_mouth.py"), run_name="__main__")
