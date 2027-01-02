extends "res://tests/test_case.gd"
## The modelled each-uisce sits on the bones its script makes: same rests, sound weights, feet
## where the rig stands, and a hide that turns to water while the iron stays.

const SCENE := "res://scenes/world/mobs/each_uisce.tscn"
const MODEL := preload("res://assets/models/creatures/each_uisce/each_uisce.glb")
const BUDGET := 15000
const PICTURE := 2048
## Furthest a bone of the glb may start from the rig's.
const BONE_OFF := 0.001
const SOLE_OFF := 0.004
## Room round the hoof in which its sole is looked for.
const HOOF := 0.11
const EYE := Color(0.713, 1.0, 0.227)

var _horse: EachUisce


func before_each() -> void:
	_horse = (load(SCENE) as PackedScene).instantiate()
	_horse.max_life = 100.0
	tree.root.add_child(_horse)
	_horse.set_process(false)


func after_each() -> void:
	_horse.free()


func test_the_models_bones_are_the_rigs() -> void:
	var source := MODEL.instantiate()
	var made: Skeleton3D = source.find_children("*", "Skeleton3D", true, false)[0]
	for i in _horse.skeleton.get_bone_count():
		var bone := made.find_bone(_horse.skeleton.get_bone_name(i))
		assert_true(bone >= 0, _horse.skeleton.get_bone_name(i))
		if bone < 0:
			continue
		var off := made.get_bone_global_rest(bone).origin.distance_to(
			_horse.skeleton.get_bone_global_rest(i).origin
		)
		assert_true(off < BONE_OFF, "%s is %.4f off" % [made.get_bone_name(bone), off])
	source.free()


