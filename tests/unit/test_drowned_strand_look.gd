extends "res://tests/test_case.gd"
## Guards the Drowned Strand's look (docs/world/levels/act1/drowned_strand/look.md):
## every light names a visible source, the shadow and particle budgets hold, water
## has its reflecting shader, and no look node blocks the hero.

const ZONE := "res://scenes/zones/act1/drowned_strand.tscn"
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
