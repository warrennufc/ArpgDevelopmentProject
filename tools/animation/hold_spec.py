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
# arms and the haft where M approved them.
SPARTH_DIAG = (-10.0, 5.0)
_SPARTH = dict(left=(0.34, -0.18, 1.13), haft=direction(55, 82), edge=direction(0, 37), elbow_out=(0.45, 0.45))
# M 2026-12-21: the wrist of a weapon hand is locked in line with the forearm; only the
# fingers angle round the handle (straight_wrists.py does the locking). Measured on this
# rig, a straight wrist holds a haft 56 degrees to the forearm and a bow stave 80. So the
# numbers below put the forearm where the weapon's approved angle needs it, and the
# straightening pass then has little left to turn.
#
# A hanging arm with a straight wrist cannot point the haft at the ground: the axe is
# carried like a hatchet, haft forward and a little down, head in front, edge down.
_AXE = dict(hand=(0.11, 0.25, 0.90), haft=direction(-15, 14))
# An upright bow needs a near-level forearm (it may droop about 12 degrees at most), so the
# bow hand rides at the lower chest. The string hand stays free: reaching the string at the
# bow-hand side takes the arm through the belly.
_BOW = dict(face=direction(0, 10), brace=0.12)
_SKEANS = dict(left=(0.21, -0.14, 1.10), right=(0.21, 0.14, 1.10),
               tip_left=direction(20, 8), tip_right=direction(20, -8))
_WAND = dict(hand=(0.14, 0.30, 0.915), tip=direction(-45, 10), focus=(0.20, -0.06, 1.185))
# The hand numbers are where the staff's centre line passes through the fist; the palm the
# checks measure sits about 5 cm outside it. With a straight wrist an upright staff needs a
# level or rising forearm, so the fist sits above the opened elbow and well out in front.
_STAFF = dict(hand=(0.300, 0.150, 1.270), shaft=direction(79, -12))

HOLDS = {
    # 5.1 both hands always on the haft; the arms and the axe move as one block
    "sparth": {
        "stand": dict(_SPARTH, pump=0.0),
        # "ride": how far the hold turns with the chest rather than the travel line. 0.7 in
        # the walk: fully with the chest the left arm pumps 19 degrees, at half the right
        # elbow closes past 110; hands 8 cm further out so the right elbow stays open
        "walk": dict(_SPARTH, left=(0.40, -0.18, 1.13), pump=0.0, ride=0.7),
        # the run leans the block forward: hands nearer the middle, head further ahead
        "run": dict(_SPARTH, left=(0.39, -0.14, 1.11), haft=direction(52, 76), pump=0.0, ride=1.0),
    },
    # 5.2 the axe carried loose at the right side, haft forward
    "axe": {
        "stand": dict(_AXE, pump=0.0),
        "walk": dict(hand=(0.11, 0.26, 0.90), haft=direction(-22, 14), pump=0.2),
        # wide of the hip: nearer in, the opened elbow bends the wrist 48 degrees
        "run": dict(hand=(0.16, 0.32, 0.985), haft=direction(-9, -8), pump=0.33),
    },
    # 5.2 the targe guards the belly: wrist (forward, inward, up) from the shield-arm
    # shoulder (standing and walking the forward part is from the pelvis) in an upright
    # frame that follows half the chest's heading, and the face
    # turned out to the shield side
    "targe": dict(wrist=(0.21, 0.23, -0.28), face_out=20.0, grip_from_head=0.55),
    # 5.3 bow low and upright in the left hand, the string arm free
    "bow": {
        # 3.5 cm further left standing: the idle stance has the left leg forward and the
        # lower limb has to pass outside the thigh. More cant than this and the upper limb
        # crosses the face from the front.
        "stand": dict(_BOW, hand=(0.30, -0.225, 1.24), lean=17.0, cant=11.0, string=False, pump=0.0, free=1.0),
        "walk": dict(_BOW, hand=(0.30, -0.19, 1.24), lean=20.0, cant=8.0, string=False, pump=0.2, free=1.0),
        # further forward and lower, or the elbow hikes past 118 degrees
        "run": dict(_BOW, hand=(0.40, -0.19, 1.19), lean=16.0, cant=8.0, string=False, pump=0.2, free=0.66),
    },
    # 5.4 two knives loose and low in front of the belly
    "skeans": {
        # the idle stance has the right shoulder back, so the right knife sits a little steeper
        "stand": dict(_SKEANS, right=(0.19, 0.14, 1.12), tip_right=direction(29, -8), tip_left=direction(22, 8), pump=0.0),
        "walk": dict(left=(0.22, -0.13, 1.12), right=(0.22, 0.13, 1.12),
                     tip_right=direction(29, -8), tip_left=direction(26, 8), pump=0.42),
        # the hands are placed and swung by the whole captured pump. Left as raw capture
        # ("free") no number here reaches the wrists and the left knife was bent 55 degrees.
        "run": dict(left=(0.36, -0.15, 1.10), right=(0.36, 0.15, 1.10),
                    tip_right=direction(31, -4), tip_left=direction(30, 5), pump=1.0, free=False),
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
        "walk": dict(hand=(0.305, 0.225, 1.230), shaft=direction(68, -20), pump=0.25),
        "run": dict(hand=(0.350, 0.252, 1.090), shaft=direction(48, -14), pump=0.33),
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
