extends "res://tests/test_case.gd"
## Act 4's fires do not grey the hero out (#214, #287's review). A halo and lit smoke hang
## between the camera and the street, so they lighten him as much as the ground behind
## him, and no paler ground can win that back. Also the two layout tools that clear the
## picture behind him: ground worn out over the verge, and stones cleared from one spot.

const CITY := preload("res://tools/world/levels/dress_city.gd")
const FIRE := preload("res://tools/world/levels/city_fire.gd")
## The feet are read a metre apart here, so a small lamp's halo may measure a little over.
const SLACK := 1.5
## The halos that still lie over a pack, in zones not rebuilt since city_fire.gd learned to
## hold them down there. The next rebuild of the zone clears its line.
const NOT_REBUILT := {"rathsolas": ["Halo_street_113_113"]}
const ZONES: Array[String] = ["rathsolas", "solasi_quarter", "queens_rath", "hospice_last_lantern"]


## A flat floor 10 m wide along x, from y = -5 to y = 5, with the open field round it.
class FlatBuilder:
	var z := {"packs": [], "city": {}}
	var sd_walk := PackedFloat32Array([0.0])
	var sd_pool := PackedFloat32Array([1.0])
	var noise := FastNoiseLite.new()
	var noise2 := FastNoiseLite.new()
	var bx0 := 0
	var by0 := 0
	var bx1 := 0
	var by1 := 0

	func idx(_x: int, _y: int) -> int:
		return 0

	## A hollow, so that a beam laid level would hang over it.
	func h_at(x: float, y: float) -> float:
		return 0.004 * (x * x + y * y)

	func field_at(field: Variant, x: float, y: float) -> float:
		return lerp_field(field, x, y)

	func lerp_field(field: Variant, _x: float, y: float) -> float:
		return absf(y) - 5.0 if field == sd_walk else 100.0


func test_no_halo_greys_the_hero_on_the_way_through() -> void:
	for id in ZONES:
		var zone: Node3D = load("res://scenes/zones/act4/%s.tscn" % id).instantiate()
		var feet := _feet(id, zone)
		assert_true(feet.size() > 80, "%s: the walked line was read" % id)
		var halos := 0
		for n in zone.find_children("Halo_*", "MeshInstance3D", true, false):
			var halo := n as MeshInstance3D
			var quad := halo.mesh as QuadMesh
			var strength: float = (quad.material as ShaderMaterial).get_shader_parameter("strength")
			halos += 1
			var most := 0.0
			for foot in feet:
				most = maxf(
					most, strength * _falloff(foot + Vector3.UP, halo.position, quad.size.x)
				)
			assert_true(
				most <= FIRE.HAZE_ON_HIM * SLACK, "%s: %s lays %.3f on him" % [id, n.name, most]
			)
		assert_true(halos > 10, "%s: its halos were found" % id)
		zone.free()


func test_no_halo_greys_a_fight() -> void:
	## The packs stand on both arms of a fork, and only one arm is the shortest way.
	for id in ZONES:
		var zone: Node3D = load("res://scenes/zones/act4/%s.tscn" % id).instantiate()
		var fights := _fights(zone)
		for n in zone.find_children("Halo_*", "MeshInstance3D", true, false):
			if String(n.name) in NOT_REBUILT.get(id, []):
				continue
			var halo := n as MeshInstance3D
			var quad := halo.mesh as QuadMesh
			var strength: float = (quad.material as ShaderMaterial).get_shader_parameter("strength")
			for pack: String in fights:
				var most := (
					strength * _falloff(fights[pack] + Vector3.UP, halo.position, quad.size.x)
				)
				assert_true(
					most <= FIRE.HAZE_ON_HIM * SLACK,
					"%s: %s lays %.3f on %s" % [id, n.name, most, pack]
				)
		zone.free()


func test_the_big_fires_burn_behind_the_fights() -> void:
	## A burning house right before a pack turned the mobs orange on orange (#313).
	for id in ZONES:
		var path := "res://data/world/levels/act4/%s.json" % id
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for l: Dictionary in layout["lights"]:
			if not String(l["why"]).begins_with("house fire"):
				continue
			for pack: Dictionary in layout["packs"]:
				var off := Vector2(l["pos"][0], l["pos"][1])
				off -= Vector2(pack["pos"][0], pack["pos"][1])
				var nearer := (off.x - off.y) * 0.7071
				var aside := absf(off.x + off.y) * 0.7071
				assert_true(
					nearer < 2.0 or nearer > 10.0 or aside > 5.0,
					"%s: %s burns before %s" % [id, l["why"], pack["id"]]
				)


func test_no_smoke_glows_in_front_of_him() -> void:
	## A fire down the screen from the way still lights the ground, but not the smoke.
	for id in ZONES:
		var zone: Node3D = load("res://scenes/zones/act4/%s.tscn" % id).instantiate()
		var feet := _feet(id, zone)
		if not NOT_REBUILT.has(id):
			feet.append_array(PackedVector3Array(_fights(zone).values()))
		var in_front := 0
		for n in zone.find_children("Fire_street_*", "OmniLight3D", true, false):
			var lamp := n as OmniLight3D
			for foot in feet:
				var off := lamp.position - foot
				var nearer := (off.x + off.z) * 0.7071
				if nearer > 2.0 and nearer < 13.0 and absf(off.x - off.z) * 0.7071 < 5.0:
					in_front += 1
					assert_true(lamp.light_volumetric_fog_energy < 0.3, "%s: %s" % [id, n.name])
					break
		if id == "rathsolas":
			assert_true(in_front > 2, "some fires do stand in front, %d" % in_front)
		zone.free()


