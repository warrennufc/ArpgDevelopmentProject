class_name MobRig
extends HeroRig
## The bones of a two-legged mob as [HeroRig] knows them, but without fingers, jaw and
## eyes. Those hold one pose, and leaving them out halves the work for every mob in a pack.
##
## One rig serves every mob with the same skeleton: it is measured once, and then keeps no
## skeleton of its own, so write a pose to the mob's own bones and not with [method write].

const STILL: Array[String] = ["Index", "Little", "Middle", "Ring", "Thumb", "Jaw", "Eye"]

## The bones left out.
var still := PackedStringArray()
## From right to left across each foot, in its own frame.
var across: Array[Vector3] = []

var _hips_at: Vector3


func _init(target: Skeleton3D) -> void:
	super(target)
	var all := bones
	bones = []
	names = []
	rests.clear()
	for bone in all:
		var bone_name := skeleton.get_bone_name(bone)
		if STILL.any(func(part: String) -> bool: return part in bone_name):
			still.append(bone_name)
			continue
		bones.append(bone)
		names.append(bone_name)
		rests.append(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
	hips = names.find("Hips")
	for i in SPINE.size():
		spine[i] = names.find(SPINE[i])
	for side in SIDES.size():
		legs[side] = _measure_leg(SIDES[side])
	for leg in legs:
		var rest := skeleton.get_bone_global_rest(bones[leg.foot]).basis
		across.append(rest.inverse() * Vector3.RIGHT)
	_hips_at = skeleton.get_bone_rest(bones[hips]).origin
	skeleton = null


func new_pose() -> Pose:
	var pose := Pose.new()
	pose.rotations.assign(rests)
	pose.hips = _hips_at
	return pose