func test_it_keeps_to_its_budget() -> void:
	var count := 0
	for part: MeshInstance3D in [_horse.body_mesh, _horse.eyes]:
		assert_eq(part.mesh.get_surface_count(), 1)
		count += (part.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	assert_true(count <= BUDGET, "%d triangles" % count)
	var flesh := _horse.body_mesh.get_active_material(0) as ShaderMaterial
	for key: StringName in EachUisceBody.PICTURES:
		var picture: Texture2D = flesh.get_shader_parameter(key)
		assert_true(picture != null, key)
		assert_true(picture.get_width() <= PICTURE, key)
		assert_true(picture.get_image().has_mipmaps(), key)


func test_every_point_hangs_on_bones() -> void:
	var arrays := _horse.body_mesh.mesh.surface_get_arrays(0)
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var worst := 0.0
	for i in range(0, weights.size(), 4):
		var sum := weights[i] + weights[i + 1] + weights[i + 2] + weights[i + 3]
		worst = maxf(worst, absf(sum - 1.0))
	assert_true(worst < 0.01, "weights are %.3f off one" % worst)


func test_hooves_stand_where_the_rig_does() -> void:
	var points: PackedVector3Array = _horse.body_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for leg in _horse.data.legs:
		var lowest := INF
		for point in points:
			if Vector2(point.x - leg.foot.x, point.z - leg.foot.z).length() < HOOF:
				lowest = minf(lowest, point.y)
		assert_true(absf(lowest - leg.foot.y) < SOLE_OFF, "sole at %.3f" % lowest)


func test_the_hide_goes_and_comes_back() -> void:
	var flesh := _horse.body_mesh.get_active_material(0) as ShaderMaterial
	_horse.die()
	for i in 200:
		_horse.advance(1.0 / 60.0, Vector3.ZERO, 0.0)
	assert_true(float(flesh.get_shader_parameter(&"fade")) > 0.99, "hide is still there")
	assert_true(not _horse.eyes.visible, "eyes still burn")
	_horse.reset()
	assert_eq(float(flesh.get_shader_parameter(&"fade")), 0.0)
	assert_true(_horse.eyes.visible, "eyes stay out")


func test_eyes_are_dusk_green_and_it_can_flash() -> void:
	var glow := _horse.eyes.get_active_material(0) as BaseMaterial3D
	assert_true(glow.albedo_color.is_equal_approx(EYE), str(glow.albedo_color))
	BodyFlash.on(_horse, 0.5, 0.05)
	assert_true(_horse.body_mesh.material_overlay != null, "no flash on the body")
	BodyFlash.off(_horse)
	assert_true(_horse.body_mesh.material_overlay == null, "flash stays")


## The shader drops what the roughness picture marks as iron, and only that.
func test_iron_is_marked_and_hide_is_not() -> void:
	var flesh := _horse.body_mesh.get_active_material(0) as ShaderMaterial
	var picture: Image = (flesh.get_shader_parameter(&"mr_tex") as Texture2D).get_image()
	picture.decompress()
	var arrays := _horse.body_mesh.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var wrong := 0
	for i in range(0, uvs.size(), 3):
		var bone := _horse.body_mesh.skin.get_bind_name(bones[i * 4])
		var iron := bone.begins_with("Chain")
		if not iron and bone in [&"Head", &"Jaw"]:
			continue
		var at := Vector2i(uvs[i] * Vector2(picture.get_size()))
		at = at.clamp(Vector2i.ZERO, picture.get_size() - Vector2i.ONE)
		if iron != (picture.get_pixelv(at).r < 0.5):
			wrong += 1
	assert_eq(wrong, 0)


func test_the_bridle_falls_to_the_ground_under_it() -> void:
	var flesh := _horse.body_mesh.get_active_material(0) as ShaderMaterial
	_horse.set_ground_height(func(at: Vector3) -> float: return 0.1 if at.z < -0.8 else 0.0)
	_horse.die()
	for i in 200:
		_horse.advance(1.0 / 60.0, Vector3.ZERO, 0.0)
	assert_eq(float(flesh.get_shader_parameter(&"iron_floor")), 0.1)
	_horse.reset()
	assert_eq(float(flesh.get_shader_parameter(&"iron_floor")), 0.0)


func test_the_pool_lies_on_the_ground_it_gets() -> void:
	var water := WaterBreak.new()
	tree.root.add_child(water)
	water.burst(
		Vector3(0.0, 0.3, -0.7),
		Vector3(0.0, 0.3, 0.7),
		1.0,
		func(at: Vector3) -> float: return 1.0 + 0.1 * at.x
	)
	var pool := water._pool
	var worst := 0.0
	for point: Vector3 in pool.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var at := pool.transform * point
		worst = maxf(worst, absf(0.1 * at.x + 0.02 - at.y))
	assert_true(worst < 0.001, "pool is %.3f m off its ground" % worst)
	water.free()


## Every bind takes the mesh out of its bone's rest, or the whole body stands wrong.
func test_binds_undo_the_rests() -> void:
	var skeleton := _horse.skeleton
	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		assert_true(part.skin != null and part.skin.get_bind_count() > 0, part.name)
		for i in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(i)
			assert_eq(part.skin.get_bind_name(i), StringName(skeleton.get_bone_name(bone)))
			var left := skeleton.get_bone_global_rest(bone) * part.skin.get_bind_pose(i)
			assert_true(left.is_equal_approx(Transform3D.IDENTITY), skeleton.get_bone_name(bone))


func test_the_water_shows_from_the_burst_to_the_reset() -> void:
	assert_true(not _horse._water.visible, "water before the death")
	_horse.die()
	for i in 200:
		_horse.advance(1.0 / 60.0, Vector3.ZERO, 0.0)
	assert_true(_horse._water.is_visible_in_tree(), "no water after the burst")
	assert_true(_horse._water.is_still(), "water never rests")
	_horse.reset()
	assert_true(not _horse._water.visible, "water stays after the reset")


func test_one_death_leaves_another_horse_whole() -> void:
	var other: EachUisce = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(other)
	other.set_process(false)
	_horse.die()
	for i in 200:
		_horse.advance(1.0 / 60.0, Vector3.ZERO, 0.0)
	var mine := _horse.body_mesh.get_active_material(0) as ShaderMaterial
	var others := other.body_mesh.get_active_material(0) as ShaderMaterial
	assert_true(float(mine.get_shader_parameter(&"fade")) > 0.99, "hide is still there")
	# Null is a parameter never set: the shader's own 0.
	var fade: Variant = others.get_shader_parameter(&"fade")
	assert_true(fade == null or float(fade) == 0.0, "the other one fades too")
	assert_true(other.eyes.visible and not other._water.visible, "the other one breaks up too")
	other.free()
