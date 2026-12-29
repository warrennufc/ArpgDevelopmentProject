class_name MultiMeshPlaces
extends RefCounted
## Where each piece of a MultiMesh stands, read from its saved buffer.
##
## Tests run without a renderer, and there MultiMesh.get_instance_transform() gives the
## same empty answer for every piece (zeros, or the identity). A test that reads places
## that way checks one spot many times and cannot fail for the right reason (#311).
## The buffer is saved with the scene, so it is the same with and without a renderer.


## Floats per piece: 12 for the place, and 4 more each for a colour and for custom data.
static func stride(many: MultiMesh) -> int:
	return many.buffer.size() / maxi(many.instance_count, 1)


## Piece `i`, as the MultiMesh holds it (in the space of its MultiMeshInstance3D).
static func transform_of(many: MultiMesh, i: int) -> Transform3D:
	var rows := many.buffer
	var k := i * stride(many)
	return Transform3D(
		Vector3(rows[k], rows[k + 4], rows[k + 8]),
		Vector3(rows[k + 1], rows[k + 5], rows[k + 9]),
		Vector3(rows[k + 2], rows[k + 6], rows[k + 10]),
		Vector3(rows[k + 3], rows[k + 7], rows[k + 11])
	)


## Where piece `i` stands.
static func place_of(many: MultiMesh, i: int) -> Vector3:
	var k := i * stride(many)
	return Vector3(many.buffer[k + 3], many.buffer[k + 7], many.buffer[k + 11])


## Where every piece stands. Empty if the MultiMesh has no saved places.
static func places(many: MultiMesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	if stride(many) < 12:
		return out
	for i in range(many.instance_count):
		out.append(place_of(many, i))
	return out


## Where every piece of every MultiMeshInstance3D under `root` whose name fits `pattern`
## stands, in the world.
static func in_world(root: Node, pattern: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for n in root.find_children(pattern, "MultiMeshInstance3D", true, false):
		var holder := n as MultiMeshInstance3D
		for at in places(holder.multimesh):
			out.append(holder.global_transform * at)
	return out
