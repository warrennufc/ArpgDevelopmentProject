extends "res://tests/test_case.gd"
## The gauntlets on both heroes: they keep to docs/design/gear/armour.md, their iron never bends,
## they lie close to the hand that holds the weapon, and take the place of his bare hands.

const BODIES: Array[PackedScene] = [
	preload("res://assets/models/soldier/soldier.glb"),
	preload("res://assets/models/shieldmaiden/shieldmaiden.glb"),
]
const GAUNTLETS: Array[PackedScene] = [
	preload("res://assets/models/gear/riveted_gauntlets_soldier.glb"),
	preload("res://assets/models/gear/riveted_gauntlets_shieldmaiden.glb"),
]
const GLOVES := WornGear.Slot.GLOVES
const BUDGET := 2000
const PICTURE_SIZE := 1024
## The cuff's upper edge above the wrist, and how far it may be off.
const CUFF := 0.14
const CUFF_OFF := 0.002
## No bare skin may be missing higher than this above the wrist: there the glove ends.
const OVER_THE_GLOVE := 0.055
## The glove may be this much thicker than the hand, or the grip moves.
const THICK := 0.003
## The covers picture's alpha for points left out.
const GONE := 255
const SKIN := 0
const KIT := 1
const FINGERS: Array[String] = ["Thumb", "Index", "Middle", "Ring", "Little"]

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


func _look(row: int) -> ShaderMaterial:
	var character: MeshInstance3D = _body.find_children("Character", "MeshInstance3D")[0]
	return character.get_active_material(row) as ShaderMaterial


func _points(node: Node, pattern: String, surface := 0) -> PackedVector3Array:
	var mesh: MeshInstance3D = node.find_children(pattern, "MeshInstance3D", true, false)[0]
	return mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]


func _joint(bone: String) -> Vector3:
	var skeleton := _gear.get_parent() as Skeleton3D
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin


## Metres above the wrist, along the forearm, on the side of the body [param at] is on.
func _above_wrist(at: Vector3) -> float:
	var side := "Left" if at.x > 0.0 else "Right"
	var wrist := _joint(side + "Hand")
	return (at - wrist).dot((_joint(side + "LowerArm") - wrist).normalized())


func test_each_hero_wears_their_own_pair() -> void:
	for hero in 2:
		_dress(hero)
		assert_true(_gear.wear(GLOVES, GAUNTLETS[hero]), "goes on")
		assert_false(WornGear.fits(GAUNTLETS[1 - hero], _gear.get_parent()), "the other's")


