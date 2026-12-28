extends "res://tests/test_case.gd"
## The hero's own light: on him alone, as strong as the ground asks (issue #214).

const PLAYER := preload("res://scenes/player/player.tscn")
const SHADERS := [PainterlyLook.PAINTERLY, PainterlyLook.HAIR, PainterlyLook.EYE]


func _body() -> Node3D:
	var body := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.surface_set_material(0, StandardMaterial3D.new())
	body.add_child(mesh)
	PainterlyLook.apply(body)
	return body


func _shown(body: Node3D) -> Variant:
	var mesh := body.get_child(0) as MeshInstance3D
	var material := mesh.get_surface_override_material(0) as ShaderMaterial
	return material.get_shader_parameter(HeroLight.PARAMETER)


func test_every_hero_shader_knows_the_light_and_leaves_it_off() -> void:
	for shader: Shader in SHADERS:
		var names := shader.get_shader_uniform_list().map(
			func(u: Dictionary) -> String: return u["name"]
		)
		assert_true(String(HeroLight.PARAMETER) in names, shader.resource_path)
	var body := _body()
	assert_eq(_shown(body), null, "off for anyone who does not ask")
	body.free()


## What HeroLight hears when everything round him and all of him is this light.
func _seen(ground: float, body: float) -> PackedFloat32Array:
	var seen := PackedFloat32Array()
	seen.resize(HeroLight.RING_POINTS + HeroLight.BODY_ROWS * 2)
	seen.fill(body)
	for i in HeroLight.RING_POINTS:
		seen[i] = ground
	return seen


func test_it_stays_out_where_he_is_a_dark_figure_already() -> void:
	var light := HeroLight.new()
	assert_eq(light.strength_for(55.0, 37.0, false), 0.0, "pale grass")
	assert_eq(light.strength_for(34.0, 24.0, false), 0.0, "middling ground in a dim zone")
	assert_eq(light.strength_for(46.0, 38.0, false), 0.0, "pale paving, where light hid him")
	assert_true(light.strength_for(34.0, 34.0, false) > 0.0, "the same ground, him as light")
	light.free()


func test_it_lights_him_only_as_much_as_it_takes() -> void:
	var light := HeroLight.new()
	var dark_road := light.strength_for(26.0, 34.0, false)
	var close_match := light.strength_for(33.0, 34.0, false)
	assert_true(dark_road > 0.0 and close_match > dark_road)
	assert_almost_eq(light.strength_for(5.0, 40.0, false), light.weakest)
	assert_almost_eq(light.strength_for(34.5, 30.0, false), light.strongest)
	light.free()


func test_it_does_not_flicker_at_the_border() -> void:
	var light := HeroLight.new()
	var between := 30.0 + (light.stands_out + light.stands_out_again) / 2.0
	assert_true(light.strength_for(between, 30.0, true) > 0.0, "on stays on")
	assert_eq(light.strength_for(between, 30.0, false), 0.0, "off stays off")
	light.free()


func test_a_jump_is_answered_at_once_and_a_walk_eases() -> void:
	var body := _body()
	var light := HeroLight.new()
	tree.root.add_child(light)
	light.setup(body)
	light._on_seen(_seen(30.0, 30.0), 0.0, light._jumps)
	var full := light.strength_for(30.0, 30.0, true)
	assert_almost_eq(_shown(body), full, 0.001, "first answer at once")
	light._on_seen(_seen(60.0, 45.0), light.strength, light._jumps)
	light._process(0.1)
	assert_almost_eq(_shown(body), full, 0.001, "one odd look changes nothing")
	light._on_seen(_seen(60.0, 45.0), light.strength, light._jumps)
	light._process(0.1)
	assert_almost_eq(_shown(body), full - 0.1 * light.ease_rate, 0.001, "two do, and it eases")
	for i in 20:
		light._process(0.1)
	assert_almost_eq(_shown(body), 0.0)
	light.free()
	body.free()


