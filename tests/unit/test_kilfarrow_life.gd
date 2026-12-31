extends "res://tests/test_case.gd"
## Kilfarrow's people, and the ground they and the hero stand on (test_zone_kilfarrow.gd
## has the rest of the town).

const FOLK := preload("res://tools/world/levels/kilfarrow_folk.gd")
const ZONE := "res://scenes/zones/act3/kilfarrow.tscn"
const LAYOUT := "res://data/world/levels/act3/kilfarrow.json"


func _load_zone() -> Node3D:
	var scene: PackedScene = load_once(ZONE)
	assert_not_null(scene, "zone scene should load")
	var zone: Node3D = scene.instantiate()
	tree.root.add_child(zone)
	return zone


func _ready_nav(zone: Node3D, spawn: Vector3) -> RID:
	# The region joins the map a few iterations after it enters the tree, built
	# in the background: wait until the spawn has navmesh under it.
	var map := zone.get_world_3d().navigation_map
	var ground := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var on_mesh := Vector3.ZERO
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			# The map may still hold the last test's zone for a frame or two.
			if NavigationServer3D.map_get_closest_point_owner(map, spawn) == ground:
				on_mesh = NavigationServer3D.map_get_closest_point(map, spawn)
				break
	assert_true(
		on_mesh.distance_to(spawn) < 1.0, "spawn should be on the navmesh, got %s" % on_mesh
	)
	return map


func test_nothing_underfoot_catches_the_hero() -> void:
	# To the exit and back, the waypoint and every keeper, at the ditch and round every edge.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var faults := await ZoneRoute.faults_underfoot(zone, zone.get_world_3d().navigation_map, layout)
	assert_true(faults.is_empty(), "\n".join(faults))
	var inside := ZoneRoute.ground_inside_solids(zone)
	assert_true(inside.is_empty(), "walkable ground inside stone at %s" % [inside.slice(0, 5)])
	zone.free()


func test_no_dodge_beside_the_gate_traps_the_hero() -> void:
	## #273: the navmesh ran on inside the gate tower's west pier, and whoever stood there
	## could dodge out behind the houses, from where no way led back.
	var zone := _load_zone()
	var spawn: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var map: RID = await _ready_nav(zone, spawn)
	var hero: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	hero.set_process_input(false)
	tree.root.add_child(hero)
	# The same steps, four times as many of them in a second, or this takes half a minute.
	var ticks := Engine.physics_ticks_per_second
	var most := Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = ticks * 4
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 16
	var moved := 0
	for dodge: String in ["warrior_leap", "ranger_dash", "mage_blink"]:
		hero.dodge_data = load("res://data/dodges/%s.tres" % dodge)
		for i in range(10):
			var beside := Vector3(66.2 + 0.4 * (i % 3), 2.8, lerpf(-79.5, -76.0, i / 9.0))
			var at := NavigationServer3D.map_get_closest_point(map, beside)
			var west := PI + (i % 5 - 2) * 0.35
			hero.global_position = at + Vector3.UP * 0.05
			hero.velocity = Vector3.ZERO
			hero.dodge.reset()
			hero.forget_orders()
			for k in range(4):
				await tree.physics_frame
			hero.start_dodge(Vector3(cos(west), 0, sin(west)), 1.0 / ticks)
			for k in range(roundi(ticks * 0.8)):
				await tree.physics_frame
			var end := hero.global_position
			moved += int(end.distance_to(at) > 0.5)
			var near := NavigationServer3D.map_get_closest_point(map, end)
			var off := Vector2(near.x - end.x, near.z - end.z).length()
			assert_true(off < 1.5, "%s from %s ends %.1f m off, at %s" % [dodge, at, off, end])
	Engine.physics_ticks_per_second = ticks
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = most
	assert_true(moved > 10, "the dodges did carry him, %d of 30" % moved)
	hero.free()
	zone.free()


func _shaded(zone: Node3D, at: Vector3) -> bool:
	## A corner of one of the town's shadow meshes hangs over this spot, at chest height.
	for n in zone.get_node("Shade").get_children():
		var shade := n as MeshInstance3D
		if not shade.mesh.get_aabb().grow(0.1).has_point(at + Vector3.UP * 0.5):
			continue
		var points: PackedVector3Array = shade.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p in points:
			var up := p.y - at.y
			if up > 0.4 and up < 1.6 and Vector2(p.x - at.x, p.z - at.z).length() < 0.6:
				return shade.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return false


func test_the_people_are_at_their_work() -> void:
	## Each has a look, a plain copy to cast the shadow, and a trade that few share.
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var zone := _load_zone()
	var trades := {}
	var keepers: Array = layout["town"]["services"].filter(
		func(s: Dictionary) -> bool: return s.has("look")
	)
	await tree.physics_frame  # until then a node has no global transform
	assert_eq(keepers.size(), 4, "every open service has its keeper; the chest keeps itself")
	for f in layout["town"]["folk"] + keepers:
		assert_true(FOLK.TOWN_LOOKS.has(f["look"]), "%s has a look" % f["id"])
		var does: String = FOLK.TOWN_LOOKS[f["look"]]["does"]
		trades[does] = trades.get(does, 0) + 1
		var body := zone.get_node("Folk/%s/Mesh" % f["id"]) as MeshInstance3D
		var drawn: int = body.mesh.surface_get_array_index_len(0) / 3
		assert_true(drawn < 9000, "%s is %d triangles" % [f["id"], drawn])
		# Their shadows are thrown patch by patch, with those of the things round them.
		assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_true(_shaded(zone, body.global_position), "%s throws a shadow" % f["id"])
	assert_true(trades.size() >= 15, "%d trades" % trades.size())
	assert_true(trades.values().max() <= 3, "no trade fills the town: %s" % trades)
	zone.free()


func test_the_wet_street_mirrors_the_cooking_fire() -> void:
	## Flames are see-through, so the mirror has to be told where each one burns.
	var zone := _load_zone()
	await tree.physics_frame
	var fire: Node3D = null
	for n in zone.find_children("Flame_cook_fire*", "MeshInstance3D", true, false):
		fire = n as Node3D
	assert_not_null(fire, "the refugees' fire burns")
	var mirror: ShaderMaterial = load("res://scenes/zones/act3/kilfarrow/street_mirror.res")
	var feet: PackedVector4Array = mirror.get_shader_parameter("flame_foot")
	var forms: PackedVector4Array = mirror.get_shader_parameter("flame_form")
	var quad := ((fire as MeshInstance3D).mesh as QuadMesh).size
	var found := false
	for i in range(feet.size()):
		var foot := Vector3(feet[i].x, feet[i].y, feet[i].z)
		if feet[i].w > 0.5 and foot.distance_to(fire.global_position) < 0.01:
			found = Vector2(forms[i].x, forms[i].y).is_equal_approx(quad) and forms[i].w > 0.0
	assert_true(found, "the same flame, in the same place, in the puddle")
	zone.free()
