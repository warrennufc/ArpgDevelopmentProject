class_name JointHelpers
extends SkeletonModifier3D
## Keeps the hero's skin whole at the joints: turns the helper bones at the
## shoulders, elbows, wrists and knees to match the pose about to be drawn.
##
## Add as a child of the character's Skeleton3D, after anything that moves arms
## or legs (HitReactions, hand IK) and before ClothRig. It works from the final
## pose alone, so blends, flinches and clips without helper keys all fold right.
## Bones a skeleton doesn't have are skipped. Same maths as
## tools/art/half_joint_math.py and shoulder_math.py, which weight the skin;
## what each bone does: docs/art/character-rig-standard.md.

const SIDES: Array[String] = ["Left", "Right"]
## Helpers that turn half as far as the bone below the joint.
const HALVES: Dictionary = {"ElbowHalf": "LowerArm", "WristHalf": "Hand", "KneeHalf": "LowerLeg"}
## The arm direction roll is measured against: hanging forward and a little out,
## for the left arm of a body facing +Z. The opposite, up behind the back, is
## the one direction where roll jumps, and no arm gets there.
const NEUTRAL := Vector3(0.3, -0.51, 0.81)
## No clip rolls further than this. Past it the half-roll helper eases to 0, so that 180
## and -180, the same pose, give the same skin.
const FULL_ROLL := 165.0


## One arm's bones and what is fixed about them.
class Arm:
	var bone: int
	var rest: Quaternion
	var neutral: Vector3
	## From the rest direction to neutral.
	var to_neutral: Quaternion
	## ShoulderHalf, ArmUnrolled, ArmHalfRolled.
	var helpers: PackedInt32Array


## Pairs of helper and followed bone.
var _halves: Array[Vector2i] = []
var _arms: Array[Arm] = []


func _ready() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		push_error("JointHelpers must be a child of the character's Skeleton3D")
		return
	for side in SIDES:
		for half: String in HALVES:
			var pair := Vector2i(
				skeleton.find_bone(side + half), skeleton.find_bone(side + HALVES[half])
			)
			if pair.x >= 0 and pair.y >= 0:
				_halves.append(pair)
		_add_arm(skeleton, side)


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for pair in _halves:
		var rest := skeleton.get_bone_rest(pair.y).basis.get_rotation_quaternion()
		var turn := skeleton.get_bone_pose_rotation(pair.y)
		skeleton.set_bone_pose_rotation(pair.x, rest.slerp(turn, 0.5))
	for arm in _arms:
		var turn := arm.rest.inverse() * skeleton.get_bone_pose_rotation(arm.bone)
		var turns := shoulder_turns(turn, arm.neutral, arm.to_neutral)
		for i in turns.size():
			skeleton.set_bone_pose_rotation(arm.helpers[i], arm.rest * turns[i])


## Turns from rest of ShoulderHalf (half the swing), ArmUnrolled (all the swing)
## and ArmHalfRolled (swing and half the roll) for the upper arm's turn from rest.
static func shoulder_turns(
	turn: Quaternion, neutral: Vector3, to_neutral: Quaternion
) -> Array[Quaternion]:
	var swing := _arc(neutral, turn * Vector3.UP) * to_neutral
	var left := swing.inverse() * turn
	var roll := wrapf(rad_to_deg(2.0 * atan2(left.y, left.w)), -180.0, 180.0)
	var half := Quaternion(Vector3.UP, deg_to_rad(half_roll(roll)))
	return [Quaternion.IDENTITY.slerp(swing, 0.5), swing, swing * half]


## Half the roll in degrees, easing back to 0 between FULL_ROLL and 180.
static func half_roll(degrees: float) -> float:
	var ease_out := 1.0 - smoothstep(FULL_ROLL, 180.0, absf(degrees))
	return signf(degrees) * minf(absf(degrees), FULL_ROLL) * 0.5 * ease_out


func _add_arm(skeleton: Skeleton3D, side: String) -> void:
	var arm := Arm.new()
	arm.bone = skeleton.find_bone(side + "UpperArm")
	for step: String in ["ShoulderHalf", "ArmUnrolled", "ArmHalfRolled"]:
		arm.helpers.append(skeleton.find_bone(side + step))
	if arm.bone < 0 or arm.helpers.has(-1):
		return
	var out := NEUTRAL if side == "Left" else NEUTRAL * Vector3(-1, 1, 1)
	arm.rest = skeleton.get_bone_rest(arm.bone).basis.get_rotation_quaternion()
	var stance := skeleton.get_bone_global_rest(arm.bone).basis.get_rotation_quaternion()
	arm.neutral = (stance.inverse() * out).normalized()
	arm.to_neutral = _arc(Vector3.UP, arm.neutral)
	_arms.append(arm)


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	return Quaternion(from, to.normalized())
