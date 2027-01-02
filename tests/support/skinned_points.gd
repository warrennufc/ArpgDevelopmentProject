class_name SkinnedPoints
extends RefCounted
## Where the skin of a posed body really is, for tests: Godot moves it on the graphics
## card only, and a mesh's own points are those of the pose it was made in.

static var _cuts: Dictionary = {}


## One point of a skin and what it hangs on.
class Cut:
	var points := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()


## Every so-manieth point of the drawn skin, in the world.
static func of(body: MeshInstance3D, every := 24) -> PackedVector3Array:
	var skeleton := body.get_node(body.skeleton) as Skeleton3D
	var skin := body.skin
	var turns: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		turns.append(
			(
				skeleton.global_transform
				* skeleton.get_bone_global_pose(bone)
				* skin.get_bind_pose(bind)
			)
		)
	var cut := _cut(body.mesh, every)
	var found := PackedVector3Array()
	for i in cut.points.size():
		var at := Vector3.ZERO
		for k in 4:
			var weight := cut.weights[i * 4 + k]
			if weight > 0.0:
				at += turns[cut.bones[i * 4 + k]] * cut.points[i] * weight
		found.append(at)
	return found


static func _cut(mesh: Mesh, every: int) -> Cut:
	var key := [mesh, every]
	if _cuts.has(key):
		return _cuts[key]
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / points.size()
	var cut := Cut.new()
	for i in range(0, points.size(), every):
		cut.points.append(points[i])
		for k in 4:
			cut.bones.append(bones[i * each + k])
			cut.weights.append(weights[i * each + k])
	_cuts[key] = cut
	return cut
