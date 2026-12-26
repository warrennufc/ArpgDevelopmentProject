extends "res://tests/test_case.gd"
## PainterlyLook swaps imported materials for the painted shaders and keeps
## their textures; hair cards get the hair shader.


func _model() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	var cloth := StandardMaterial3D.new()
	cloth.resource_name = "Linen"
	cloth.albedo_color = Color(0.8, 0.6, 0.5)
	body.mesh.surface_set_material(0, cloth)
	root.add_child(body)
	var hair := MeshInstance3D.new()
	hair.mesh = QuadMesh.new()
	var cards := StandardMaterial3D.new()
	cards.resource_name = "HairCards"
	cards.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cards.alpha_scissor_threshold = 0.4
	hair.mesh.surface_set_material(0, cards)
	root.add_child(hair)
	return root


func test_every_surface_is_restyled() -> void:
	var m := _model()
	assert_eq(PainterlyLook.apply(m), 2)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		assert_true((mi as MeshInstance3D).get_surface_override_material(0) is ShaderMaterial)
	m.free()


func test_hair_cards_get_the_hair_shader() -> void:
	var m := _model()
	PainterlyLook.apply(m)
	var hair := m.get_child(1) as MeshInstance3D
	var sm := hair.get_surface_override_material(0) as ShaderMaterial
	assert_eq(sm.shader, PainterlyLook.HAIR)
	assert_almost_eq(sm.get_shader_parameter("alpha_cut"), 0.4)
	m.free()


func test_other_materials_get_painterly_and_keep_colour() -> void:
	var m := _model()
	PainterlyLook.apply(m)
	var body := m.get_child(0) as MeshInstance3D
	var sm := body.get_surface_override_material(0) as ShaderMaterial
	assert_eq(sm.shader, PainterlyLook.PAINTERLY)
	assert_eq(sm.get_shader_parameter("albedo_color"), Color(0.8, 0.6, 0.5))
	m.free()


func test_non_hair_cut_out_is_left_alone() -> void:
	var m := _model()
	var rag := MeshInstance3D.new()
	rag.mesh = QuadMesh.new()
	var torn := StandardMaterial3D.new()
	torn.resource_name = "RagEdge"
	torn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	rag.mesh.surface_set_material(0, torn)
	m.add_child(rag)
	assert_eq(PainterlyLook.apply(m), 2)
	assert_eq(rag.get_surface_override_material(0), null)
	assert_eq(rag.get_active_material(0), torn)
	m.free()


func test_apply_twice_is_safe() -> void:
	var m := _model()
	PainterlyLook.apply(m)
	var body := m.get_child(0) as MeshInstance3D
	var first := body.get_surface_override_material(0)
	assert_eq(PainterlyLook.apply(m), 0)
	assert_eq(body.get_surface_override_material(0), first)
	m.free()


func test_emission_strength_is_carried_over() -> void:
	var dim := StandardMaterial3D.new()
	dim.emission_enabled = true
	dim.emission_energy_multiplier = 0.5
	var bright := StandardMaterial3D.new()
	bright.emission_enabled = true
	bright.emission_energy_multiplier = 2.0
	var off := StandardMaterial3D.new()
	assert_almost_eq(PainterlyLook.restyle(dim).get_shader_parameter("emission_energy"), 0.5)
	assert_almost_eq(PainterlyLook.restyle(bright).get_shader_parameter("emission_energy"), 2.0)
	assert_almost_eq(PainterlyLook.restyle(off).get_shader_parameter("emission_energy"), 0.0)


func test_colour_only_emission_still_glows() -> void:
	var ember := StandardMaterial3D.new()
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.45, 0.1)
	var sm := PainterlyLook.restyle(ember)
	assert_eq(sm.get_shader_parameter("emission_tex"), null)
	var tint: Color = sm.get_shader_parameter("emission_color")
	assert_almost_eq(tint.r, 1.0, 0.001)
	assert_almost_eq(tint.g, 0.45, 0.001)
	assert_true(sm.get_shader_parameter("emission_energy") > 0.0)


