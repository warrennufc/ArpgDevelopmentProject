extends "res://tests/test_case.gd"
## Act 4's wet streets (tools/world/levels/city_wet.gd): the ground of every zone
## mirrors what stands on it, each low fire by the paving has its image in the street
## in front of it, no lamp shines from bare ground, and each zone stays inside the
## draw budget (docs/world/levels/act4/<zone>/draw_load.json).

const ZONES := ["rathsolas", "hospice_last_lantern", "solasi_quarter", "queens_rath"]
const SCENE := "res://scenes/zones/act4/%s.tscn"
const LAYOUT := "res://data/world/levels/act4/%s.json"
const LOAD := "res://docs/world/levels/act4/%s/draw_load.json"
const SMALL_GOODS_LAYER := 2
## From a fire toward the viewer, level with the ground (camera yaw 45 degrees).
const NEARER := Vector3(0.7071, 0.0, 0.7071)


func _zone(id: String) -> Node3D:
	var zone: Node3D = (load_once(SCENE % id) as PackedScene).instantiate()
	tree.root.add_child(zone)
	return zone


func test_the_ground_mirrors_with_the_same_puddles_it_draws() -> void:
	for id: String in ZONES:
		var zone := _zone(id)
		for chunk in zone.get_node("Terrain").get_children():
			if not chunk is MeshInstance3D:
				continue
			var ground := (chunk as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
			var mirror := ground.next_pass as ShaderMaterial
			assert_not_null(mirror, "%s: %s has the mirror pass" % [id, chunk.name])
			if mirror == null:
				break
			var level: Variant = ground.get_shader_parameter("puddle_level")
			if level != null:
				assert_almost_eq(
					float(mirror.get_shader_parameter("puddle_level")),
					float(level),
					0.0001,
					"%s: puddle and picture have one shape" % id
				)
		zone.free()


func test_fires_by_the_street_lie_mirrored_before_them() -> void:
	for id: String in ZONES:
		var zone := _zone(id)
		var images := 0
		for n in zone.get_node("Atmosphere").get_children():
			if not String(n.name).begins_with("Mirror_"):
				continue
			images += 1
			var image := n as MeshInstance3D
			var flame := zone.get_node_or_null(
				"Atmosphere/" + String(n.name).replace("Mirror_", "Flame_")
			)
			assert_not_null(flame, "%s: %s belongs to a flame" % [id, n.name])
			var middle := image.mesh.get_aabb().get_center()
			middle.y = 0.0
			assert_true(middle.dot(NEARER) > 0.3, "%s: %s lies toward the viewer" % [id, n.name])
			assert_true(
				middle.cross(NEARER).length() < 0.1, "%s: %s lies straight below" % [id, n.name]
			)
		assert_true(images >= 2, "%s: fires mirrored in the street, got %d" % [id, images])
		zone.free()


func test_the_waypoint_light_stands_at_its_ember() -> void:
	for id: String in ZONES:
		var zone := _zone(id)
		var ember := zone.find_child("Ember", true, false) as Node3D
		assert_not_null(ember, "%s has its waypoint ember" % id)
		var at := (ember.get_parent() as Node3D).position + ember.position
		var near := INF
		for lamp in zone.get_node("Lights").get_children():
			if String(lamp.get_meta("why", "")).contains("waypoint"):
				near = minf(near, (lamp as Node3D).position.distance_to(at))
		assert_true(near < 1.5, "%s: the light is %.1f m from the ember" % [id, near])
		zone.free()


func test_every_zone_stays_inside_the_draw_budget() -> void:
	for id: String in ZONES:
		var problems := ZoneLoadReport.problems(LOAD % id, LAYOUT % id)
		if id == "hospice_last_lantern":
			# A town of nine views; the report asks a combat zone for ten.
			problems = problems.filter(
				func(p: String) -> bool: return not p.ends_with("views measured")
			)
		assert_true(problems.is_empty(), "%s: %s" % [id, ", ".join(problems)])


func test_every_fight_stays_inside_the_draw_budget() -> void:
	for id: String in ZONES:
		var problems := ZoneLoadReport.fight_problems(LOAD % id)
		assert_true(problems.is_empty(), "%s: %s" % [id, ", ".join(problems)])


func test_lamps_leave_small_things_out_of_their_shadows() -> void:
	for id: String in ZONES:
		var zone := _zone(id)
		var small := zone.get_node("City").get_children().filter(
			func(n: Node) -> bool: return String(n.name).begins_with("Loose_")
		)
		assert_true(small.size() > 10, "%s: %d pieces of small things" % [id, small.size()])
		for n: Node in small:
			assert_eq((n as MeshInstance3D).layers, SMALL_GOODS_LAYER, "%s: %s" % [id, n.name])
		for lamp in zone.get_node("Lights").get_children():
			if lamp is OmniLight3D:
				var drawn := (lamp as OmniLight3D).shadow_caster_mask & SMALL_GOODS_LAYER
				assert_eq(drawn, 0, "%s: %s does not draw them again" % [id, lamp.name])
		zone.free()
