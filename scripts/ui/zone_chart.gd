class_name ZoneChart
extends RefCounted
## The map of the zone the hero is in, drawn from the ground he can walk on, and how much
## of it he has seen. Kept until the game ends, so a zone he comes back to stays known.
## Plan coordinates here are world x and z in metres.

## Metres a cell of the seen-map covers, and how far he sees.
const CELL := 2.0
const SIGHT := 19.0
const MARGIN := 6.0
const EDGE_WIDE := 0.55
## Groups of markers the map shows, and how each is drawn (see [ChartView]).
const MARKS := {
	&"zone_waypoint": "waypoint",
	&"zone_exit": "way_on",
	&"zone_entrance": "way_back",
	&"town_service": "service"
}

static var _kept := {}

var bounds := Rect2()
var ground: ArrayMesh
var edges: ArrayMesh
var seen: ImageTexture
## {"at": Vector2, "kind": String, "name": String}
var marks: Array[Dictionary] = []

var _image: Image
var _last := Vector2.INF


## The chart of a scene, or null where there is no walkable ground to draw.
static func of(scene: Node, key: String) -> ZoneChart:
	if _kept.has(key):
		return _kept[key]
	var regions := scene.find_children("*", "NavigationRegion3D", true, false)
	if scene is NavigationRegion3D:
		regions.push_front(scene)
	var chart := ZoneChart.new()
	var triangles := PackedVector2Array()
	var borders := PackedVector2Array()
	for region: NavigationRegion3D in regions:
		if region.navigation_mesh != null:
			_read(region, triangles, borders)
	if triangles.is_empty():
		return null
	chart._build(triangles, borders)
	chart._find_marks(scene)
	_kept[key] = chart
	return chart


## Adds a region's ground as triangles, and as pairs of points each side that no other
## polygon shares: the line where walking ends.
static func _read(
	region: NavigationRegion3D, triangles: PackedVector2Array, borders: PackedVector2Array
) -> void:
	var mesh := region.navigation_mesh
	var to_world := region.global_transform if region.is_inside_tree() else region.transform
	var points := PackedVector2Array()
	for vertex in mesh.get_vertices():
		var at := to_world * vertex
		points.append(Vector2(at.x, at.z))
	var sides := {}
	for i in mesh.get_polygon_count():
		var polygon := mesh.get_polygon(i)
		for j in polygon.size():
			if j >= 2:
				for corner: int in [polygon[0], polygon[j - 1], polygon[j]]:
					triangles.append(points[corner])
			var side := Vector2i(polygon[j], polygon[(j + 1) % polygon.size()])
			if side.x > side.y:
				side = Vector2i(side.y, side.x)
			sides[side] = sides.get(side, 0) + 1
	for side: Vector2i in sides:
		if sides[side] == 1:
			borders.append(points[side.x])
			borders.append(points[side.y])


func _build(triangles: PackedVector2Array, borders: PackedVector2Array) -> void:
	bounds = Rect2(triangles[0], Vector2.ZERO)
	for point in triangles:
		bounds = bounds.expand(point)
	bounds = bounds.grow(MARGIN)
	ground = _mesh(triangles)
	var strips := PackedVector2Array()
	for i in range(0, borders.size(), 2):
		var along := (borders[i + 1] - borders[i]).normalized()
		var a := borders[i] - along * EDGE_WIDE * 0.4
		var b := borders[i + 1] + along * EDGE_WIDE * 0.4
		var aside := along.orthogonal() * EDGE_WIDE / 2.0
		strips.append_array([a - aside, b - aside, b + aside, a - aside, b + aside, a + aside])
	edges = _mesh(strips)
	_image = Image.create_empty(
		ceili(bounds.size.x / CELL), ceili(bounds.size.y / CELL), false, Image.FORMAT_L8
	)
	bounds.size = Vector2(_image.get_size()) * CELL
	seen = ImageTexture.create_from_image(_image)


static func _mesh(points: PackedVector2Array) -> ArrayMesh:
	var made := ArrayMesh.new()
	if points.is_empty():
		return made
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	made.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES
	)
	return made


func _find_marks(scene: Node) -> void:
	if not scene.is_inside_tree():
		return
	for group: StringName in MARKS:
		for marker in scene.get_tree().get_nodes_in_group(group):
			if marker is Node3D and scene.is_ancestor_of(marker):
				var at := (marker as Node3D).global_position
				var name := String(marker.get_meta(&"service", "")).capitalize()
				marks.append({"at": Vector2(at.x, at.z), "kind": MARKS[group], "name": name})


## Uncovers what he sees from here. Only looks again after a metre.
func see_from(at: Vector2) -> void:
	if at.distance_to(_last) < 1.0:
		return
	_last = at
	var middle := (at - bounds.position) / CELL
	var reach := SIGHT / CELL
	for x in range(floori(middle.x - reach), ceili(middle.x + reach) + 1):
		for y in range(floori(middle.y - reach), ceili(middle.y + reach) + 1):
			if x < 0 or y < 0 or x >= _image.get_width() or y >= _image.get_height():
				continue
			var far := middle.distance_to(Vector2(x + 0.5, y + 0.5)) / reach
			var clear := clampf((1.0 - far) * 4.0, 0.0, 1.0)
			if clear > _image.get_pixel(x, y).r:
				_image.set_pixel(x, y, Color(clear, clear, clear))
	seen.update(_image)


func is_seen(at: Vector2) -> bool:
	var cell := Vector2i((at - bounds.position) / CELL)
	if not Rect2i(Vector2i.ZERO, _image.get_size()).has_point(cell):
		return false
	return _image.get_pixelv(cell).r > 0.4
