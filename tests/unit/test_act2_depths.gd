extends "res://tests/test_case.gd"
## Act 2: what lies past the near edge of a cave's floor (tools/world/levels/
## cave_depths.gd) is a picture and nothing more. It hides nobody, stops nobody, lies
## off every floor and throws no shadow. And on Slieve Morne the cut sods stay off the
## ground where the hero fights.

const CAVES: Array[String] = ["ember_mines", "barrowdeep"]
const LAYOUT := "res://data/world/levels/act2/%s.json"
const ZONE := "res://scenes/zones/act2/%s.tscn"
## No stone of a ledge lies nearer than this to ground a hero can stand on (m).
const OFF_FLOOR := 1.0
## Metres kept from the open hill over the barrow.
const HILL_CLEAR := 6.0
## A lamp this strong casts shadows (shared contract), and those are for fights.
const SHADOWLESS := 2.0
## The black over the caves, and how far off the floor a wall's back edge lies (m).
const ROOF_BLACK := 0.01
const BACK_EDGE := 3.6
## The shore's stones stay this near to the water, up and sideways (m).
const SHORE_WIDE := 2.0


func _load(zone: String) -> Node3D:
	var scene: PackedScene = load_once(ZONE % zone)
	assert_not_null(scene, "%s should load" % zone)
	var node: Node3D = scene.instantiate()
	tree.root.add_child(node)
	return node


func _layout(zone: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % zone))


func _map(zone: Node3D) -> RID:
	var at: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map := zone.get_world_3d().navigation_map
	for i in range(300):
		await tree.physics_frame
		# The map may still hold the zone before this one: wait for floor at this spawn.
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, at).distance_to(at) < 2.0:
				break
	return map


func _ledges(zone: Node3D) -> Array[Node]:
	return zone.find_children("Ledge_*", "MeshInstance3D", true, false)


