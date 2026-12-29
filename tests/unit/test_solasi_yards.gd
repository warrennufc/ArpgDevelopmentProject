extends "res://tests/test_case.gd"
## The Solasi quarter's yards, kerbs and trade goods (tools/world/levels/solasi_yards.gd):
## they are there along the whole way, they never stand where the hero walks, and only
## the sun draws their shadows, so they stay cheap.

const ZONE := "res://scenes/zones/act4/solasi_quarter.tscn"
## Render layer 2, which the street lamps leave out of their shadows.
const SMALL_GOODS_LAYER := 2
const CELL := 0.25
## A trade sign or a shutter may hang over the street above this height, in metres.
const HEAD_ROOM := 2.2
const NEAR := 16.0


func _load_zone() -> Node3D:
	var zone: Node3D = (load_once(ZONE) as PackedScene).instantiate()
	tree.root.add_child(zone)
	return zone


func _yards(zone: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in zone.get_node("City").get_children():
		if n is MeshInstance3D and String(n.name).begins_with("Yard_"):
			out.append(n)
	return out


## The ground under the hero's feet: grid cell to height, from the baked navmesh.
func _walkable(zone: Node3D) -> Dictionary:
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var floor_at := {}
	for i in range(nav.get_polygon_count()):
		var poly := nav.get_polygon(i)
		var flat := PackedVector2Array()
		var low := Vector2.INF
		var high := -Vector2.INF
		for v in poly:
			var p := Vector2(verts[v].x, verts[v].z)
			flat.append(p)
			low = low.min(p)
			high = high.max(p)
		var tilt := _plane(verts, poly)
		for y in range(floori(low.y / CELL), ceili(high.y / CELL) + 1):
			for x in range(floori(low.x / CELL), ceili(high.x / CELL) + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x, y) * CELL, flat):
					var on: Variant = tilt.intersects_ray(
						Vector3(x * CELL, 100.0, y * CELL), Vector3.DOWN
					)
					if on != null:
						floor_at[Vector2i(x, y)] = (on as Vector3).y
	return floor_at


func _plane(verts: PackedVector3Array, poly: PackedInt32Array) -> Plane:
	var across := Vector3.ZERO
	for i in range(1, poly.size() - 1):
		var a := verts[poly[0]]
		across += (verts[poly[i + 1]] - a).cross(verts[poly[i]] - a)
	return Plane(across.normalized() * signf(across.y), verts[poly[0]])


func test_no_goods_stand_on_the_way() -> void:
	var zone := _load_zone()
	var floor_at := _walkable(zone)
	assert_true(floor_at.size() > 10000, "the navmesh covers the way, got %d" % floor_at.size())
	var on_floor := 0
	var where := Vector3.ZERO
	for mi in _yards(zone):
		var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p in points:
			var at := mi.transform * p
			var cell := Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))
			if floor_at.has(cell) and at.y < float(floor_at[cell]) + HEAD_ROOM:
				on_floor += 1
				where = at
	assert_eq(on_floor, 0, "goods on the way at plan (%.1f, %.1f)" % [where.x, -where.z])
	zone.free()


func test_every_fight_has_a_worked_yard_in_view() -> void:
	var zone := _load_zone()
	var tops := {}  # 2 m squares that hold something standing, so not only paving
	for mi in _yards(zone):
		var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var low := {}
		for p in points:
			var cell := Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))
			low[cell] = minf(low.get(cell, INF), p.y)
		for p in points:
			var cell := Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))
			if p.y > float(low[cell]) + 0.45:
				tops[cell] = true
	for pack in zone.get_node("Markers/Packs").get_children():
		var at := (pack as Node3D).position
		var found := 0
		for cell: Vector2i in tops:
			if Vector2(at.x, at.z).distance_to((Vector2(cell) + Vector2.ONE * 0.5) * 2.0) < NEAR:
				found += 1
		assert_true(found >= 4, "%s: %d spots with goods in view" % [pack.name, found])
	zone.free()


func test_only_the_sun_draws_the_goods_shadows() -> void:
	var zone := _load_zone()
	var yards := _yards(zone)
	assert_true(yards.size() > 40, "the yards are built, got %d" % yards.size())
	for mi in yards:
		assert_eq(mi.layers, SMALL_GOODS_LAYER, "%s is on the small goods' layer" % mi.name)
	var lamps := 0
	for n in zone.get_node("Lights").get_children():
		if n is OmniLight3D:
			lamps += 1
			var lit := (n as OmniLight3D).light_cull_mask & SMALL_GOODS_LAYER
			assert_true(lit != 0, "%s still lights the goods" % n.name)
			var drawn := (n as OmniLight3D).shadow_caster_mask & SMALL_GOODS_LAYER
			assert_eq(drawn, 0, "%s does not draw them again" % n.name)
	assert_true(lamps > 20, "the lamps are there, got %d" % lamps)
	zone.free()
