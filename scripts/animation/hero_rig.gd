class_name HeroRig
extends RefCounted
## The hero's bones as the animator needs them: samples clips into poses, works
## out where the feet are, bends the legs to reach a target, and writes the
## result to the skeleton. Cloth bones are left to ClothRig.

const LEFT := 0
const RIGHT := 1
const SIDES: Array[String] = ["Left", "Right"]
const SPINE: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "Head"]
const CLOTH: Array[String] = ["Skirt", "Cape"]


## Local bone rotations (in rig order) and the position of the hips.
class Pose:
	var rotations: Array[Quaternion] = []
	var hips := Vector3.ZERO

	func copy_from(other: Pose) -> void:
		rotations.assign(other.rotations)
		hips = other.hips


## Bone numbers and fixed sizes of one leg. Lengths in metres.
class Leg:
	var thigh: int
	var shin: int
	var foot: int
	var toes: int
	var knee_half := -1
	var hip_offset: Vector3
	var thigh_length: float
	var shin_length: float
	## Knee hinge in the thigh's own frame; bending turns the shin about it.
	var hinge: Vector3
	## The ball of the foot, and the heel on the floor, from the ankle.
	var ball: Vector3
	var heel: Vector3
	var ball_height: float
	## Tip of the toes on the floor, in the toe bone's frame.
	var tip: Vector3

	## Angle between shin and foot in the rest pose, for ankle_bend().
	var ankle_rest: float

	func length() -> float:
		return thigh_length + shin_length

	## Height of the ball when the lowest point of heel, ball and toes touches a
	## floor at 0.
	func ball_over_floor(foot_turn: Quaternion, toes_turn: Quaternion) -> float:
		var ankle_height := -(foot_turn * ball).y
		var lowest := minf(ankle_height + (foot_turn * heel).y, (toes_turn * tip).y)
		return -minf(lowest, -ball_height)


## Where one foot is in the hero's own frame: ball of the foot, foot and toes.
class FootPose:
	var ball: Vector3
	var foot: Quaternion
	var toes: Quaternion


var skeleton: Skeleton3D
var bones: PackedInt32Array = []
var names: PackedStringArray = []
var rests: Array[Quaternion] = []
var hips: int
var spine: PackedInt32Array = []
var legs: Array[Leg] = []

var _tracks := {}


