"""Weapon hold numbers for stand, walk and run (no Blender; tested).

Source: the hold rules doc, section 5 ("Emberfall weapon hold rules", written by the skill
animations thread from M's 2026-12-20 direction: hold every weapon naturally, from real
handling references; swings come later, one skill at a time). All positions are
(forward, right, height) in metres for a hero H = 1.85 m tall, in the hero's own frame:
forward and right from the point on the floor under the pelvis, height from the floor.
carry.py scales them to the rig and builds the clips; clip checks read the same table.

Directions are unit vectors (forward, right, up) from direction(rise, heading): rise in
degrees above horizontal, heading in degrees from forward toward the hero's right.

"pump" is how much of the captured arm swing the weapon arm keeps (rule 3, weight shows:
a loaded arm swings less than a free one).
"""
import math

H = 1.85
CLEARANCE = 0.03  # m, weapon to body, legs and cloth (rule 5)


def direction(rise, heading):
    r, h = math.radians(rise), math.radians(heading)
    return (math.cos(r) * math.cos(h), math.cos(r) * math.sin(h), math.sin(r))


def gait_of(clip):
    """stand, walk or run, from a clip's name."""
    return "run" if "run" in clip or "jog" in clip else "walk" if "walk" in clip else "stand"


_SPARTH = dict(left=(0.20, -0.10, 1.07), haft=direction(40, 68), edge=direction(0, 37))
_AXE = dict(hand=(0.07, 0.27, 0.96), haft=direction(-35, 8))
_BOW = dict(hand=(0.30, -0.18, 1.05), lean=10.0, cant=12.0, face=direction(0, -60), brace=0.12)
_SKEANS = dict(left=(0.20, -0.15, 1.11), right=(0.20, 0.15, 1.11),
               tip_left=direction(20, 8), tip_right=direction(20, -8))
_WAND = dict(hand=(0.10, 0.27, 0.95), tip=direction(-45, 10), focus=(0.22, -0.06, 1.11))
# The spec asks for the hand 5-15 cm forward with the elbow at 80-100 degrees and the upper
# arm by the ribs; with a 28 cm forearm those cannot all hold, so the hand sits 26 cm
# forward (elbow and upper arm kept, reported to the spec's author).
_STAFF = dict(hand=(0.26, 0.22, 1.17), shaft=direction(80, 0))

HOLDS = {
    # 5.1 both hands always on the haft; the arms and the axe move as one block
    "sparth": {
        "stand": dict(_SPARTH, pump=0.0),
        "walk": dict(_SPARTH, pump=0.0),
        "run": dict(_SPARTH, left=(0.15, -0.10, 1.07), haft=direction(37, 68), pump=0.0),
    },
    # 5.2 the axe hangs loose in the right hand
    "axe": {
        "stand": dict(_AXE, pump=0.0),
        "walk": dict(_AXE, pump=0.5),
        "run": dict(hand=(0.16, 0.26, 1.00), haft=direction(-22, 5), pump=0.33),
    },
    # 5.2 the targe guards the belly: wrist from the shield-arm shoulder in the chest's own
    # frame (it is locked to the trunk), and the face turned out to the shield side
    "targe": dict(wrist=(0.142, 0.218, -0.36), face_out=20.0, grip_from_head=0.40),
    # 5.3 bow low and upright in the left hand, string hand on the string (not in the run)
    "bow": {
        "stand": dict(_BOW, string=True, pump=0.0),
        "walk": dict(_BOW, string=True, pump=0.0),
        "run": dict(_BOW, string=False, pump=0.33, free=0.66),
    },
    # 5.4 two knives loose and low in front of the belly
    "skeans": {
        "stand": dict(_SKEANS, pump=0.0),
        "walk": dict(_SKEANS, pump=0.5),
        "run": dict(_SKEANS, left=(0.20, -0.20, 1.10), right=(0.20, 0.20, 1.10), pump=0.8),
    },
    # 5.6 wand low by the right hip, focus cupped before the stomach
    "wand": {
        "stand": dict(_WAND, pump=0.0, focus_pump=0.0),
        "walk": dict(_WAND, pump=0.66, focus_pump=0.0),
        "run": dict(_WAND, focus=(0.16, -0.08, 1.11), pump=0.66, focus_pump=0.33),
    },
    # 5.5 walking staff upright in the right hand
    "staff": {
        "stand": dict(_STAFF, pump=0.0),
        "walk": dict(_STAFF, pump=0.5),
        "run": dict(hand=(0.26, 0.24, 1.10), shaft=direction(50, 0), pump=0.33),
    },
}