func test_his_own_light_does_not_count_as_how_light_he_is() -> void:
	var body := _body()
	var light := HeroLight.new()
	light.setup(body)
	light._on_seen(_seen(30.0, 30.0), 0.0, light._jumps)
	light._on_seen(_seen(30.0, 48.0), light.strength, light._jumps)
	assert_almost_eq(light._wanted, light.strength_for(30.0, 30.0, true))
	light.free()
	body.free()


func test_he_walks_lit_into_a_darker_zone() -> void:
	var light := HeroLight.new()
	light._on_seen(_seen(45.0, 45.0), 0.0, 0)
	light._on_seen(_seen(45.0, 58.0), light.strength, 0)
	# the zone's light drops: lit, he falls from 58 to 44; unlit he would be near 25
	light._on_seen(_seen(22.0, 44.0), light.strength, 0)
	assert_almost_eq(light._unlit, 25.4)
	assert_almost_eq(light._wanted, light.strength_for(22.0, 25.4, true))
	light.free()


func test_he_runs_lit_onto_pale_ground_and_the_light_goes_out() -> void:
	var light := HeroLight.new()
	light._on_seen(_seen(28.0, 28.0), 0.0, 0)
	# a pose with more shirt in view, then an eased strength: once this left him lit for good
	light._on_seen(_seen(49.0, 36.0), light.strength, 0)
	light._on_seen(_seen(49.0, 47.0), light.strength, 0)
	for look in 2:
		light._on_seen(_seen(49.0, 38.0), 2.0, 0)
	assert_almost_eq(light._wanted, 0.0)
	light.free()


func test_an_answer_about_the_old_place_is_dropped() -> void:
	var light := HeroLight.new()
	light.snap()
	light._on_seen(_seen(30.0, 30.0), 0.0, light._jumps - 1)
	assert_almost_eq(light.strength, light.blind_strength, 0.001, "headless: not answered yet")
	assert_true(light._jumped, "still waiting for the new place")
	light.free()


func test_a_picture_it_cannot_read_gives_the_blind_strength() -> void:
	var light := HeroLight.new()
	light._on_seen(PackedFloat32Array(), 0.0, 0)
	assert_almost_eq(light._wanted, light.blind_strength)
	light.free()


func test_only_a_real_change_of_ground_switches_it() -> void:
	var light := HeroLight.new()
	light._on_seen(_seen(30.0, 30.0), 0.0, 0)
	for ground: float in [36.0, 50.0, 34.0, 49.0, 36.5, 31.0]:
		light._on_seen(_seen(ground, 45.0), 1.0, 0)
		assert_true(light._wanted > 0.0, "patchy ground: %s" % ground)
	light.free()


func test_lightness_is_in_even_steps_for_the_eye() -> void:
	assert_almost_eq(PicturePatch.lightness(Color.BLACK), 0.0)
	assert_almost_eq(PicturePatch.lightness(Color.WHITE), 100.0, 0.01)
	assert_almost_eq(PicturePatch.lightness(Color8(119, 119, 119)), 50.0, 0.2)


func test_one_bright_stone_does_not_count_as_pale_ground() -> void:
	var bytes := PackedByteArray()
	for grey: int in [30, 255, 32, 28, 31]:
		bytes.append_array([grey, grey, grey, 255])
	var seen := PicturePatch.lightness_at(bytes, PackedInt32Array([0, 4, 8, 12, 16]))
	assert_almost_eq(HeroLight.at_share(seen, 0.5), PicturePatch.lightness(Color8(31, 31, 31)))


func test_the_ring_goes_round_the_hero_on_screen() -> void:
	var hero := Node3D.new()
	var light := HeroLight.new()
	hero.add_child(light)
	tree.root.add_child(hero)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 18.0
	tree.root.add_child(camera)
	camera.look_at_from_position(Vector3(20, 20, 20), Vector3.ZERO)
	camera.make_current()
	var points := light.points_on_screen()
	var ring := points.slice(0, HeroLight.RING_POINTS)
	for point in points.slice(HeroLight.RING_POINTS):
		assert_true(Geometry2D.is_point_in_polygon(point, ring), "body points inside")
	var feet := camera.unproject_position(Vector3.ZERO)
	var crown := camera.unproject_position(Vector3.UP * 1.85)
	assert_true(Geometry2D.is_point_in_polygon(feet, ring), "feet inside")
	assert_true(Geometry2D.is_point_in_polygon(crown, ring), "head inside")
	camera.free()
	hero.free()