func test_imported_textured_glow_is_not_blacked_out() -> void:
	# What Godot's glTF importer builds: emission black, texture, ADD operator.
	var ember := StandardMaterial3D.new()
	ember.emission_enabled = true
	ember.emission = Color(0, 0, 0)
	ember.emission_texture = PlaceholderTexture2D.new()
	var sm := PainterlyLook.restyle(ember)
	assert_eq(sm.get_shader_parameter("emission_color"), Color.WHITE)
	assert_true(sm.get_shader_parameter("emission_energy") > 0.0)


func test_emission_tint_kept_with_texture_when_multiplied() -> void:
	var rune := StandardMaterial3D.new()
	rune.emission_enabled = true
	rune.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	rune.emission = Color(0.4, 0.6, 1.0)
	rune.emission_texture = PlaceholderTexture2D.new()
	var sm := PainterlyLook.restyle(rune)
	assert_eq(sm.get_shader_parameter("emission_tex"), rune.emission_texture)
	var tint: Color = sm.get_shader_parameter("emission_color")
	assert_almost_eq(tint.b, 1.0, 0.001)
	assert_almost_eq(tint.r, 0.4, 0.001)


func _single(material_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.resource_name = material_name
	mi.mesh.surface_set_material(0, m)
	return mi


func test_skin_gets_the_skin_preset() -> void:
	var mi := _single("Skin.001")
	assert_eq(PainterlyLook.apply(mi), 1)
	var sm := mi.get_surface_override_material(0) as ShaderMaterial
	assert_eq(sm.shader, PainterlyLook.PAINTERLY)
	assert_almost_eq(sm.get_shader_parameter("terminator_strength"), 0.06)
	assert_almost_eq(sm.get_shader_parameter("saturation"), 0.5)
	mi.free()


## Orange is reserved for the ember and fire: skin must not push its own colour up,
## and its warm terms (terminator, ground bounce) stay close to neutral.
func test_skin_preset_keeps_flesh_out_of_the_ember_orange() -> void:
	var p := PainterlyLook.SKIN_PARAMS
	assert_true(p["saturation"] <= 0.6, "skin saturation must stay at or below 0.6")
	assert_true(p["terminator_strength"] <= 0.1, "skin terminator must stay faint")
	var term: Color = p["terminator_tint"]
	assert_true(term.s <= 0.3, "skin terminator tint must not be a saturated orange")
	var ground: Color = p["ground_fill"]
	assert_true(ground.s <= 0.15, "skin ground bounce must stay near neutral")
	var tint := PainterlyLook.SKIN_TINT
	assert_true(
		tint.r < tint.g and tint.r < tint.b, "skin tint must pull red down (away from salmon)"
	)


func test_skin_albedo_gets_the_cool_tint() -> void:
	var mi := _single("Skin.001")
	PainterlyLook.apply(mi)
	var sm := mi.get_surface_override_material(0) as ShaderMaterial
	var c: Color = sm.get_shader_parameter("albedo_color")
	assert_almost_eq(c.r, PainterlyLook.SKIN_TINT.r, 0.001)
	assert_almost_eq(c.g, PainterlyLook.SKIN_TINT.g, 0.001)
	mi.free()


func test_eyes_get_the_eye_shader_and_keep_their_texture() -> void:
	var mi := _single("Eye.001")
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	src.albedo_texture = PlaceholderTexture2D.new()
	assert_eq(PainterlyLook.apply(mi), 1)
	var sm := mi.get_surface_override_material(0) as ShaderMaterial
	assert_eq(sm.shader, PainterlyLook.EYE)
	assert_eq(sm.get_shader_parameter("albedo_tex"), src.albedo_texture)
	mi.free()


func test_eye_shader_iris_matches_the_painted_texture() -> void:
	# eye_texture() in build_body_mh.py paints the iris out to V = 0.17 from the front pole
	var mi := _single("Eye.001")
	PainterlyLook.apply(mi)
	var sm := mi.get_surface_override_material(0) as ShaderMaterial
	assert_almost_eq(sm.get_shader_parameter("iris_radius"), 0.17, 0.001)
	assert_true(sm.get_shader_parameter("iris_saturation") < 1.0, "iris must not read navy")
	mi.free()


## Hair cards light as one mass round the head: the preset turns the shell normals on.
func test_hair_gets_head_shell_normals() -> void:
	var m := _model()
	PainterlyLook.apply(m)
	var sm := (m.get_child(1) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
	assert_true(sm.get_shader_parameter("shell_blend") > 0.0, "hair must use shell normals")
	assert_eq(sm.get_shader_parameter("shell_center"), PainterlyLook.HAIR_PARAMS["shell_center"])
	m.free()


## A glb read at runtime has textures without mipmaps (grain and sparkle at distance):
## restyle hands the shaders a copy with a full mip chain and keeps the original as it is.
func test_runtime_textures_get_mipmaps() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.4, 0.3, 0.2))
	var tex := ImageTexture.create_from_image(img)
	var mi := _single("Linen")
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	src.albedo_texture = tex
	PainterlyLook.apply(mi)
	var sm := mi.get_surface_override_material(0) as ShaderMaterial
	var used: Texture2D = sm.get_shader_parameter("albedo_tex")
	assert_true(used.get_image().has_mipmaps(), "shader texture must have mipmaps")
	assert_false(tex.get_image().has_mipmaps(), "source texture must be left alone")
	assert_eq(PainterlyLook.with_mipmaps(tex), used, "one mip copy per texture")
	mi.free()


