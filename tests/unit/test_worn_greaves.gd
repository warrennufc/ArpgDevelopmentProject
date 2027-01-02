extends "res://tests/test_case.gd"
## The greaves on both heroes: they keep to docs/design/gear/armour.md, never bend, stand where
## his old boots stood, and take the place of those without tearing holes in his trousers.

const BODIES: Array[PackedScene] = [
	preload("res://assets/models/soldier/soldier.glb"),
	preload("res://assets/models/shieldmaiden/shieldmaiden.glb"),
]
const GREAVES: Array[PackedScene] = [
	preload("res://assets/models/gear/riveted_greaves_soldier.glb"),
	preload("res://assets/models/gear/riveted_greaves_shieldmaiden.glb"),
]
## Paths, because in the game nothing keeps these pictures once the boots are off.
const COVERS: Array[String] = [
	"res://assets/models/gear/riveted_greaves_soldier_covers.png",
	"res://assets/models/gear/riveted_greaves_shieldmaiden_covers.png",
]
const HAUBERK := preload("res://assets/models/gear/riveted_hauberk_soldier.glb")
const CHEST := WornGear.Slot.CHEST
const BOOTS := WornGear.Slot.BOOTS
const BUDGET := 3000
const PICTURE_SIZE := 1024
## The upper edge below the knee, and how far it may be off. Only iron and padding reach it;
## the hose inside goes on up over the knee.
const TOP := 0.04
const TOP_OFF := 0.01
## The hose's upper edge above the knee, in front and behind, and the part of it that his trousers
## and the skin of his knee are not pressed in under.
const HOSE := 0.030
const HOSE_BEHIND := 0.022
const HOSE_EDGE := 0.012
## Down to here below the knee his skin is pressed in: or a fully bent knee shows it.
const KNEE_SKIN := 0.10
## Above this, over the ankle, everything but the shoe's collar is rigid.
const OVER_THE_SHOE := 0.10
## The new sole may be this far off the old one, or he floats or sinks.
const SOLE_OFF := 0.004
## The covers picture's alpha for points left out, and for points pressed inwards.
const GONE := 255
const PRESSED := 128
const KIT := 1

var _body: Node3D
var _gear: WornGear


func after_each() -> void:
	if is_instance_valid(_body):
		_body.free()


func _dress(hero: int) -> void:
	if is_instance_valid(_body):
		_body.free()
	_body = BODIES[hero].instantiate()
	tree.root.add_child(_body)
	PainterlyLook.apply(_body)
	_gear = WornGear.new()
	_body.find_children("*", "Skeleton3D", true, false)[0].add_child(_gear)


func _character() -> MeshInstance3D:
	return _body.find_children("Character", "MeshInstance3D", true, false)[0]


func _covers() -> Texture2D:
	var look := _character().get_active_material(KIT) as ShaderMaterial
	return look.get_shader_parameter(&"covers")


func _mesh_of(made: Node) -> MeshInstance3D:
	return made.find_children("*", "MeshInstance3D", true, false)[0]


func _joint(made: Node, bone: String) -> Vector3:
	var skeleton: Skeleton3D = made.find_children("*", "Skeleton3D", true, false)[0]
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin


## How much of each point of a piece hangs on [param bone].
func _share(mesh: MeshInstance3D, bone: StringName) -> PackedFloat32Array:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var each := bones.size() / count
	var out := PackedFloat32Array()
	out.resize(count)
	for i in bones.size():
		if mesh.skin.get_bind_name(bones[i]) == bone:
			out[i / each] += weights[i]
	return out


func test_each_hero_wears_their_own_pair() -> void:
	for hero in 2:
		_dress(hero)
		assert_true(_gear.wear(BOOTS, GREAVES[hero]), "goes on")
		var skeleton := _gear.get_parent() as Skeleton3D
		assert_false(WornGear.fits(GREAVES[1 - hero], skeleton), "the other's")
		assert_eq(_covers().resource_path, COVERS[hero])
		_gear.take_off(BOOTS)
		assert_eq(_covers(), null, "his old boots are back")


