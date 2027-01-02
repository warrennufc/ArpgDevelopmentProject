extends "res://tests/test_case.gd"
## The mail shirt on both heroes: it keeps to docs/design/gear/armour.md, leaves the ember
## free, and presses what is under it flat while it is worn, and only then.

const COIF := preload("res://assets/models/gear/riveted_coif_soldier.glb")
const BODIES: Array[PackedScene] = [
	preload("res://assets/models/soldier/soldier.glb"),
	preload("res://assets/models/shieldmaiden/shieldmaiden.glb"),
]
const HAUBERKS: Array[PackedScene] = [
	preload("res://assets/models/gear/riveted_hauberk_soldier.glb"),
	preload("res://assets/models/gear/riveted_hauberk_shieldmaiden.glb"),
]
const COIFS: Array[PackedScene] = [
	COIF,
	preload("res://assets/models/gear/riveted_coif_shieldmaiden.glb"),
]
const COVERS: Array[Texture2D] = [
	preload("res://assets/models/gear/riveted_hauberk_soldier_covers.png"),
	preload("res://assets/models/gear/riveted_hauberk_shieldmaiden_covers.png"),
]
const HEAD := WornGear.Slot.HEAD
const CHEST := WornGear.Slot.CHEST
const CHEST_BUDGET := 12000
const PICTURE_SIZE := 2048
## The coat's hem over the knee, and how far it may be off.
const HEM := 0.03
const HEM_OFF := 0.01
## Middle of the ember's stone on him and on her, and the room round it (an 8 cm opening).
const EMBERS := [1.388, 1.296]
const OPENING := 0.035
const PRESSED := &"covers_row"
## The covers picture's alpha for rags that are left out, and where they may be: round each armpit.
const GONE := 255
const ARMPIT := Vector3(-0.01, -0.14, 0.0)
const AROUND := 0.12
const KIT_ROW := 1
## Two layers that face the same way have to lie this far apart, or they flicker through each other.
const APART := 0.001
## Below this lies the skirt, whose inside is seen when he runs, leaps or falls.
const SKIRT := 0.9
## Metal of the mail's rings (0 to 1): with more they turn into white specks in a strong
## light, with less they look like knitting.
const RING_METAL := Vector2(0.35, 0.5)
## The lightest a ring is painted. Rings at 0.5 and over made a lit back glare.
const RING_LIGHTEST := 0.48
## Shoulder plates keep their bold highlight.
const PLATE_METAL := 0.7
## On the mail: behind him, this far to either side and from so low to so high, in metres.
const BACK := Vector3(0.1, 1.0, 1.4)
const NAPE := Vector3(0.1, 1.45, 1.55)
## The pale collar of the coat lies at least this far from any point of the coif's cape, or it
## comes out through the cape when a blow lifts his shoulders. Measured from so far below the
## neck and to either side, where the cape is; a coat's light is over PALE, its lining's is not.
const COLLAR_UNDER := 0.008
const COLLAR_AT := Vector2(0.235, 0.07)
const PALE := 0.35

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


func _shaders() -> Array:
	var body := _character()
	return range(body.mesh.get_surface_count()).map(
		func(i: int) -> Shader: return (body.get_active_material(i) as ShaderMaterial).shader
	)


func _rows() -> Array:
	var body := _character()
	var rows := []
	for i in body.mesh.get_surface_count():
		rows.append((body.get_active_material(i) as ShaderMaterial).get_shader_parameter(PRESSED))
	return rows


func _covers() -> Texture2D:
	var body := _character()
	return (body.get_active_material(0) as ShaderMaterial).get_shader_parameter(&"covers")


func test_it_goes_on_with_the_coif_and_only_on_its_own_hero() -> void:
	_dress(0)
	assert_true(_gear.wear(HEAD, COIF), "coif")
	assert_true(_gear.wear(CHEST, HAUBERKS[0]), "hauberk")
	assert_true(_gear.is_wearing(HEAD) and _gear.is_wearing(CHEST))
	for hero in 2:
		_dress(hero)
		var skeleton := _gear.get_parent() as Skeleton3D
		assert_true(WornGear.fits(HAUBERKS[hero], skeleton), "his own")
		assert_false(WornGear.fits(HAUBERKS[1 - hero], skeleton), "the other's")


