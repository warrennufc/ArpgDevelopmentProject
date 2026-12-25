extends RefCounted
## Measures how a character kit holds its weapons, frame by frame, from the
## imported .glb: the handle against the knuckle line, the wrist bend against
## the forearm (relative to the rest pose) and the hand's one-frame turns.
## Used by tests/unit/test_weapon_grips.gd (Design's grip limits on PR 32).

const FPS := 60.0

var scene: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer


## The kit must sit in the scene tree for its AnimationPlayer to pose the skeleton.
func load_kit(path: String, parent: Node) -> bool:
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	scene = packed.instantiate() as Node3D
	parent.add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	player = scene.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return skeleton != null and player != null


func free_kit() -> void:
	if scene != null:
		scene.free()
		scene = null


## Per-frame samples of one clip for one hand and (optionally) the item it holds.
## Returns {"knuckle": [deg], "wrist": [deg], "turn": [deg]}.
func sample(clip: String, side: String, item: String) -> Dictionary:
	var hand := skeleton.find_bone(side + "Hand")
	var lower := skeleton.find_bone(side + "LowerArm")
	var index := skeleton.find_bone(side + "IndexProximal")
	var little := skeleton.find_bone(side + "LittleProximal")
	var middle := skeleton.find_bone(side + "MiddleProximal")
	var rest_hand := skeleton.get_bone_global_rest(hand).basis.orthonormalized()
	var rest_lower := skeleton.get_bone_global_rest(lower).basis.orthonormalized()
	var rest_rel := rest_lower.inverse() * rest_hand
	var hand_axis := (
		rest_hand.inverse()
		* (
			skeleton.get_bone_global_rest(middle).origin
			- skeleton.get_bone_global_rest(hand).origin
		)
	)
	var mesh: MeshInstance3D = null
	var socket := -1
	var haft_local := Vector3.ZERO
	if item != "":
		mesh = scene.find_child(item, true, false) as MeshInstance3D
		socket = skeleton.find_bone((mesh.get_parent() as BoneAttachment3D).bone_name)
		haft_local = _long_axis(mesh.mesh.get_aabb())
	var out := {"knuckle": [], "wrist": [], "turn": []}
	var anim := player.get_animation(clip)
	var frames := int(round(anim.length * FPS))
	var prev := Basis()
	player.play(clip)
	for f in frames + 1:
		player.seek(f / FPS, true)
		skeleton.force_update_all_bone_transforms()
		var h := skeleton.get_bone_global_pose(hand).basis.orthonormalized()
		var lo := skeleton.get_bone_global_pose(lower).basis.orthonormalized()
		var want := lo * rest_rel * hand_axis
		var got := h * hand_axis
		out["wrist"].append(rad_to_deg(want.angle_to(got)))
		if f > 0:
			out["turn"].append(
				rad_to_deg((prev.inverse() * h).get_rotation_quaternion().get_angle())
			)
		prev = h
		if mesh != null:
			var haft := (
				skeleton.get_bone_global_pose(socket).basis * mesh.transform.basis * haft_local
			)
			var knuckles := (
				skeleton.get_bone_global_pose(little).origin
				- skeleton.get_bone_global_pose(index).origin
			)
			var a := rad_to_deg(haft.angle_to(knuckles))
			out["knuckle"].append(minf(a, 180.0 - a))
	return out


static func _long_axis(box: AABB) -> Vector3:
	var s := box.size
	if s.x >= s.y and s.x >= s.z:
		return Vector3.RIGHT
	if s.y >= s.z:
		return Vector3.UP
	return Vector3.BACK


static func peak(values: Array) -> float:
	var m := 0.0
	for v in values:
		m = maxf(m, v)
	return m


## Largest one-frame turn above the clip's own typical (median) frame.
static func turn_excess(turns: Array) -> float:
	var s := turns.duplicate()
	s.sort()
	return peak(turns) - s[s.size() / 2]