func test_budget_and_pictures() -> void:
	for piece in GREAVES:
		var made := piece.instantiate()
		var mesh := _mesh_of(made).mesh
		assert_eq(mesh.get_surface_count(), 1, "one draw call for the pair")
		var triangles: int = mesh.surface_get_array_index_len(0) / 3
		assert_true(triangles <= BUDGET, "%d triangles" % triangles)
		var material := mesh.surface_get_material(0) as BaseMaterial3D
		for picture: Texture2D in [material.albedo_texture, material.normal_texture]:
			assert_eq(picture.get_width(), PICTURE_SIZE)
			assert_true(picture.get_image().has_mipmaps(), "or it shimmers at game size")
		made.free()


func test_iron_and_padding_never_bend_and_end_below_the_knee() -> void:
	for piece in GREAVES:
		var made := piece.instantiate()
		var mesh := _mesh_of(made)
		var at: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for side: String in ["Left", "Right"]:
			var knee := _joint(made, side + "LowerLeg")
			var ankle := _joint(made, side + "Foot")
			var share := _share(mesh, side + "LowerLeg")
			var top := -INF
			var front := 0
			var bent := 0
			for i in at.size():
				if signf(at[i].x) != signf(knee.x) or at[i].y < ankle.y + OVER_THE_SHOE:
					continue
				# the plate and the front of the padding stand ahead of the shin bone
				if at[i].y < knee.y - TOP and at[i].z > knee.z + 0.05:
					front += 1
					bent += 1 if share[i] < 0.999 else 0
				if share[i] > 0.999:
					top = maxf(top, at[i].y)
			assert_true(front > 25, "%d points in front" % front)
			assert_eq(bent, 0, "%s: points of the plate that bend with the knee" % side)
			assert_true(absf(knee.y - top - TOP) <= TOP_OFF, "%.3f below it" % (knee.y - top))
		made.free()


func test_he_stands_as_high_as_in_his_old_boots() -> void:
	for hero in 2:
		_dress(hero)
		var old := INF
		for at: Vector3 in _character().mesh.surface_get_arrays(KIT)[Mesh.ARRAY_VERTEX]:
			old = minf(old, at.y)
		var made := GREAVES[hero].instantiate()
		var new := INF
		for at: Vector3 in _mesh_of(made).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			new = minf(new, at.y)
		assert_true(absf(new - old) <= SOLE_OFF, "%.1f mm" % (1000.0 * (new - old)))
		made.free()


func test_his_old_boots_go_and_his_trousers_stay_whole() -> void:
	for hero in 2:
		_dress(hero)
		var picture := (load(COVERS[hero]) as Texture2D).get_image()
		assert_eq(_alphas(picture, 0).count(GONE), 0, "his skin stays")
		var alphas := _alphas(picture, KIT)
		assert_true(alphas.count(GONE) > 2500, "%d points" % alphas.count(GONE))
		var arrays := _character().mesh.surface_get_arrays(KIT)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var outer := _outer_side(arrays)
		var knee := _joint(_body, "LeftLowerLeg").y
		# the shader leaves out every triangle that has such a corner, whole
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var holes := 0
		for i in range(0, corners.size(), 3):
			var three := [corners[i], corners[i + 1], corners[i + 2]]
			var high := three.any(func(k: int) -> bool: return at[k].y > knee + HOSE - HOSE_EDGE)
			var out := three.all(func(k: int) -> bool: return outer[k] == 1)
			if high and out and three.any(func(k: int) -> bool: return alphas[k] == GONE):
				holes += 1
		assert_eq(holes, 0, "triangles of his trousers missing above the hose")


func test_only_the_outer_side_of_his_trousers_is_pressed() -> void:
	for hero in 2:
		_dress(hero)
		var alphas := _alphas((load(COVERS[hero]) as Texture2D).get_image(), KIT)
		var outer := _outer_side(_character().mesh.surface_get_arrays(KIT))
		var wrong := 0
		for i in alphas.size():
			wrong += 1 if alphas[i] == PRESSED and outer[i] == 0 else 0
		assert_true(alphas.count(PRESSED) > 20, "%d points" % alphas.count(PRESSED))
		assert_eq(wrong, 0, "points pressed out through the boot")