func test_skin_and_rags_are_pressed_flat_only_while_it_is_worn() -> void:
	for hero in 2:
		_dress(hero)
		_gear.wear(CHEST, HAUBERKS[hero])
		assert_eq(_rows(), [0, 1], "skin reads the upper half, rags the lower")
		assert_eq(_covers(), COVERS[hero])
		_gear.take_off(CHEST)
		assert_eq(_rows(), [-1, -1], "off again")


func test_a_head_piece_does_not_undo_it() -> void:
	_dress(0)
	_gear.wear(CHEST, HAUBERKS[0])
	_gear.wear(HEAD, COIF)
	_gear.take_off(HEAD)
	assert_eq(_rows(), [0, 1])


func test_only_covered_rags_are_drawn_with_the_slower_shader() -> void:
	_dress(0)
	_gear.wear(HEAD, COIF)
	assert_eq(
		_shaders(), [PainterlyLook.PAINTERLY, PainterlyLook.PAINTERLY], "the coif covers none"
	)
	_gear.wear(CHEST, HAUBERKS[0])
	assert_eq(_shaders(), [PainterlyLook.PAINTERLY, WornGear.UNDER_ARMOUR])
	assert_true(WornGear.UNDER_ARMOUR.code.contains("#define HIDES_UNDER_ARMOUR"))
	assert_false(PainterlyLook.PAINTERLY.code.contains("#define"), "all else stays fast")
	_gear.take_off(CHEST)
	assert_eq(_shaders(), [PainterlyLook.PAINTERLY, PainterlyLook.PAINTERLY], "off again")


func test_the_shirt_is_left_out_under_both_arms_and_nowhere_else() -> void:
	for hero in 2:
		_dress(hero)
		var skeleton := _gear.get_parent() as Skeleton3D
		var shoulder := skeleton.get_bone_global_rest(skeleton.find_bone("LeftUpperArm")).origin
		var picture := COVERS[hero].get_image()
		var body := _character()
		for row in 2:
			var arrays := body.mesh.surface_get_arrays(row)
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var gone := {-1.0: 0, 1.0: 0}
			var astray := 0
			for i in at.size():
				var dot := Vector2i((uv[i].posmod(1.0) + Vector2(0, row)) * picture.get_width())
				if picture.get_pixelv(dot).a8 < GONE:
					continue
				var side := signf(at[i].x)
				gone[side] += 1
				var mirrored := Vector3(absf(at[i].x), at[i].y, at[i].z)
				astray += 1 if mirrored.distance_to(shoulder + ARMPIT) > AROUND + 0.001 else 0
			assert_eq(astray, 0, "hero %d, surface %d" % [hero, row])
			for side: float in gone:
				if row == KIT_ROW:
					assert_true(gone[side] > 300, "%d points on side %d" % [gone[side], side])
				else:
					assert_eq(gone[side], 0, "his skin stays, or there would be a hole in him")


func test_what_two_pieces_cover_is_added_up() -> void:
	_dress(0)
	_gear.wear(CHEST, HAUBERKS[0])
	var other := Image.create_empty(1024, 2048, false, Image.FORMAT_RGBA8)
	var before := COVERS[0].get_image()
	var free := 0
	while before.get_pixel(free, 0).a > 0.0:
		free += 1
	other.set_pixel(free, 0, Color.WHITE)
	_gear._covers[HEAD] = ImageTexture.create_from_image(other)
	_gear._press_flat()
	var all := _covers().get_image()
	assert_eq(all.get_pixel(free, 0).a, 1.0, "the second's")
	var kept := _dots(before)
	assert_eq(_dots(all), kept + 1)
	assert_true(kept > 2000, "%d dots" % kept)
	_gear._covers[HEAD] = COVERS[0]
	_gear._press_flat()
	assert_eq(_gone(_covers().get_image()), _gone(before), "pressed twice is still only pressed")


