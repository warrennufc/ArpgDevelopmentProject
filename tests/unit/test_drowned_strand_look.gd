extends "res://tests/test_case.gd"
## Guards the Drowned Strand's look (docs/world/levels/act1/drowned_strand/look.md):
## every light names a visible source, the shadow and particle budgets hold, water
## has its reflecting shader, and no look node blocks the hero.

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
const DRAPE := preload("res://tools/world/levels/cloth_drape.gd")
const MAX_SHADOWED_LAMPS := 2
const MAX_PARTICLES_PER_EMITTER := 1500


func _load_zone() -> Node3D:
	return (load_once(ZONE) as PackedScene).instantiate() as Node3D


func test_every_light_names_its_source() -> void:
	var zone := _load_zone()
	var shadowed := 0
	for n in zone.get_node("Lights").find_children("*", "Light3D", true, false):
		var lamp := n as Light3D
		assert_true(String(lamp.get_meta("why", "")) != "", "%s should name its source" % n.name)
		if lamp.shadow_enabled:
			shadowed += 1
	assert_true(shadowed <= MAX_SHADOWED_LAMPS, "%d shadowed lamps" % shadowed)
	zone.free()


func test_camp_fire_lamp_is_not_inside_its_pot() -> void:
	var zone := _load_zone()
	var flame := zone.get_node("Atmosphere/Flame_castaway_camp") as Node3D
	var best := 0.0
	for n in zone.get_node("Lights").get_children():
		if n is OmniLight3D and String(n.get_meta("why", "")) == "castaway fire":
			best = (n as Node3D).position.y - flame.position.y
	assert_true(best > 1.0, "the fire's lamp should hang above the tripod, is %.2f m up" % best)
	zone.free()


func test_weather_is_chunked_and_bounded() -> void:
	var zone := _load_zone()
	var rain := 0
	for n in zone.get_node("Atmosphere").find_children("*", "GPUParticles3D", true, false):
		var p := n as GPUParticles3D
		assert_true(p.amount <= MAX_PARTICLES_PER_EMITTER, "%s has %d" % [p.name, p.amount])
		assert_true(p.visibility_aabb.size.length() < 90.0, "%s should be culled by chunk" % p.name)
		if String(p.name).begins_with("Rain_"):
			rain += 1
	assert_true(rain > 10, "rain should cover the route")
	zone.free()


func test_water_and_land_rim_are_drawn() -> void:
	var zone := _load_zone()
	for path in ["Sea/LandApron", "Sea/Skirt", "Water/Pool_weir_channel", "Sea/Film_weir_channel"]:
		var mi := zone.get_node_or_null(path) as MeshInstance3D
		assert_not_null(mi, "zone should have %s" % path)
		if mi != null:
			assert_true(mi.mesh.surface_get_material(0) is ShaderMaterial, "%s material" % path)
	for holder in ["Sea", "Water", "Atmosphere", "Lights"]:
		var bodies := zone.get_node(holder).find_children("*", "CollisionObject3D", true, false)
		assert_eq(bodies.size(), 0, "%s is looks only" % holder)
	zone.free()


## The wreck the hero came from (starting-wreck concept pack): what lies across the sand
## stops him, from the mast to the first camp's chest.
func test_the_wreck_and_the_camp_are_solid() -> void:
	var zone := _load_zone()
	tree.root.add_child(zone)
	await tree.physics_frame
	await tree.physics_frame
	var space := zone.get_world_3d().direct_space_state
	# Plan points either side of each thing, walked at knee height.
	for q: Array in [
		["LM_galley_wreck_mast", Vector2(56.4, 21.5), Vector2(58.0, 26.5)],
		["LM_galley_wreck_sail", Vector2(48.0, 18.0), Vector2(52.0, 25.0)],
		["LM_castaway_camp", Vector2(63.0, 15.0), Vector2(66.4, 15.0)],
		["LM_castaway_camp", Vector2(68.3, 18.4), Vector2(68.3, 16.4)]
	]:
		var from := Vector3(q[1].x, 0, -q[1].y)
		var to := Vector3(q[2].x, 0, -q[2].y)
		from.y = _sand(space, from) + 0.45
		to.y = _sand(space, to) + 0.45
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		var name := String((hit["collider"] as Node).name) if hit else "nothing"
		assert_eq(name, String(q[0]), "%s should stop a walk across it" % q[0])
	zone.free()


