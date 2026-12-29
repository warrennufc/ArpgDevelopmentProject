extends "res://tests/test_case.gd"
## Act 4 between the fights: the hero can be found on every stretch of the way through
## and before every open keeper (docs/world/levels/act4/<zone>/hero_contrast.json, "way";
## #214), the pale worn line lies where he really walks, no wall hides him on the way
## through Rathsolas, and the Queen's glass court reads as people.

const COURT := preload("res://tools/world/levels/glass_court.gd")
const SCENE := "res://scenes/zones/act4/%s.tscn"
const LAYOUT := "res://data/world/levels/act4/%s.json"
const HERO := "res://docs/world/levels/act4/%s/hero_contrast.json"
## Spots on the way (every ten metres) and before open keepers, per zone.
const SPOTS := {
	"rathsolas": 45, "solasi_quarter": 38, "queens_rath": 42, "hospice_last_lantern": 17
}
## The worn line may miss the shortest walk by this much, in metres.
const OFF_LINE := 1.5
const STEP := 10.0
## Longest stretch of the way on which he may be out of sight, in metres.
const MAX_LOST := 3.0
const HEAD := 1.5
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)


func test_the_hero_stands_out_all_along_the_way() -> void:
	## Measured with tools/world/levels/mob_contrast.gd --hero; re-run it after a rebuild.
	for id: String in SPOTS:
		var problems := MobContrastReport.way_problems(HERO % id, SPOTS[id], true)
		assert_true(problems.is_empty(), "%s: %s" % [id, "; ".join(problems)])


func test_the_worn_line_lies_where_he_walks() -> void:
	for id: String in SPOTS:
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % id))
		var zone: Node3D = (load_once(SCENE % id) as PackedScene).instantiate()
		var stations := await _stations(zone, STEP)
		assert_true(stations.size() > 10, "%s: the way through was walked" % id)
		for at in stations:
			var off := _off_line(Vector2(at.x, -at.z), layout["city"]["walked"])
			assert_true(off < OFF_LINE, "%s: feet %.1f m off the worn line at %s" % [id, off, at])
		zone.free()


func test_no_wall_hides_the_hero_on_the_way_through_rathsolas() -> void:
	## The town gate used to swallow him whole. It opens now (city_stone_gate.gdshader), so
	## here it counts as a wall only where it stays, or while it has not opened yet.
	var zone: Node3D = (load_once(SCENE % "rathsolas") as PackedScene).instantiate()
	var stations := await _stations(zone, 0.5)
	var sight := ZoneSight.new(zone, ["City", "Props"])
	var gate := zone.get_node("Props/LM_barbican/Mesh") as MeshInstance3D
	var lost := 0.0
	var worst := 0.0
	var opened := 0
	for at in stations:
		var head := at + Vector3.UP * HEAD
		var wall := sight.blocker(head)
		if wall == gate and _gate_opens_for(gate, at) and not _stays_in_front(gate, head):
			opened += 1
			sight.walls = sight.walls.filter(func(w: Array) -> bool: return w[3] != gate)
			wall = sight.blocker(head)
			sight = ZoneSight.new(zone, ["City", "Props"])
		lost = lost + 0.5 if wall else 0.0
		if lost > worst:
			worst = lost
	assert_true(opened >= 4, "the way really runs behind the gate, %d looks" % opened)
	assert_true(worst <= MAX_LOST, "the hero is out of sight for %.1f m" % worst)
	zone.free()


func test_the_glass_court_reads_as_people() -> void:
	## Four attitudes, each on the floor and the size of a person kneeling, and cheap
	## enough that a hall full of them costs less than one house.
	var tall := {}
	for who in range(60):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		COURT.courtier(st, Transform3D.IDENTITY, who, true)
		var mesh := st.commit()
		var box := mesh.get_aabb()
		assert_true(absf(box.position.y) < 0.1, "courtier %d kneels on the floor" % who)
		assert_true(box.end.y > 0.4 and box.end.y < 1.75, "courtier %d is a person's height" % who)
		assert_true(maxf(box.size.x, box.size.z) < 2.1, "courtier %d keeps to one place" % who)
		assert_true(mesh.surface_get_array_len(0) / 3 < 1300, "courtier %d is cheap" % who)
		tall[snappedf(box.end.y, 0.15)] = true
	assert_true(tall.size() >= 4, "their attitudes differ from afar, %d heights" % tall.size())
	for who in range(60):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		COURT.courtier(st, Transform3D.IDENTITY, who, false)
		assert_true(st.commit().get_aabb().end.y > 0.9, "none lies across the way unasked")


func _stations(zone: Node3D, step: float) -> PackedVector3Array:
	tree.root.add_child(zone)
	var from: Vector3 = (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var to: Vector3 = (zone.get_node("Markers/Exit") as Node3D).global_position
	var map := zone.get_world_3d().navigation_map
	for i in range(60):
		await tree.physics_frame
		var near := NavigationServer3D.map_get_closest_point(map, from)
		if near != Vector3.ZERO and near.distance_to(from) < 2.0:
			break
	return ZoneRoute.stations(map, from, to, step)


func _off_line(at: Vector2, lines: Array) -> float:
	var off := INF
	for line: Array in lines:
		for i in range(line.size() - 1):
			var a := Vector2(line[i][0], line[i][1])
			var b := Vector2(line[i + 1][0], line[i + 1][1])
			off = minf(off, at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)))
	return off


## gate_stands() of city_stone.gdshaderinc, with the hero standing at a spot.
func _gate_opens_for(gate: MeshInstance3D, hero: Vector3) -> bool:
	var m := gate.mesh.surface_get_material(0) as ShaderMaterial
	var said := func(what: String) -> Variant:
		var v: Variant = m.get_shader_parameter(what)
		return v if v != null else RenderingServer.shader_get_parameter_default(m.shader, what)
	var middle: Vector2 = said.call("gate_middle")
	var from := Vector2(hero.x - gate.global_position.x, hero.z - gate.global_position.z) - middle
	var dir := Vector2.ONE.normalized()
	var along := clampf(-from.dot(dir), 0.0, float(said.call("gate_height")) * 1.42)
	return (from + dir * along).length() <= float(said.call("gate_reach"))


## Whether the part of the gate that never opens stands between his head and the camera.
func _stays_in_front(gate: MeshInstance3D, head: Vector3) -> bool:
	var from := head - gate.global_position
	return from.x < -1.69


func test_a_lit_report_fails_only_where_a_zone_asks_for_an_unlit_one() -> void:
	# Kilfarrow is dark and wet on purpose, so its report has his own light on.
	var lit := "res://docs/world/levels/act3/kilfarrow/hero_contrast.json"
	assert_eq(MobContrastReport.way_problems(lit, 1).size(), 0, "Kilfarrow may")
	assert_eq(MobContrastReport.way_problems(lit, 1, true).size(), 1, "Act 4 may not")