func test_budget_and_pictures() -> void:
	for piece in HAUBERKS:
		var made := piece.instantiate()
		var mesh := _mesh_of(made).mesh
		assert_eq(mesh.get_surface_count(), 1, "one draw call")
		var triangles: int = mesh.surface_get_array_index_len(0) / 3
		assert_true(triangles <= CHEST_BUDGET, "%d triangles" % triangles)
		var material := mesh.surface_get_material(0) as BaseMaterial3D
		for picture: Texture2D in [material.albedo_texture, material.normal_texture]:
			assert_eq(picture.get_width(), PICTURE_SIZE)
			assert_true(picture.get_image().has_mipmaps(), "or the rings shimmer at game size")
		made.free()


func test_mail_is_half_metal_and_has_no_pale_rings() -> void:
	for hero in 2:
		_check_rings(HAUBERKS[hero], BACK, 100)
		_check_rings(COIFS[hero], NAPE, 10)


func test_the_shoulder_plates_keep_their_highlight() -> void:
	for piece in HAUBERKS:
		var made := piece.instantiate()
		var metal := _picture(made, BaseMaterial3D.TEXTURE_METALLIC)
		var bright := 0
		for y in range(0, metal.get_height(), 4):
			for x in range(0, metal.get_width(), 4):
				bright += 1 if metal.get_pixel(x, y).b >= PLATE_METAL else 0
		assert_true(bright > 5000, "%d points of bare iron" % bright)
		made.free()


func test_the_coats_collar_lies_well_under_the_cape() -> void:
	for hero in 2:
		var coif := COIFS[hero].instantiate()
		var cape: PackedVector3Array = _mesh_of(coif).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var collar := _collar_of(HAUBERKS[hero])
		assert_true(collar.size() > 50, "%d points of the collar" % collar.size())
		var nearest := INF
		for at in collar:
			for over in cape:
				nearest = minf(nearest, at.distance_to(over))
		assert_true(nearest >= COLLAR_UNDER, "%.1f mm under it" % (1000.0 * nearest))
		coif.free()


func test_the_coat_ends_above_the_knee_and_the_ember_is_free() -> void:
	for hero in 2:
		var made := HAUBERKS[hero].instantiate()
		var skeleton: Skeleton3D = made.find_children("*", "Skeleton3D", true, false)[0]
		var knee := skeleton.get_bone_global_rest(skeleton.find_bone("LeftLowerLeg")).origin.y
		var lowest := INF
		var nearest := INF
		for at: Vector3 in _mesh_of(made).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			lowest = minf(lowest, at.y)
			if at.z > 0.05:
				nearest = minf(nearest, Vector2(at.x, at.y - EMBERS[hero]).length())
		var over := lowest - knee
		assert_true(absf(over - HEM) <= HEM_OFF, "hem %.0f mm over the knee" % (1000.0 * over))
		assert_true(nearest >= OPENING, "%.0f mm from the ember" % (1000.0 * nearest))
		made.free()


func test_no_two_layers_of_the_skirt_lie_in_the_same_place() -> void:
	for piece in HAUBERKS:
		var made := piece.instantiate()
		var arrays := _mesh_of(made).mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var faces: Array[PackedVector3Array] = []
		for i in range(0, corners.size(), 3):
			var face := PackedVector3Array([at[corners[i]], at[corners[i + 1]], at[corners[i + 2]]])
			if maxf(face[0].y, maxf(face[1].y, face[2].y)) < SKIRT:
				faces.append(face)
		assert_true(faces.size() > 1500, "%d faces" % faces.size())
		var twice := 0
		for i in faces.size():
			twice += 1 if _has_a_twin(i, faces) else 0
		assert_eq(twice, 0, "%d of %d faces" % [twice, faces.size()])
		made.free()


func test_the_shoulder_iron_never_bends() -> void:
	for piece in HAUBERKS:
		var made := piece.instantiate()
		var mesh := _mesh_of(made)
		var arrays := mesh.mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var each := bones.size() / count
		var stiff := {&"LeftShoulderHalf": 0, &"RightShoulderHalf": 0}
		for i in count:
			for k in range(i * each, (i + 1) * each):
				var bone := mesh.skin.get_bind_name(bones[k])
				if stiff.has(bone) and weights[k] > 0.99:
					stiff[bone] += 1
		for side: StringName in stiff:
			assert_true(stiff[side] > 250, "%s: %d points" % [side, stiff[side]])
		made.free()