## Height of the ground there, under whatever lies on it.
func _sand(space: PhysicsDirectSpaceState3D, at: Vector3) -> float:
	var from := Vector3(at.x, 12.0, at.z)
	var ask := PhysicsRayQueryParameters3D.create(from, Vector3(at.x, -8.0, at.z))
	for tries in range(6):
		var hit := space.intersect_ray(ask)
		if hit.is_empty():
			break
		if not String((hit["collider"] as Node).name).begins_with("LM_"):
			return hit["position"].y
		ask.exclude = ask.exclude + [hit["rid"]]
	assert_true(false, "no ground at %s" % at)
	return 0.0


## The fallen sail is a prop of its own, all cloth: it lies on the sand and in folds.
func test_the_sail_lies_on_the_sand_in_folds() -> void:
	var zone := _load_zone()
	tree.root.add_child(zone)
	await tree.physics_frame
	await tree.physics_frame
	var space := zone.get_world_3d().direct_space_state
	var mi := zone.get_node("Props/LM_galley_wreck_sail/Mesh") as MeshInstance3D
	var points: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var up := 0.0
	var heights: Array[float] = []
	for k in range(0, points.size(), 37):
		var p := mi.global_transform * points[k]
		heights.append(p.y - _sand(space, p))
		up += normals[k].y
	heights.sort()
	assert_true(heights.size() > 80, "enough of the sail read, %d points" % heights.size())
	assert_true(up / heights.size() > 0.4, "its upper side is the one drawn")
	assert_true(heights[2] > -0.05, "under the sand by %.2f m" % -heights[2])
	var low := heights[heights.size() / 10]
	var high := heights[heights.size() * 9 / 10]
	assert_true(low < 0.3, "most of it is down on the sand, %.2f m" % low)
	assert_true(high - low > 0.15, "it lies in folds, %.2f to %.2f m" % [low, high])
	zone.free()


## A cloth let fall over a spar: held up where the spar is, never through the ground.
func test_cloth_drapes_over_what_holds_it_up() -> void:
	var cloth := DRAPE.new(
		8, 8, Vector2(2, 2), func(u: float, v: float) -> Vector3: return Vector3(u * 2, 1.2, v * 2)
	)
	cloth.ground = func(_x: float, _z: float) -> float: return 0.0
	cloth.bars = [[Vector3(1, 0.6, -1), Vector3(1, 0.6, 3), 0.3]]
	cloth.settle(120)
	var low := INF
	var top := 0.0
	for p: Vector3 in cloth.pos:
		low = minf(low, p.y)
		top = maxf(top, p.y)
	assert_true(low >= -0.001, "no cloth under the ground, lowest %.3f m" % low)
	assert_true(top > 0.85, "the spar holds it up, top %.2f m" % top)
	assert_true(low < 0.4, "its edge hangs, at %.2f m" % low)


## The tide falls white through the weir, seaward of the deck: the hero is dark, and out
## there the water is all that stands behind his head and shoulders (#214).
func test_white_water_falls_behind_the_weirs_deck() -> void:
	var zone := _load_zone()
	var water := zone.get_node("Water/Pool_weir_channel") as MeshInstance3D
	var skin := water.mesh.surface_get_material(0) as ShaderMaterial
	var line: Vector4 = skin.get_shader_parameter("weir")
	var run := Vector2(line.z - line.x, line.w - line.y)
	assert_true(run.length() > 8.0, "the weir's line should span the channel")
	# The camera looks along (-1, -1) in world xz; the fall is on the far side.
	assert_true(Vector2(run.y, -run.x).dot(Vector2(-1, -1)) > 0.0, "the fall is up the screen")
	zone.free()


func test_the_surf_bursts_against_the_reef() -> void:
	var zone := _load_zone()
	var reef: PackedVector3Array = []
	for n in zone.get_node("Atmosphere").find_children(
		"Burst_reef_*", "GPUParticles3D", true, false
	):
		var p := n as GPUParticles3D
		if String(p.name).ends_with("_Drops"):
			reef.append(p.position)
		assert_true(p.explosiveness > 0.9, "%s should go up all at once, as a wave does" % p.name)
		assert_true(p.lifetime > 5.0, "%s should wait for the next wave" % p.name)
	assert_true(reef.size() >= 4, "surf should burst along the reef, %d places" % reef.size())
	for mark in zone.get_node("Markers").find_children("*", "Marker3D", true, false):
		var at := (mark as Marker3D).position
		for spray in reef:
			var off := Vector2(at.x - spray.x, at.z - spray.z).length()
			assert_true(off > 4.0, "%s stands %.1f m from a burst" % [mark.name, off])
	zone.free()