func test_no_thick_smoke_drifts_across_him() -> void:
	var thin := 0
	for id in ZONES:
		var zone: Node3D = load("res://scenes/zones/act4/%s.tscn" % id).instantiate()
		var feet := _feet(id, zone)
		if not NOT_REBUILT.has(id):
			feet.append_array(PackedVector3Array(_fights(zone).values()))
		for n in zone.find_children("Smoke_*", "GPUParticles3D", true, false):
			var smoke := n as GPUParticles3D
			var ramp := (smoke.process_material as ParticleProcessMaterial).color_ramp
			var most := 0.0
			for c in (ramp as GradientTexture1D).gradient.colors:
				most = maxf(most, c.a)
			for foot in feet:
				var off := smoke.position - foot
				var nearer := (off.x + off.z) * 0.7071
				if nearer > 2.0 and nearer < 13.0 and absf(off.x - off.z) * 0.7071 < 5.0:
					thin += 1
					assert_true(most < 0.1, "%s: %s is %.2f thick" % [id, n.name, most])
					break
		zone.free()
	assert_true(thin > 3, "some smoke does rise in front of the way, %d" % thin)


func test_a_pale_spot_can_run_out_over_the_verge() -> void:
	var dresser: RefCounted = _dresser({"pale_spots": [[0, 5, 6, 1.0, 0.5]]})
	var verge := Vector2(0, 7.0)
	assert_eq(dresser.trodden_at(verge), 0.0, "a plain spot ends with the floor")
	dresser = _dresser({"pale_spots": [[0, 5, 6, 1.0, 0.5, 2.6]]})
	assert_true(dresser.trodden_at(verge) > 0.7, "a sixth number wears the verge down too")
	assert_true(dresser._trampled(verge), "and nothing grows there")
	assert_true(dresser.trodden_at(Vector2(0, 11)) < 0.05, "but not the field beyond")


func test_cleared_ground_moves_no_stone_elsewhere() -> void:
	var dresser: RefCounted = _dresser({"cleared": [[10, 10, 3]]})
	var kept: SurfaceTool = dresser._stones_at(Vector2(30, 10))
	assert_true(kept == dresser._stones_at(Vector2(31, 10)), "stones outside join the city")
	assert_true(kept != dresser._stones_at(Vector2(11, 10)), "stones inside go nowhere")


func test_a_fallen_beam_lies_on_the_ground_beside_the_way() -> void:
	## They used to stand up at a slant with nothing under them, or lie under his feet.
	var dresser: RefCounted = _dresser({})
	var hollow := FlatBuilder.new()
	for k in range(24):
		var along := Vector2.from_angle(TAU * k / 24.0) * 3.0
		for lift: float in [0.0, 0.36]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			dresser._fallen_beam(st, Vector2(0, 5.8), along, lift)
			var points: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
			assert_true(points.size() > 0, "a beam always finds room on the open side")
			# A beam is six faces of two triangles; what is more is the stone it rests on.
			assert_eq(points.size() > 36, lift > 0.0, "a raised end rests on a stone")
			for i in range(points.size()):
				var at := points[i]
				var over := at.y - hollow.h_at(at.x, -at.z)
				assert_true(over < lift + 0.25, "nothing of it stands up, %.2f" % over)
				assert_true(-at.z > 4.9, "it keeps off the street, %.2f" % -at.z)


func _dresser(city: Dictionary) -> RefCounted:
	var dresser: RefCounted = CITY.new()
	var builder := FlatBuilder.new()
	city["trodden"] = {"way": 0.0}
	builder.z["city"] = city
	dresser.set("b", builder)
	dresser.set("city", city)
	return dresser


## Where each pack stands, by its name.
func _fights(zone: Node3D) -> Dictionary:
	var out := {}
	for marker in zone.get_node("Markers/Packs").get_children():
		out[String(marker.name)] = (marker as Node3D).position
	return out


## Points along the layout's walked lines, on the ground, a metre apart.
func _feet(id: String, zone: Node3D) -> PackedVector3Array:
	var path := "res://data/world/levels/act4/%s.json" % id
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var ground := zone.find_child("Ground", true, false) as Node3D
	var shape := ground.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var map := shape.shape as HeightMapShape3D
	var out := PackedVector3Array()
	for line: Array in layout["city"]["walked"]:
		for i in range(line.size() - 1):
			var from := Vector2(line[i][0], line[i][1])
			var to := Vector2(line[i + 1][0], line[i + 1][1])
			for k in range(ceili(from.distance_to(to))):
				var p := from.move_toward(to, k)
				out.append(Vector3(p.x, _height(map, shape, ground, p), -p.y))
	return out


func _height(map: HeightMapShape3D, shape: Node3D, ground: Node3D, p: Vector2) -> float:
	var middle := ground.position + shape.position
	var size := shape.scale
	var x := roundi((p.x - middle.x) / size.x + (map.map_width - 1) * 0.5)
	var y := roundi((-p.y - middle.z) / size.z + (map.map_depth - 1) * 0.5)
	return map.map_data[y * map.map_width + x] * size.y + middle.y


## fire_glow.gdshader's falloff at a spot, on the screen of the fixed camera.
func _falloff(at: Vector3, halo: Vector3, size: float) -> float:
	var off := at - halo
	var right := (off.x - off.z) * 0.7071
	var up := (-off.x - off.z) * 0.4082 + off.y * 0.8165
	return pow(maxf(0.0, 1.0 - Vector2(right, up).length() / (size * 0.5)), 2.6)