## Looks at the picture round every point of the mail on his back.
func _check_rings(piece: PackedScene, where: Vector3, least: int) -> void:
	var made := piece.instantiate()
	var metal := _picture(made, BaseMaterial3D.TEXTURE_METALLIC)
	var colour := _picture(made, BaseMaterial3D.TEXTURE_ALBEDO)
	var arrays := _mesh_of(made).mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var rings := 0
	var most := 0.0
	var lightest := 0.0
	for i in at.size():
		if at[i].z > 0.0 or absf(at[i].x) > where.x or at[i].y < where.y or at[i].y > where.z:
			continue
		for step in 64:
			var dot := Vector2i(uv[i] * metal.get_width()) + Vector2i(step % 8, step / 8)
			dot = dot.clamp(Vector2i.ZERO, metal.get_size() - Vector2i.ONE)
			var bare := metal.get_pixelv(dot).b
			rings += 1 if bare >= RING_METAL.x else 0
			most = maxf(most, bare)
			lightest = maxf(lightest, colour.get_pixelv(dot).get_luminance() if bare > 0.0 else 0.0)
	assert_true(rings > least * 10, "%d dots of iron" % rings)
	assert_true(most <= RING_METAL.y, "metal %.2f" % most)
	assert_true(lightest <= RING_LIGHTEST, "lightness %.2f" % lightest)
	made.free()


## The points of the coat's own pale cloth round his neck.
func _collar_of(piece: PackedScene) -> PackedVector3Array:
	var made := piece.instantiate()
	var metal := _picture(made, BaseMaterial3D.TEXTURE_METALLIC)
	var colour := _picture(made, BaseMaterial3D.TEXTURE_ALBEDO)
	var skeleton: Skeleton3D = made.find_children("*", "Skeleton3D", true, false)[0]
	var neck := skeleton.get_bone_global_rest(skeleton.find_bone("Neck")).origin.y
	var arrays := _mesh_of(made).mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var found := PackedVector3Array()
	for i in at.size():
		if at[i].y < neck - COLLAR_AT.y or absf(at[i].x) > COLLAR_AT.x:
			continue
		var bare := 0.0
		var light := 0.0
		for step in 64:
			var dot := Vector2i(uv[i] * metal.get_width()) + Vector2i(step % 8 - 4, step / 8 - 4)
			dot = dot.clamp(Vector2i.ZERO, metal.get_size() - Vector2i.ONE)
			bare = maxf(bare, metal.get_pixelv(dot).b)
			light = maxf(light, colour.get_pixelv(dot).get_luminance())
		if bare < 0.05 and light > PALE:
			found.append(at[i])
	made.free()
	return found


func _picture(made: Node, which: BaseMaterial3D.TextureParam) -> Image:
	var material := _mesh_of(made).mesh.surface_get_material(0) as BaseMaterial3D
	var image := material.get_texture(which).get_image()
	image.decompress()
	return image


## Whether another face, turned the same way, lies over or under the middle of this one.
func _has_a_twin(index: int, faces: Array[PackedVector3Array]) -> bool:
	var face := faces[index]
	var middle := (face[0] + face[1] + face[2]) / 3.0
	var out := (face[1] - face[0]).cross(face[2] - face[0]).normalized()
	for i in faces.size():
		var other := faces[i]
		if absf(other[0].x - middle.x) > 0.06 or absf(other[0].y - middle.y) > 0.06:
			continue
		if i == index or (other[1] - other[0]).cross(other[2] - other[0]).dot(out) <= 0.0:
			continue
		# A ray, not a segment: Godot takes one of 2 mm for parallel to everything.
		var from := middle - out * 0.01
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			from, out, other[0], other[1], other[2]
		)
		if hit != null and absf((hit as Vector3).distance_to(from) - 0.01) < APART:
			return true
	return false


## Dots of a covers picture that the shader leaves out, by its own limit of 0.99.
func _gone(image: Image) -> int:
	return _dots(image, 253)


func _dots(image: Image, least := 128) -> int:
	var count := 0
	var bytes := image.get_data()
	for i in range(3, bytes.size(), 4):
		count += 1 if bytes[i] >= least else 0
	return count


func _mesh_of(made: Node) -> MeshInstance3D:
	return made.find_children("*", "MeshInstance3D", true, false)[0]