func test_budget_and_pictures() -> void:
	for piece in GAUNTLETS:
		var made := piece.instantiate()
		var mesh := (
			(made.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		)
		assert_eq(mesh.get_surface_count(), 1, "one draw call for the pair")
		var triangles: int = mesh.surface_get_array_index_len(0) / 3
		assert_true(triangles <= BUDGET, "%d triangles" % triangles)
		var material := mesh.surface_get_material(0) as BaseMaterial3D
		for picture: Texture2D in [material.albedo_texture, material.normal_texture]:
			assert_eq(picture.get_width(), PICTURE_SIZE)
			assert_true(picture.get_image().has_mipmaps(), "or it shimmers at game size")
		made.free()


func test_the_iron_never_bends_and_the_cuff_ends_where_design_wants_it() -> void:
	for hero in 2:
		_dress(hero)
		_gear.wear(GLOVES, GAUNTLETS[hero])
		var mesh: MeshInstance3D = _body.find_children("Hands_*", "MeshInstance3D", true, false)[0]
		var at: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var top := 0.0
		for point in at:
			top = maxf(top, _above_wrist(point))
		assert_true(absf(top - CUFF) <= CUFF_OFF, "%.0f mm above the wrist" % (1000.0 * top))
		# every sheet and stud is a piece of its own, and only the two gloves may bend
		var bending := 0
		var rigid := 0
		for piece in _pieces(mesh):
			if piece.size() == 1:
				rigid += 1
			else:
				bending += 1
		assert_eq(bending, 2, "pieces that hang on more than one bone")
		assert_true(rigid >= 2 * (1 + FINGERS.size()), "%d pieces of iron" % rigid)


## For each loose piece of a mesh, the bones it hangs on.
func _pieces(mesh: MeshInstance3D) -> Array[Dictionary]:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var first := {}  # the same place twice is a cut in the picture, not in the mesh
	var joined := PackedInt32Array()
	for i in at.size():
		joined.append(first.get_or_add(at[i].snappedf(0.00001), i))
	for i in corners.size():
		var a := _root(joined, corners[i])
		joined[a] = _root(joined, corners[i - i % 3])
	var found := {}
	var each := bones.size() / at.size()
	for i in at.size():
		var on: Dictionary = found.get_or_add(_root(joined, i), {})
		for k in range(i * each, (i + 1) * each):
			if weights[k] > 0.001:
				on[bones[k]] = true
	var out: Array[Dictionary] = []
	out.assign(found.values())
	return out


func _root(joined: PackedInt32Array, i: int) -> int:
	while joined[i] != i:
		i = joined[i]
	return i


## Seen from behind a sheet is not drawn at all: hers once had no plate on the hand.
func test_the_plates_on_the_hand_face_outwards() -> void:
	for hero in 2:
		_dress(hero)
		_gear.wear(GLOVES, GAUNTLETS[hero])
		var mesh: MeshInstance3D = _body.find_children("Hands_*", "MeshInstance3D", true, false)[0]
		var arrays := mesh.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for side: String in ["Left", "Right"]:
			var knuckle := _joint(side + "MiddleProximal")
			var ahead := (knuckle - _joint(side + "Hand")).normalized()
			var curl := _joint(side + "MiddleDistal") - knuckle
			var back := -(curl - ahead * curl.dot(ahead)).normalized()
			var spot := _joint(side + "Hand").lerp(knuckle, 0.5)
			# the outermost sheet over the middle of the hand's back, from outside: glove or plate
			var height := 0.0
			for i in range(0, corners.size(), 3):
				var a := at[corners[i]]
				var b := at[corners[i + 1]]
				var c := at[corners[i + 2]]
				if (c - a).cross(b - a).dot(back) <= 0.0:
					continue  # not drawn from there
				var hit: Variant = Geometry3D.ray_intersects_triangle(
					spot + back * 0.1, -back, a, b, c
				)
				if hit != null:
					height = maxf(height, back.dot((hit as Vector3) - spot))
			var skin := 0.0
			for point in _skin():
				var off := point - spot
				if (off - back * off.dot(back)).length() < 0.012:
					skin = maxf(skin, off.dot(back))
			assert_true(height - skin > 0.004, "%.1f mm over his skin" % (1000 * (height - skin)))


func test_the_glove_is_no_thicker_than_the_grip_allows() -> void:
	for hero in 2:
		_dress(hero)
		_gear.wear(GLOVES, GAUNTLETS[hero])
		var glove := _points(_body, "Hands_*")
		for side: String in ["Left", "Right"]:
			# the furthest point of hand and of glove, past every fingertip
			for finger in FINGERS:
				var tip := _joint(side + finger + "Distal")
				var along := (tip - _joint(side + finger + "Proximal")).normalized()
				var longer := _reach(glove, tip, along) - _reach(_skin(), tip, along)
				assert_true(absf(longer) <= THICK, "%s: %.1f mm" % [finger, 1000.0 * longer])


func test_his_palm_is_no_thicker_than_the_grip_allows() -> void:
	for hero in 2:
		_dress(hero)
		_gear.wear(GLOVES, GAUNTLETS[hero])
		var mesh: MeshInstance3D = _body.find_children("Hands_*", "MeshInstance3D", true, false)[0]
		var arrays := mesh.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var knuckle := _joint("LeftMiddleProximal")
		var ahead := (knuckle - _joint("LeftHand")).normalized()
		var curl := _joint("LeftMiddleDistal") - knuckle
		var down := (curl - ahead * curl.dot(ahead)).normalized()
		for share: float in [0.4, 0.6, 0.8, 1.0]:
			var spot := _joint("LeftHand").lerp(knuckle, share)
			var skin := _furthest(_skin(), _skin_corners(), spot, down)
			var hide := _furthest(at, corners, spot, down)
			assert_true(skin > 0.005 and hide >= skin, "the palm is there, inside the glove")
			assert_true(hide - skin <= THICK, "%.1f mm" % (1000.0 * (hide - skin)))


func _skin_corners() -> PackedInt32Array:
	var character: MeshInstance3D = _body.find_children("Character", "MeshInstance3D")[0]
	return character.mesh.surface_get_arrays(SKIN)[Mesh.ARRAY_INDEX]


## Where a line from [param spot] along [param way] leaves the mesh, within a hand's depth.
func _furthest(
	at: PackedVector3Array, corners: PackedInt32Array, spot: Vector3, way: Vector3
) -> float:
	var far := 0.0
	for i in range(0, corners.size(), 3):
		if at[corners[i]].distance_squared_to(spot) > 0.01:
			continue
		# in centimetres: Godot takes a triangle of 3 mm for an edge seen side on, and misses it
		var three: Array[Vector3] = []
		for k in 3:
			three.append((at[corners[i + k]] - spot) * 100.0)
		var hit: Variant = Geometry3D.segment_intersects_triangle(
			Vector3.ZERO, way * 6.0, three[0], three[1], three[2]
		)
		if hit != null:
			far = maxf(far, way.dot(hit as Vector3) / 100.0)
	return far


func _skin() -> PackedVector3Array:
	return _points(_body, "Character", SKIN)


## How far the points round a fingertip reach past it.
func _reach(points: PackedVector3Array, tip: Vector3, along: Vector3) -> float:
	var far := 0.0
	for at in points:
		var off := at - tip
		if off.length() < 0.045 and (off - along * off.dot(along)).length() < 0.012:
			far = maxf(far, off.dot(along))
	return far


func test_his_bare_hands_go_and_his_arms_stay() -> void:
	for hero in 2:
		_dress(hero)
		_gear.wear(GLOVES, GAUNTLETS[hero])
		var covers := (_look(SKIN).get_shader_parameter(&"covers") as Texture2D).get_image()
		var character: MeshInstance3D = _body.find_children("Character", "MeshInstance3D")[0]
		var arrays := character.mesh.surface_get_arrays(SKIN)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var gone := PackedByteArray()
		for spot in uv:
			var dot := Vector2i(spot.posmod(1.0) * covers.get_width())
			gone.append(1 if covers.get_pixelv(dot).a8 == GONE else 0)
		var left := 0
		for i in at.size():
			for side: String in ["Left", "Right"]:
				if at[i].distance_to(_joint(side + "MiddleProximal")) < 0.08:
					left += 1 - gone[i]
		assert_eq(left, 0, "points of bare hand still drawn in the glove")
		# the shader leaves out every triangle that has such a corner, whole
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var holes := 0
		for i in range(0, corners.size(), 3):
			var three := [corners[i], corners[i + 1], corners[i + 2]]
			if three.any(func(k: int) -> bool: return gone[k] == 1):
				for k: int in three:
					holes += 1 if _above_wrist(at[k]) > OVER_THE_GLOVE else 0
		assert_eq(holes, 0, "skin missing above the glove")


func test_only_gloves_make_the_skin_dearer_to_draw() -> void:
	_dress(0)
	assert_eq(_look(SKIN).shader, PainterlyLook.PAINTERLY)
	_gear.wear(GLOVES, GAUNTLETS[0])
	assert_eq(_look(SKIN).shader, WornGear.UNDER_ARMOUR, "his hands can be left out")
	_gear.take_off(GLOVES)
	assert_eq(_look(SKIN).shader, PainterlyLook.PAINTERLY)
	assert_eq(_look(SKIN).get_shader_parameter(&"covers"), null, "his hands are back")
