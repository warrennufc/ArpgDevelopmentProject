class_name MobRig
extends HeroRig
## The bones of a two-legged mob as [HeroRig] knows them, but without fingers, jaw and
## eyes. Those hold one pose, and leaving them out halves the work for every mob in a pack.

const STILL: Array[String] = ["Index", "Little", "Middle", "Ring", "Thumb", "Jaw", "Eye"]

## The bones left out.
var still := PackedStringArray()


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