func test_the_drop_is_only_a_picture() -> void:
	for name in CAVES:
		var zone := _load(name)
		var depths := zone.find_child("Depths", true, false)
		assert_not_null(depths, "%s has its drop" % name)
		if depths != null:
			assert_true(_ledges(zone).size() > 30, "%s: %d pieces" % [name, _ledges(zone).size()])
			assert_true(depths.find_children("*", "CollisionObject3D", true, false).is_empty())
			for part: GeometryInstance3D in depths.find_children(
				"*", "GeometryInstance3D", true, false
			):
				assert_eq(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		zone.free()


func test_no_ledge_lies_on_a_floor_or_hides_one() -> void:
	for name in CAVES:
		var zone := _load(name)
		var map: RID = await _map(zone)
		var near := 0
		var looked := 0
		for part: MeshInstance3D in _ledges(zone):
			var corners := part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for i in range(0, corners.size(), 31):
				var at: Vector3 = part.global_transform * corners[i]
				var floor_at := NavigationServer3D.map_get_closest_point(map, at)
				looked += 1
				near += int(Vector2(at.x - floor_at.x, at.z - floor_at.z).length() < OFF_FLOOR)
		assert_true(looked > 5000, "%s: %d corners" % [name, looked])
		assert_eq(near, 0, "%s: corners on or beside a floor" % name)
		var way := ZoneWay.path(zone, map)
		assert_true(way.size() > 2, "%s has a way through" % name)
		var depths := zone.find_child("Depths", true, false)
		var sight := ZoneSight.new(zone, [String(zone.get_path_to(depths))])
		for at in way:
			# At his heels: the ground he walks on must show too.
			assert_true(
				sight.blocker(at + Vector3.UP * 0.1) == null, "%s: hidden at %s" % [name, at]
			)
		zone.free()


func test_no_ledge_runs_out_over_the_lit_hill() -> void:
	# A ledge's back ends in black. On the turf over the barrow that was a hard black patch.
	var hill: Array = _layout("barrowdeep")["underground"]["open_hill"]
	var zone := _load("barrowdeep")
	var nearest := INF
	for part: MeshInstance3D in _ledges(zone):
		for v: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at := part.global_transform * v
			nearest = minf(nearest, Vector2(at.x - hill[0], -at.z - hill[1]).length())
	assert_true(nearest > float(hill[2]) + HILL_CLEAR, "%.1f m from its middle" % nearest)
	zone.free()


func test_the_dark_over_a_wall_takes_on_the_hill() -> void:
	# A wall's black top ran out over the pale rock round the barrow and ended there in a
	# hard black edge (#458).
	var hill: Array = _layout("barrowdeep")["underground"]["open_hill"]
	var middle := Vector3(hill[0], 0.0, -hill[1])
	var zone := _load("barrowdeep")
	var map: RID = await _map(zone)
	var looked := 0
	var black := 0
	for part: MeshInstance3D in zone.find_children("Wall_*", "MeshInstance3D", true, false):
		var box := part.global_transform * part.get_aabb()
		if (box.get_center() - middle).length() > float(hill[2]) + 30.0:
			continue
		var parts := part.mesh.surface_get_arrays(0)
		var corners := parts[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var tones := parts[Mesh.ARRAY_COLOR] as PackedColorArray
		for i in range(corners.size()):
			var at := part.global_transform * corners[i]
			if Vector2(at.x - middle.x, at.z - middle.z).length() > float(hill[2]) + HILL_CLEAR:
				continue
			var floor_at := NavigationServer3D.map_get_closest_point(map, at)
			if Vector2(at.x - floor_at.x, at.z - floor_at.z).length() < BACK_EDGE:
				continue
			looked += 1
			black += int(tones[i].get_luminance() < ROOF_BLACK * 1.3)
	assert_true(looked > 20, "%d corners at the back" % looked)
	assert_eq(black, 0, "black corners out on the pale rock")
	zone.free()


func test_no_shore_stone_hangs_over_a_wall() -> void:
	# Where a wall rises out of a pool, the shore's ring of stones ran up over its black
	# top, and the stones hung in the dark there (#458).
	for name in CAVES:
		var zone := _load(name)
		var levels: Array[AABB] = []
		for water: MeshInstance3D in zone.get_node("Water").get_children():
			levels.append((water.global_transform * water.get_aabb()).grow(SHORE_WIDE))
		var stones := zone.find_child("ShoreStones", true, false) as MeshInstance3D
		var high := 0
		var corners := stones.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		for corner in corners:
			var at := stones.global_transform * corner
			high += int(not levels.any(func(box: AABB) -> bool: return box.has_point(at)))
		assert_true(corners.size() > 1000, "%s: %d corners" % [name, corners.size()])
		assert_eq(high, 0, "%s: corners high over the water" % name)
		zone.free()


func test_every_far_lamp_burns_and_casts_no_shadow() -> void:
	for name in CAVES:
		var layout := _layout(name)
		var lamps: Array = layout["landmarks"].filter(
			func(lm: Dictionary) -> bool: return lm["kind"] == "deep_lamp"
		)
		assert_eq(lamps.size(), 4, "%s: four lamps burn below" % name)
		var zone := _load(name)
		for lm: Dictionary in lamps:
			assert_not_null(zone.find_child("LM_%s" % lm["id"], true, false), lm["id"])
			var lights: Array = layout["lights"].filter(
				func(light: Dictionary) -> bool: return light["pos"] == lm["pos"]
			)
			assert_eq(lights.size(), 1, "%s has its light" % lm["id"])
			for light: Dictionary in lights:
				assert_true(light["energy"] < SHADOWLESS, "%s is dim" % lm["id"])
		zone.free()


func test_no_sod_stands_where_he_fights() -> void:
	var zone := _load("slieve_morne")
	var spots: Array = _layout("slieve_morne")["worn_spots"]
	assert_true(spots.size() >= 3, "the turf cutting has its trodden ground")
	var sods := zone.find_child("LM_footed_sods", true, false)
	assert_not_null(sods, "the sods are footed")
	if sods != null:
		var inside := 0
		for mi: MeshInstance3D in sods.find_children("*", "MeshInstance3D", true, false):
			for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var at := mi.global_transform * v
				for q: Array in spots:
					inside += int(Vector2(at.x - q[0], -at.z - q[1]).length() < float(q[2]) * 0.5)
		assert_eq(inside, 0, "corners of sods in the middle of the trodden ground")
	zone.free()
