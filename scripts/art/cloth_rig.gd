class_name ClothRig
extends SpringBoneSimulator3D
## Makes Emberfall cloth hang and swing: skirts, robes, mantles and hoods.
##
## Add as a child of a character's Skeleton3D. It finds the cloth chains the
## art pipeline adds to every kit (Skirt<Dir>1..3 on Hips, Cape<Side>1..4 on
## UpperChest; see docs/art/character-rig-standard.md) and adds leg and body
## colliders so cloth falls over the legs instead of through them.

const SKIRT_DIRS: Array[String] = [
	"Front", "FrontLeft", "Left", "BackLeft", "Back", "BackRight", "Right", "FrontRight"
]
const CAPE_SIDES: Array[String] = ["Left", "Right"]

@export var skirt_stiffness := 2.4
@export var skirt_drag := 0.6
@export var cape_stiffness := 1.2
@export var cape_drag := 0.45
@export var gravity_strength := 1.0
@export var joint_radius := 0.03


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var chains: Array = []
	for d in SKIRT_DIRS:
		if sk.find_bone("Skirt%s1" % d) >= 0:
			chains.append(["Skirt%s1" % d, "Skirt%s3" % d, skirt_stiffness, skirt_drag])
	for s in CAPE_SIDES:
		if sk.find_bone("Cape%s1" % s) >= 0:
			chains.append(["Cape%s1" % s, "Cape%s4" % s, cape_stiffness, cape_drag])
	setting_count = chains.size()
	for i in chains.size():
		var c: Array = chains[i]
		set_root_bone_name(i, c[0])
		set_end_bone_name(i, c[1])
		set_extend_end_bone(i, true)
		set_end_bone_length(i, 0.08)
		set_stiffness(i, c[2])
		set_drag(i, c[3])
		set_gravity(i, gravity_strength)
		set_radius(i, joint_radius)
	_add_capsule(sk, "Hips", 0.15, 0.0)
	_add_capsule(sk, "Spine", 0.14, 0.0)
	_add_capsule(sk, "Chest", 0.15, 0.0)
	for side in ["Left", "Right"]:
		_add_capsule(sk, side + "UpperLeg", 0.085, 0.0)
		_add_capsule(sk, side + "LowerLeg", 0.06, 0.0)


func _add_capsule(sk: Skeleton3D, bone: String, radius: float, extra: float) -> void:
	var b := sk.find_bone(bone)
	if b < 0:
		return
	var length := 0.1
	for child in sk.get_bone_children(b):
		length = sk.get_bone_rest(child).origin.length()
		break
	var cap := SpringBoneCollisionCapsule3D.new()
	cap.bone_name = bone
	cap.radius = radius
	cap.height = length + radius * 2.0 + extra
	cap.position_offset = Vector3(0, length * 0.5, 0)
	add_child(cap)
