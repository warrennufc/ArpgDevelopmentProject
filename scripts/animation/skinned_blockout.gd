class_name SkinnedBlockout
extends RefCounted
## Builds one skinned mesh out of tubes, slabs and strips, for PLACEHOLDER
## creature bodies. Tubes share their rings between two bones at a joint, so
## knees and necks bend as one surface instead of falling into sausages.

const SIDES := 10

var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _faces := PackedInt32Array()


## A closed tube through centres. sizes are half width (along side) and half
## depth; bones gives two bone ids per ring and blends the share of the second.
func add_tube(
	centres: PackedVector3Array,
	sizes: PackedVector2Array,
	side: Vector3,
	bones: PackedInt32Array,
	blends: PackedFloat32Array,
	colors: PackedColorArray
) -> void:
	var first := _points.size()
	var count := centres.size()
	for i in count:
		var before := centres[maxi(i - 1, 0)]
		var after := centres[mini(i + 1, count - 1)]
		var along := (after - before).normalized()
		var across := (side - along * side.dot(along)).normalized()
		var deep := along.cross(across)
		for s in SIDES:
			var angle := TAU * s / SIDES
			var out := across * (cos(angle) * sizes[i].x) + deep * (sin(angle) * sizes[i].y)
			_add_point(centres[i] + out, colors[i], bones[i * 2], bones[i * 2 + 1], blends[i])
	for i in count - 1:
		for s in SIDES:
			var a := first + i * SIDES + s
			var b := first + i * SIDES + (s + 1) % SIDES
			_faces.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	_cap(first, centres[0], colors[0], bones[0], false)
	var last := count - 1
	_cap(first + last * SIDES, centres[last], colors[last], bones[last * 2 + 1], true)


## A tube on one bone.
func add_rod(
	centres: PackedVector3Array, sizes: PackedVector2Array, side: Vector3, bone: int, color: Color
) -> void:
	var count := centres.size()
	var bones := PackedInt32Array()
	bones.resize(count * 2)
	bones.fill(bone)
	var blends := PackedFloat32Array()
	blends.resize(count)
	var colors := PackedColorArray()
	colors.resize(count)
	colors.fill(color)
	add_tube(centres, sizes, side, bones, blends, colors)


## A box with hard edges.
func add_slab(place: Transform3D, size: Vector3, bone: int, color: Color) -> void:
	var half := size * 0.5
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = way
			var v := out.cross(u)
			var first := _points.size()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at := (out + u * corner.x + v * corner.y) * half
				_add_point(place * at, color, bone, bone, 0.0)
			_faces.append_array([first, first + 2, first + 1, first, first + 3, first + 2])


## An eye, barnacle or knuckle.
func add_ball(centre: Vector3, size: Vector3, bone: int, color: Color) -> void:
	var centres := PackedVector3Array()
	var sizes := PackedVector2Array()
	for i in 6:
		var angle := PI * (i + 0.35) / 5.7
		centres.append(centre + Vector3.UP * (cos(angle) * size.y))
		sizes.append(Vector2(size.x, size.z) * sin(angle))
	add_rod(centres, sizes, Vector3.RIGHT, bone, color)


func build(material: Material) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(_points.size())
	for i in range(0, _faces.size(), 3):
		var a := _points[_faces[i]]
		var face := (_points[_faces[i + 2]] - a).cross(_points[_faces[i + 1]] - a)
		for k in 3:
			normals[_faces[i + k]] += face
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	arrays[Mesh.ARRAY_INDEX] = _faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh


func triangle_count() -> int:
	return _faces.size() / 3


func _add_point(at: Vector3, color: Color, bone: int, other: int, blend: float) -> void:
	_points.append(at)
	_colors.append(color)
	_bones.append_array([bone, other, 0, 0])
	_weights.append_array([1.0 - blend, blend, 0.0, 0.0])


func _cap(ring: int, centre: Vector3, color: Color, bone: int, end: bool) -> void:
	var middle := _points.size()
	_add_point(centre, color, bone, bone, 0.0)
	for s in SIDES:
		var a := ring + s
		var b := ring + (s + 1) % SIDES
		_faces.append_array([b, a, middle] if end else [a, b, middle])