func test_the_real_hero_is_lit_all_over() -> void:
	var player: Player = PLAYER.instantiate()
	tree.root.add_child(player)
	var light := player.model.light
	light._on_seen(_seen(40.0, 40.0), 0.0, light._jumps)
	assert_almost_eq(light.strength, light.strength_for(40.0, 40.0, true))
	assert_true(light.strength > light.blind_strength)
	var lit := 0
	for node in player.model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(surface) as ShaderMaterial
			if material == null:
				continue
			lit += 1
			var shown: float = material.get_shader_parameter(HeroLight.PARAMETER)
			assert_almost_eq(shown, light.strength)
	assert_true(lit >= 5, "skin, eyes, kit and hair")
	player.free()


## He once came out of this light as a white statue: hair, skin and cloth all one pale tone.
func test_his_hair_takes_far_less_of_the_light_than_his_skin() -> void:
	var hero := HeroModel.BODY.instantiate() as Node3D
	PainterlyLook.apply(hero)
	var most_on_hair := 0.0
	var least_on_skin := INF
	for node in hero.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			var shown := mesh.get_surface_override_material(surface) as ShaderMaterial
			if PainterlyLook.is_hair(source):
				most_on_hair = maxf(most_on_hair, float(shown.get_shader_parameter(&"hero_key")))
			elif PainterlyLook.is_skin(source):
				least_on_skin = minf(least_on_skin, float(shown.get_shader_parameter(&"hero_key")))
				assert_true(
					float(shown.get_shader_parameter(&"hero_color")) > 1.0,
					"lit skin keeps its colour"
				)
	assert_true(least_on_skin < INF, "he has skin, and it is lit")
	assert_true(most_on_hair > 0.0, "he has hair, and it is lit")
	assert_true(most_on_hair < least_on_skin * 0.5)
	hero.free()


## The scalp under the hair is part of the rags' surface. From the game camera it shows between
## the locks, so the hero light has to know it from the shirt, in every pose: by bone, not place.
func test_the_rags_know_the_scalp_from_the_collar() -> void:
	var hero := HeroModel.BODY.instantiate() as Node3D
	PainterlyLook.apply(hero)
	var body := hero.find_child("Character", true, false) as MeshInstance3D
	var rags := -1
	for surface in body.mesh.get_surface_count():
		var source := body.mesh.surface_get_material(surface)
		if source.resource_name.begins_with(PainterlyLook.SCALP_PREFIX):
			rags = surface
	assert_true(rags >= 0, "the rags are on the body")
	var shown := body.get_surface_override_material(rags) as ShaderMaterial
	var head := int(shown.get_shader_parameter("scalp_bone"))
	assert_true(head >= 0, "the head is found")
	var arrays := body.mesh.surface_get_arrays(rags)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	assert_eq(bones.size(), points.size() * 4, "the shader sees four bones a vertex")
	var scalp := 0
	var unsure := 0
	for i in points.size():
		var on_head := 0.0
		for k in range(i * 4, i * 4 + 4):
			on_head += weights[k] if bones[k] == head else 0.0
		if on_head >= 0.6:
			scalp += 1
			assert_true(points[i].y > 1.65, "no shirt is taken for scalp")
		elif on_head > 0.3:
			unsure += 1
	assert_true(scalp > 100, "the scalp is found")
	assert_eq(unsure, 0, "with room to spare")
	hero.free()


func test_the_light_comes_on_at_the_first_look_and_faster_than_it_goes() -> void:
	var light := HeroLight.new()
	light._on_seen(_seen(60.0, 30.0), 0.0, 0)
	assert_almost_eq(light._wanted, 0.0)
	light._on_seen(_seen(30.0, 30.0), 0.0, 0)
	assert_true(light._wanted > 0.0, "hidden: no second look")
	assert_true(light.brighten_rate > light.ease_rate)
	light.free()
