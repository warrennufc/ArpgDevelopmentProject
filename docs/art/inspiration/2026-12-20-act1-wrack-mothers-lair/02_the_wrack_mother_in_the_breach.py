"""The Wrack Mother in the breach: Lady Aoife, the Queen's admiral, risen out of the lighthouse's flooded base under
the upturned hull of her flagship, one claw raised over the gully. The boss's ground, close.
Re-runs 01_the_dead_lighthouse.py with the lair camera.
Run: python 02_the_wrack_mother_in_the_breach.py -- out.png 48
"""
import os
import runpy

os.environ["CAM"] = "lair"
runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "01_the_dead_lighthouse.py"), run_name="__main__")
