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


# M's approved hold (card, 2026-12-21): the haft across the chest rising to the hero's right,
# blade face to the front, both elbows bent about a right angle and turned out. M the same
# day: keep the axe in proportion, its head by the top of the hero's head and the butt
# nearer the ground ("held up like that it looks like hoeing"). So the hands sit 80 cm up
# the 1.71 m haft, not 27, and the haft is a little steeper (55 degrees).
# Built with `--butt 0.80 --spacing 0.44`.
# Degrees the haft lies off the knuckle line in the (right, left) palm. A swing's power grip
# is 20 (carry.GRIP_DIAG); in this carry that needs the right wrist bent 32 degrees, or the
# elbow tucked 6 cm into the ribs. Laid 10 the other way the wrist is straight with the
# arms and the haft where M approved them (-15 right, 20 left for the lower hand).
SPARTH_DIAG = (-15.0, 20.0)
# 2026-12-25: the hand positions M saw in the game kits when he said the arms were fine
# (PR 32 HOLD_TUNE reach, yaw and right elbow out, baked here): both hands 12 cm lower, the
# head tipped back beside the hero's head, the right elbow further out.
_SPARTH = dict(left=(0.36, -0.18, 1.01), haft=direction(52, 92), edge=direction(0, 37), elbow_out=(0.45, 0.70))
# M 2026-12-21: the wrist of a weapon hand is locked in line with the forearm; only the
# fingers angle round the handle, and the arm positions stay as approved. straight_wrists.py
# locks the wrist after the hold is built and the weapon turns with the hand. For the bow,
# staff, one-handed axe and knives the game kits (PR 32) then turn the weapon back to its
# approved angle inside the fist, per gait; these source clips carry one rigid seat per
# weapon, so that turn cannot be keyed here.
_AXE = dict(hand=(0.09, 0.27, 0.90), haft=direction(-65, 8))
# An upright bow needs a near-level forearm: with a relaxed wrist the stave stands about 55
# degrees to the forearm, so a low straight arm would tip it far forward. The string hand
# stays free: reaching the string at the bow-hand side takes the arm through the belly.
_BOW = dict(hand=(0.30, -0.16, 1.13), lean=12.0, cant=18.0, face=direction(0, 10), brace=0.12)
_SKEANS = dict(left=(0.21, -0.14, 1.10), right=(0.21, 0.14, 1.10),
               tip_left=direction(20, 8), tip_right=direction(20, -8))
_WAND = dict(hand=(0.14, 0.30, 0.915), tip=direction(-45, 10), focus=(0.20, -0.06, 1.185))
# The hand numbers are where the staff's centre line passes through the fist; the palm the
# checks measure sits about 5 cm outside it.
_STAFF = dict(hand=(0.20, 0.19, 1.185), shaft=direction(78, 0))

HOLDS = {
    # 5.1 both hands always on the haft; the arms and the axe move as one block
    "sparth": {
        "stand": dict(_SPARTH, pump=0.0),
        # "ride": how far the hold turns with the chest rather than the travel line. 0.7 in
        # the walk: fully with the chest the left arm pumps 19 degrees, at half the right
        # elbow closes past 110; hands 8 cm further out so the right elbow stays open
        "walk": dict(_SPARTH, left=(0.44, -0.12, 1.01), pump=0.0, ride=0.7),
        # the run leans the block forward: hands nearer the middle, head further ahead
        "run": dict(_SPARTH, left=(0.43, -0.08, 0.99), haft=direction(52, 90), pump=0.0, ride=1.0),
    },
    # 5.2 the axe beside the shield points forward and a little down in a closed fist on a
    # nearly straight arm (M's pick 2026-12-26; the hanging carry is dropped)
    "axe": {
        "stand": dict(_AXE, pump=0.0),
        # 3 cm wider than standing: with the haft 25 degrees across the palm the head
        # swings into the thigh on the back-swing otherwise
        "walk": dict(_AXE, hand=(0.09, 0.30, 0.90), pump=0.2),
        "run": dict(hand=(0.16, 0.26, 0.97), haft=direction(-22, 5), pump=0.33),
    },
    # 5.2 the targe guards the belly: wrist (forward, inward, up) from the shield-arm
    # shoulder (standing and walking the forward part is from the pelvis) in an upright
    # frame that follows half the chest's heading, and the face
    # turned out to the shield side
    "targe": dict(wrist=(0.21, 0.23, -0.28), face_out=20.0, grip_from_head=0.55),
    # 5.3 bow low and upright in the left hand, the string arm free
    "bow": {
        "stand": dict(_BOW, string=False, pump=0.0, free=1.0),
        "walk": dict(_BOW, string=False, pump=0.2, free=1.0),
        "run": dict(_BOW, string=False, pump=0.33, free=0.66),
    },
    # 5.4 two knives loose and low in front of the belly
    "skeans": {
        "stand": dict(_SKEANS, pump=0.0),
        "walk": dict(_SKEANS, left=(0.25, -0.13, 1.10), right=(0.25, 0.13, 1.10), pump=0.42),
        # in the run the arms keep their whole captured pump, the knives ride in the fists
        "run": dict(_SKEANS, pump=1.0, free=True),
    },
    # 5.6 wand low by the right hip, focus cupped before the stomach
    "wand": {
        "stand": dict(_WAND, pump=0.0, focus_pump=0.0),
        # focus_ride: the cupped hand turns with the chest (see "ride" above); focus_free: in
        # the run the orb arm keeps this share of its captured swing instead of the cup
        "walk": dict(_WAND, hand=(0.14, 0.30, 0.905), tip=direction(-50, 10), focus=(0.24, -0.045, 1.18),
                     pump=0.35, focus_pump=0.0, focus_ride=1.0),
        "run": dict(_WAND, hand=(0.25, 0.30, 0.915), pump=0.66, focus_pump=0.0, focus_free=0.3),
    },
    # 5.5 walking staff upright in the right hand
    "staff": {
        "stand": dict(_STAFF, pump=0.0),
        "walk": dict(hand=(0.20, 0.21, 1.195), shaft=direction(75, 0), pump=0.25),
        "run": dict(hand=(0.26, 0.24, 1.10), shaft=direction(50, 0), pump=0.33),
    },
}

# M 2026-12-21: elbows sat too close to the body. open_elbows.py turns each elbow outward
# round its shoulder-to-wrist line (the hand and weapon do not move) until the clip's mean
# abduction reaches this many degrees, by at most OPEN_MAX. (left arm, right arm) per hold;
# the two-handed hold opens its elbows in the pose itself ("elbow_out").
OPEN = {
    "_bowready": (30, 30),
    # the targe is strapped to the forearm: turning that arm swings the shield into the belly
    "_shieldready": (0, 30),
    "_daggerready": (24, 24),
    "_wandready": (25, 30),  # the cupped focus arm opens less or the orb leaves the midline
    "_staff": (30, 30),
}
OPEN_MAX = 35