func test_a_plate_of_iron_closes_the_calf() -> void:
	for piece in GREAVES:
		var made := piece.instantiate()
		var mesh := _mesh_of(made)
		var arrays := mesh.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var faces := PackedVector3Array()
		for k in corners:
			faces.append(at[k])
		var solid := TriangleMesh.new()
		solid.create_from_faces(faces)
		for side: String in ["Left", "Right"]:
			var knee := _joint(made, side + "LowerLeg")
			var ankle := _joint(made, side + "Foot")
			var picture := (mesh.mesh.surface_get_material(0) as BaseMaterial3D).metallic_texture
			assert_true(picture != null, "a picture of what is metal")
			for down: float in [0.34, 0.5, 0.8]:
				var on := knee.lerp(ankle, down)
				var hit := solid.intersect_ray(on + Vector3(0, 0, -0.3), Vector3(0, 0, 1))
				assert_true(not hit.is_empty(), "%s: open behind at %.2f" % [side, down])
				assert_true(
					_metal(arrays, picture, hit["face_index"]) > 0.25, "%s %.2f" % [side, down]
				)
		made.free()


func test_hose_covers_the_knee_and_the_skin_under_it_is_pressed_in() -> void:
	for hero in 2:
		_dress(hero)
		var made := GREAVES[hero].instantiate()
		var knee := _joint(made, "LeftLowerLeg")
		var top := -INF
		for at: Vector3 in _mesh_of(made).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			top = maxf(top, at.y if at.z > knee.z + 0.03 else -INF)
		assert_true(absf(top - knee.y - HOSE) < 0.005, "%.3f above the knee" % (top - knee.y))
		made.free()
		var alphas := _alphas((load(COVERS[hero]) as Texture2D).get_image(), 0)
		var skin: PackedVector3Array = _character().mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var bare := 0
		for i in skin.size():
			var up := skin[i].y - knee.y
			if up < HOSE_BEHIND - HOSE_EDGE and up > -KNEE_SKIN and alphas[i] != PRESSED:
				bare += 1
		assert_eq(bare, 0, "points of skin at the knee that could come through")


## How metallic one triangle of a piece is painted, in its middle.
func _metal(arrays: Array, picture: Texture2D, face: int) -> float:
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv := (
		(uvs[corners[face * 3]] + uvs[corners[face * 3 + 1]] + uvs[corners[face * 3 + 2]]) / 3.0
	)
	var image := picture.get_image()
	if image.is_compressed():
		image.decompress()
	return image.get_pixelv(Vector2i(uv * image.get_width())).b


## What the covers picture says about every point of one of the body's surfaces.
func _alphas(picture: Image, row: int) -> PackedByteArray:
	var out := PackedByteArray()
	for uv: Vector2 in _character().mesh.surface_get_arrays(row)[Mesh.ARRAY_TEX_UV]:
		var dot := Vector2i((uv.posmod(1.0) + Vector2(0, row)) * picture.get_width())
		out.append(picture.get_pixelv(dot).a8)
	return out


## 1 for every point that faces away from the middle of its shin, 0 for the cloth's inner side.
func _outer_side(arrays: Array) -> PackedByteArray:
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var out := PackedByteArray()
	for i in at.size():
		var side := "Left" if at[i].x > 0.0 else "Right"
		var knee := _joint(_body, side + "LowerLeg")
		var ankle := _joint(_body, side + "Foot")
		var off := at[i] - knee.lerp(ankle, (at[i].y - knee.y) / (ankle.y - knee.y))
		out.append(1 if off.x * normals[i].x + off.z * normals[i].z > 0.0 else 0)
	return out


func test_what_hauberk_and_greaves_cover_is_blended_once() -> void:
	_dress(0)
	_gear.wear(CHEST, HAUBERK)
	_gear.wear(BOOTS, GREAVES[0])
	var both := _covers()
	assert_eq(both.resource_path, "", "the two together, made here")
	_gear.take_off(BOOTS)
	_gear.take_off(CHEST)
	assert_false(ResourceLoader.has_cached(COVERS[0]), "the single picture is let go")
	_gear.wear(CHEST, HAUBERK)
	_gear.wear(BOOTS, GREAVES[0])
	assert_eq(_covers(), both, "the same picture again, not read back a second time")
	_gear.take_off(CHEST)
	assert_eq(_covers().resource_path, COVERS[0])
