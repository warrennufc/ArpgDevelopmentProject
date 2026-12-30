class_name ClothRig
extends SpringBoneSimulator3D
## Makes Emberfall cloth hang and swing: skirts, robes, mantles and hoods.
##
## Add as a child of a character's Skeleton3D. It finds the cloth chains the
## art pipeline adds to every kit (Skirt<Dir>1..3 on Hips, Cape<Side>1..4 on
## UpperChest, and Hair1..4 on Head for heroes with a long tail of hair; see
## docs/art/character-rig-standard.md) and adds leg and body colliders so cloth
## falls over the legs instead of through them.

const SKIRT_DIRS: Array[String] = [
	"Front", "FrontLeft", "Left", "BackLeft", "Back", "BackRight", "Right", "FrontRight"
]
const CAPE_SIDES: Array[String] = ["Left", "Right"]

## The upper back's capsules: radius as a share of chest height, and how far in
## front of the resting hair their rear face sits, in metres.
const BACK_RADIUS := 0.3
const BACK_GAP := 0.01
## Radii of the ball for the skull and the one for the jaw, in metres, and how far
## the skull's stays in front of where the hair is tied.
const SKULL := 0.085
const JAW := 0.06
const TIE_GAP := 0.02
## Radius of the neck, and how far each wall behind it is turned to its side.
const NECK := 0.05
const GUARD_ANGLE := deg_to_rad(25.0)

@export var skirt_stiffness := 2.4
@export var skirt_drag := 0.7
@export var cape_stiffness := 1.2
@export var cape_drag := 0.45
@export var hair_stiffness := 5.0
@export var hair_drag := 0.4
## A tail of hair is heavy: at the cloth's own gravity it stood out level like a stick
## whenever its owner ran backwards, right across the face, and then lay round her neck.
## Drag is what the wind takes hold of; stiffness brings it back behind her. All three are high
## together: with less of each she trailed the same way, but the tail whipped, and more so the
## more frames a second were drawn.
@export var hair_gravity := 5.0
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
	var hair := sk.find_bone("Hair1") >= 0
	if hair:
		chains.append(["Hair1", "Hair4", hair_stiffness, hair_drag])
	setting_count = chains.size()
	for i in chains.size():
		var c: Array = chains[i]
		set_root_bone_name(i, c[0])
		set_end_bone_name(i, c[1])
		set_extend_end_bone(i, true)
		set_end_bone_length(i, 0.08)
		set_stiffness(i, c[2])
		set_drag(i, c[3])
		set_gravity(i, hair_gravity if c[0] == "Hair1" else gravity_strength)
		set_radius(i, joint_radius)
	_add_capsule(sk, "Hips", 0.15, 0.0)
	_add_capsule(sk, "Spine", 0.14, 0.0)
	_add_capsule(sk, "Chest", 0.15, 0.0)
	if hair:
		_add_capsule(sk, "Neck", NECK, 0.0)
		_add_back(sk)
		_add_head(sk)
	for side in ["Left", "Right"]:
		if hair:
			_add_capsule(sk, side + "Shoulder", 0.06, 0.0)
			_add_capsule(sk, side + "UpperArm", 0.055, 0.0)
		_add_capsule(sk, side + "UpperLeg", 0.1, 0.0)
		_add_capsule(sk, side + "LowerLeg", 0.08, 0.0)
	if hair:
		_add_guard(sk)  # last, so nothing pushes the tail back through them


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


## The upper back as three upright capsules side by side, so a long tail of hair
## slides over it. One round capsule let the tail sink in beside the spine. Their
## rear face sits just in front of where the tail hangs at rest.
func _add_back(sk: Skeleton3D) -> void:
	var chest := sk.find_bone("UpperChest")
	var neck := sk.find_bone("Neck")
	var tip := sk.find_bone("Hair4")
	if chest < 0 or neck < 0 or tip < 0:
		return
	var rest := sk.get_bone_global_rest(chest)
	var low := rest.origin
	var high := sk.get_bone_global_rest(neck).origin
	var radius := (high.y - low.y) * BACK_RADIUS
	var rear := sk.get_bone_global_rest(tip).origin.z + BACK_GAP
	for side: float in [-1.0, 0.0, 1.0]:
		var middle := Vector3(side * radius, (low.y + high.y) * 0.5 - radius * 0.5, rear + radius)
		var cap := SpringBoneCollisionCapsule3D.new()
		cap.bone_name = "UpperChest"
		cap.radius = radius
		cap.height = high.y - low.y + radius
		cap.position_offset = rest.affine_inverse() * middle
		cap.rotation_offset = rest.basis.get_rotation_quaternion().inverse()
		add_child(cap)


## Skull and jaw, so a tail blown forward goes round the face and not through it.
func _add_head(sk: Skeleton3D) -> void:
	var head := sk.find_bone("Head")
	if head < 0:
		return
	var rest := sk.get_bone_global_rest(head)
	var tie := sk.get_bone_global_rest(sk.find_bone("Hair1")).origin
	var skull := tie + Vector3(0.0, 0.0, TIE_GAP + SKULL)
	var jaw := Vector3(0.0, rest.origin.y, rest.origin.z + JAW * 0.5)
	for ball: Array in [[skull, SKULL], [jaw, JAW]]:
		var round_part := SpringBoneCollisionSphere3D.new()
		round_part.bone_name = "Head"
		round_part.radius = ball[1]
		round_part.position_offset = rest.affine_inverse() * (ball[0] as Vector3)
		add_child(round_part)


## Two walls behind the neck, meeting in a blunt corner like the back of a chair. The nod of
## her head carries the tail past a ball or a capsule between two frames, and it was then
## pushed out in front of her throat. Nothing gets past a wall: they lead the tail back
## behind her. A wall has no end, so the other cloth leaves them out.
func _add_guard(sk: Skeleton3D) -> void:
	var neck := sk.find_bone("Neck")
	if neck < 0:
		return
	var turn := sk.get_bone_global_rest(neck).basis.get_rotation_quaternion().inverse()
	for side: float in [-1.0, 1.0]:
		var back := Vector3.FORWARD.rotated(Vector3.UP, side * GUARD_ANGLE)
		var wall := SpringBoneCollisionPlane3D.new()
		wall.bone_name = "Neck"
		wall.position_offset = turn * back * NECK
		wall.rotation_offset = turn * Quaternion(Vector3.UP, back)
		add_child(wall)
		for i in setting_count:
			if get_root_bone_name(i) != "Hair1":
				set_exclude_collision_count(i, get_exclude_collision_count(i) + 1)
				set_exclude_collision_path(i, get_exclude_collision_count(i) - 1, get_path_to(wall))
