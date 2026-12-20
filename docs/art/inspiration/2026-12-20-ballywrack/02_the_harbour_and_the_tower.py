"""Ballywrack from the shore: the currachs, the tower house on its knoll over the inlet, the beacon lit.
Re-runs 01_ballywrack_at_dusk.py with the harbour camera.
Run: python 02_the_harbour_and_the_tower.py -- out.png 48
"""
import os
import runpy

os.environ["CAM"] = "harbour"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_ballywrack_at_dusk.py"), run_name="__main__")