## Skin pores and painted grain must not turn into noise: skin samples its detail softer.
func test_skin_preset_softens_fine_detail() -> void:
	var p := PainterlyLook.SKIN_PARAMS
	assert_true(p["albedo_lod_bias"] > 0.0, "skin albedo must be read a little blurrier")
	assert_true(p["normal_lod_bias"] > 0.0, "skin detail normal must be read blurrier")
	assert_true(p["normal_strength"] < 0.6, "skin detail normal must be weaker than default")


## The shader sees posed vertices, so the hair's shell centre has to move with the Head bone:
## tip the head over by 90 degrees and the centre must swing with it.
func test_hair_shell_follows_the_head_bone() -> void:
	var skel := Skeleton3D.new()
	var head := skel.add_bone("Head")
	skel.set_bone_rest(head, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0)))
	skel.reset_bone_poses()
	var hair := MeshInstance3D.new()
	hair.mesh = QuadMesh.new()
	var cards := StandardMaterial3D.new()
	cards.resource_name = "HairCards"
	hair.mesh.surface_set_material(0, cards)
	skel.add_child(hair)
	hair.skeleton = NodePath("..")
	tree.root.add_child(skel)
	PainterlyLook.apply(skel)
	var sm := hair.get_surface_override_material(0) as ShaderMaterial
	var rest_center: Vector3 = PainterlyLook.HAIR_PARAMS["shell_center"]
	var at_rest: Vector3 = sm.get_shader_parameter("shell_center")
	assert_true(at_rest.is_equal_approx(rest_center), "at rest the preset centre is kept")

	skel.set_bone_pose_rotation(head, Quaternion(Vector3.RIGHT, PI / 2.0))
	await tree.process_frame
	await tree.process_frame
	var tipped: Vector3 = sm.get_shader_parameter("shell_center")
	var above := rest_center.y - 1.6
	assert_true(tipped.is_equal_approx(Vector3(0.0, 1.6, above)), "tipped: %s" % tipped)
	skel.free()


## Copies whose source texture is gone are dropped the next time a copy is made.
func test_mip_copies_do_not_outlive_their_texture() -> void:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var gone := ImageTexture.create_from_image(img)
	var gone_id := gone.get_instance_id()
	PainterlyLook.with_mipmaps(gone)
	assert_true(PainterlyLook._mipped.has(gone_id))
	gone = null
	PainterlyLook.with_mipmaps(ImageTexture.create_from_image(img))
	assert_false(PainterlyLook._mipped.has(gone_id), "stale mip copy must be dropped")


## Orange is reserved for the ember and fire: hair must not take the warm key's hue.
func test_hair_preset_neutralises_the_light() -> void:
	var p := PainterlyLook.HAIR_PARAMS
	assert_true(p["light_neutral"] >= 0.5, "hair must drop most of the light's hue")
	var ground: Color = p["ground_fill"]
	assert_true(ground.s <= 0.15, "hair ground bounce must stay near neutral")