func _init(target: Skeleton3D) -> void:
	skeleton = target
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		if CLOTH.any(func(prefix: String) -> bool: return bone.begins_with(prefix)):
			continue
		if bone == "Root" or bone == "_root":
			continue
		bones.append(i)
		names.append(bone)
		rests.append(skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
	hips = names.find("Hips")
	for bone in SPINE:
		spine.append(names.find(bone))
	for side in SIDES:
		legs.append(_measure_leg(side))


func new_pose() -> Pose:
	var pose := Pose.new()
	pose.rotations.assign(rests)
	pose.hips = skeleton.get_bone_rest(bones[hips]).origin
	return pose


## Samples the weighted loops at one shared phase into pose. For a single clip
## pass one weight of 1.
func sample(
	pose: Pose, clips: Array[ClipLibrary.Clip], weights: PackedFloat32Array, phase: float
) -> void:
	var total := 0.0
	for c in clips.size():
		if weights[c] < 0.002:
			continue
		total += weights[c]
		var share := weights[c] / total
		var clip := clips[c]
		var animation := clip.animation
		var time := phase * clip.length
		var tracks := _tracks_of(clip)
		for i in bones.size():
			var track := tracks[i]
			var q := rests[i]
			if track >= 0:
				q = animation.rotation_track_interpolate(track, time)
			pose.rotations[i] = q if share >= 1.0 else pose.rotations[i].slerp(q, share)
		var move := tracks[bones.size()]
		if move >= 0:
			var at := animation.position_track_interpolate(move, time)
			pose.hips = at if share >= 1.0 else pose.hips.lerp(at, share)


## A clip's track for every bone and, last, for the place of the hips (-1: none).
func _tracks_of(clip: ClipLibrary.Clip) -> PackedInt32Array:
	if not _tracks.has(clip):
		var found := PackedInt32Array()
		for bone in names:
			found.append(clip.tracks.get(bone, -1))
		found.append(clip.tracks.get("Hips:position", -1))
		_tracks[clip] = found
	return _tracks[clip]


## Where a pose puts one foot, by forward kinematics from the hips. Pass into to
## have it filled in instead of a new one made.
func foot_pose(pose: Pose, side: int, into: FootPose = null) -> FootPose:
	var leg := legs[side]
	var out := into if into != null else FootPose.new()
	var at := pose.hips
	var turn := pose.rotations[hips]
	at += turn * leg.hip_offset
	turn *= pose.rotations[leg.thigh]
	at += turn * Vector3(0, leg.thigh_length, 0)
	turn *= pose.rotations[leg.shin]
	at += turn * Vector3(0, leg.shin_length, 0)
	out.foot = turn * pose.rotations[leg.foot]
	out.ball = at + out.foot * leg.ball
	out.toes = out.foot * pose.rotations[leg.toes]
	return out


## Bends one leg so the ankle reaches a point, starting from the pose's own leg
## so the knee keeps pointing where the clip has it. Everything is in the frame
## of the skeleton. knee_turn swings the knee about the line hip to ankle.
func solve_leg(
	pose: Pose,
	side: int,
	ankle: Vector3,
	foot: Quaternion,
	toes: Quaternion,
	reach: float,
	knee_turn: float
) -> void:
	var leg := legs[side]
	var hips_turn := pose.rotations[hips]
	var hip := pose.hips + hips_turn * leg.hip_offset
	var thigh := hips_turn * pose.rotations[leg.thigh]
	var goal := ankle - hip
	var distance := clampf(goal.length(), 0.2, leg.length() * reach)
	var wanted := LocomotionMath.knee_angle(leg.thigh_length, leg.shin_length, distance)
	var shown := pose.rotations[leg.shin] * Vector3.UP
	var shin := (
		thigh * Quaternion(shown, _bent(leg.hinge, shown, PI - wanted)) * pose.rotations[leg.shin]
	)
	var line := thigh * Vector3(0, leg.thigh_length, 0) + shin * Vector3(0, leg.shin_length, 0)
	var swing := Quaternion(line.normalized(), goal.normalized())
	swing = Quaternion(goal.normalized(), knee_turn) * swing
	thigh = swing * thigh
	shin = swing * shin
	pose.rotations[leg.thigh] = (hips_turn.inverse() * thigh).normalized()
	pose.rotations[leg.shin] = (thigh.inverse() * shin).normalized()
	pose.rotations[leg.foot] = (shin.inverse() * foot).normalized()
	pose.rotations[leg.toes] = (foot.inverse() * toes).normalized()
	if leg.knee_half >= 0:
		pose.rotations[leg.knee_half] = rests[leg.shin].slerp(pose.rotations[leg.shin], 0.5)


## Direction of a shin bent by exactly angle from the thigh. A knee is a hinge, so
## of the clip's own direction only a small lean out of the hinge plane is kept.
static func _bent(hinge: Vector3, shown: Vector3, angle: float) -> Vector3:
	var most := minf(angle, PI - angle) * 0.4
	var aside := clampf(asin(clampf(shown.dot(hinge), -1.0, 1.0)), -most, most)
	var around := acos(clampf(cos(angle) / cos(aside), -1.0, 1.0))
	var forward := Vector3.UP * cos(around) + hinge.cross(Vector3.UP) * sin(around)
	return hinge * sin(aside) + forward * cos(aside)


## Bend of one knee in radians: 0 is straight, negative would be backward.
func knee_bend(pose: Pose, side: int) -> float:
	var leg := legs[side]
	var shin := pose.rotations[leg.shin] * Vector3.UP
	return Vector3.UP.signed_angle_to(shin, leg.hinge)


## How far the toes are drawn up toward the shin from the rest pose, in radians.
## Negative is pointed.
func ankle_bend(pose: Pose, side: int) -> float:
	var leg := legs[side]
	var ball := pose.rotations[leg.foot] * leg.ball
	return ball.angle_to(Vector3.UP) - leg.ankle_rest


func write(pose: Pose) -> void:
	for i in bones.size():
		skeleton.set_bone_pose_rotation(bones[i], pose.rotations[i])
	skeleton.set_bone_pose_position(bones[hips], pose.hips)


func _measure_leg(side: String) -> Leg:
	var leg := Leg.new()
	leg.thigh = names.find(side + "UpperLeg")
	leg.shin = names.find(side + "LowerLeg")
	leg.foot = names.find(side + "Foot")
	leg.toes = names.find(side + "Toes")
	leg.knee_half = names.find(side + "KneeHalf")
	var ankle := skeleton.get_bone_global_rest(bones[leg.foot])
	var ball := skeleton.get_bone_global_rest(bones[leg.toes])
	var knee := skeleton.get_bone_global_rest(bones[leg.shin])
	var thigh := skeleton.get_bone_global_rest(bones[leg.thigh])
	leg.hip_offset = skeleton.get_bone_rest(bones[leg.thigh]).origin
	leg.thigh_length = thigh.origin.distance_to(knee.origin)
	leg.shin_length = knee.origin.distance_to(ankle.origin)
	leg.ball = skeleton.get_bone_rest(bones[leg.toes]).origin
	leg.ball_height = ball.origin.y
	leg.ankle_rest = (rests[leg.foot] * leg.ball).angle_to(Vector3.UP)
	var heel := Vector3(ankle.origin.x, 0.0, ankle.origin.z - 0.05)
	leg.heel = ankle.affine_inverse() * heel
	var tip := Vector3(ball.origin.x, 0.0, ball.origin.z + 0.07)
	leg.tip = ball.affine_inverse() * tip
	# A knee swings the shin backward: about the body's own right-to-left axis.
	leg.hinge = (thigh.basis.inverse() * Vector3.RIGHT).normalized()
	leg.hinge = (leg.hinge - Vector3.UP * leg.hinge.y).normalized()
	return leg
