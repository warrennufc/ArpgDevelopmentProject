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


## Largest gap in cm, over a few frames of the clip, between the item's surface and
## the nearest finger skin (middle and end joints, thumb left out). A closed fist
## touches the handle; an item floating outside the fist does not.
func finger_gap(clip: String, side: String, item: String, samples := 3) -> float:
	var mesh := scene.find_child(item, true, false) as MeshInstance3D
	var socket := skeleton.find_bone((mesh.get_parent() as BoneAttachment3D).bone_name)
	var faces := mesh.mesh.get_faces()
	var haft_axis := _long_axis(mesh.mesh.get_aabb())
	var skin := _finger_skin(side)
	if skin.is_empty() or faces.is_empty():
		return INF
	var length := player.get_animation(clip).length
	var worst := 0.0
	player.play(clip)
	for i in samples:
		player.seek(length * i / samples, true)
		skeleton.force_update_all_bone_transforms()
		var to_item := (skeleton.get_bone_global_pose(socket) * mesh.transform).affine_inverse()
		var points := PackedVector3Array()
		for vertex: Array in skin:
			var at := Vector3.ZERO
			for influence: Array in vertex:
				at += skeleton.get_bone_global_pose(influence[0]) * influence[1] * influence[2]
			points.append(to_item * at)
		worst = maxf(worst, _surface_gap(points, faces, haft_axis))
	return worst * 100.0


## One entry per finger vertex: a list of [bone, position in that bone, weight].
func _finger_skin(side: String) -> Array:
	var out := []
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if node.skin == null:
			continue
		for surface in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / vertices.size()
			for v in vertices.size():
				var entry := []
				var strongest := ""
				var top := 0.0
				for k in per:
					var weight := weights[v * per + k]
					if weight <= 0.0:
						continue
					var bind := bones[v * per + k]
					var bone := node.skin.get_bind_bone(bind)
					if bone < 0:
						bone = skeleton.find_bone(node.skin.get_bind_name(bind))
					entry.append([bone, node.skin.get_bind_pose(bind) * vertices[v], weight])
					if weight > top:
						top = weight
						strongest = skeleton.get_bone_name(bone)
				if _is_finger(strongest, side):
					out.append(entry)
	return out


static func _is_finger(bone: String, side: String) -> bool:
	return (
		bone.begins_with(side)
		and not bone.contains("Thumb")
		and (bone.ends_with("Intermediate") or bone.ends_with("Distal"))
	)


## Smallest distance from any point to the triangles beside the hand.
static func _surface_gap(
	points: PackedVector3Array, faces: PackedVector3Array, axis: Vector3
) -> float:
	var low := INF
	var high := -INF
	for p in points:
		low = minf(low, p.dot(axis))
		high = maxf(high, p.dot(axis))
	var best := INF
	for f in range(0, faces.size(), 3):
		var a := faces[f]
		var b := faces[f + 1]
		var c := faces[f + 2]
		var from := minf(a.dot(axis), minf(b.dot(axis), c.dot(axis)))
		var to := maxf(a.dot(axis), maxf(b.dot(axis), c.dot(axis)))
		if to < low or from > high:
			continue
		var normal := (b - a).cross(c - a).normalized()
		for p in points:
			if absf((p - a).dot(normal)) < best:
				best = minf(best, _to_triangle(p, a, b, c, normal))
	return best


static func _to_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> float:
	var inside := (
		(b - a).cross(p - a).dot(normal) >= 0.0
		and (c - b).cross(p - b).dot(normal) >= 0.0
		and (a - c).cross(p - c).dot(normal) >= 0.0
	)
	if inside:
		return absf((p - a).dot(normal))
	return minf(
		p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)),
		minf(
			p.distance_to(Geometry3D.get_closest_point_to_segment(p, b, c)),
			p.distance_to(Geometry3D.get_closest_point_to_segment(p, c, a))
		)
	)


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
