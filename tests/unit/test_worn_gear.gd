extends "res://tests/test_case.gd"
## Armour on the hero: it follows his skeleton, hides his hair, comes off again
## without a trace, and each piece keeps to the limits in docs/design/gear/armour.md.

const BODY := preload("res://assets/models/soldier/soldier.glb")
const COIF := preload("res://assets/models/gear/riveted_coif_soldier.glb")
const HER_COIF := preload("res://assets/models/gear/riveted_coif_shieldmaiden.glb")
const HER_REST := "res://docs/art/blender/heroes/skeleton_rest_female.json"
const HEAD := WornGear.Slot.HEAD
## Upper edge of the ember's stone on him and on her, and the room a head piece leaves it.
const EMBER_TOPS := [1.416, 1.323]
const EMBER_ROOM := 0.04
## The cape ends 15 cm from the midline, give or take one.
const CAPE := 0.16
## Above this, against the head joint, there is iron and the mail pressed under it.
const RIM := 0.014
const HEAD_BUDGET := 3500
const PICTURE_SIZE := 1024

var _body: Node3D
var _skeleton: Skeleton3D
var _gear: WornGear


func before_each() -> void:
	_body = BODY.instantiate()
	tree.root.add_child(_body)
	_skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	_gear = WornGear.new()
	_skeleton.add_child(_gear)


func after_each() -> void:
	_body.free()


func _meshes(of: Node, pattern := "*") -> Array[Node]:
	return of.find_children(pattern, "MeshInstance3D", true, false)


func test_a_coif_goes_on_and_hides_his_hair_but_not_his_head() -> void:
	var bare := _meshes(_body).size()
	assert_true(_gear.wear(HEAD, COIF), "fits him")
	assert_true(_gear.is_wearing(HEAD))
	assert_eq(_meshes(_body).size(), bare + 1)
	assert_false((_meshes(_body, "Head_Hair")[0] as MeshInstance3D).visible, "hair")
	assert_true((_meshes(_body, "Character")[0] as MeshInstance3D).visible, "body and scalp")


func test_it_is_drawn_on_his_own_skeleton_with_the_painted_look() -> void:
	_gear.wear(HEAD, COIF)
	var coif := _meshes(_body, "Head_Riveted_Coif")[0] as MeshInstance3D
	assert_eq(coif.get_node(coif.skeleton), _skeleton)
	assert_true(coif.get_surface_override_material(0) is ShaderMaterial)
	for bind in coif.skin.get_bind_count():
		assert_true(_skeleton.find_bone(coif.skin.get_bind_name(bind)) >= 0)


func test_taking_it_off_writes_no_error() -> void:
	var errors := Errors.new()
	_gear.wear(HEAD, COIF)
	OS.add_logger(errors)
	_gear.take_off(HEAD)
	await tree.process_frame
	await tree.process_frame
	OS.remove_logger(errors)
	assert_eq(errors.found, [])


func test_taking_it_off_leaves_him_as_he_was() -> void:
	var bare := _meshes(_body).size()
	_gear.wear(HEAD, COIF)
	_gear.take_off(HEAD)
	assert_eq(_meshes(_body).size(), bare)
	assert_true((_meshes(_body, "Head_Hair")[0] as MeshInstance3D).visible)
	assert_false(_gear.is_wearing(HEAD))


func test_a_second_piece_replaces_the_first() -> void:
	_gear.wear(HEAD, COIF)
	var worn := _meshes(_body).size()
	_gear.wear(HEAD, COIF)
	assert_eq(_meshes(_body).size(), worn)


func test_every_change_is_told_once() -> void:
	var told := [0]
	_gear.changed.connect(func() -> void: told[0] += 1)
	_gear.take_off(HEAD)
	assert_eq(told[0], 0, "nothing was on")
	_gear.wear(HEAD, COIF)
	assert_eq(told[0], 1, "on")
	_gear.wear(HEAD, COIF)
	assert_eq(told[0], 2, "swapped")
	_gear.take_off(HEAD)
	assert_eq(told[0], 3, "off")


func test_the_other_heros_coif_does_not_fit_him() -> void:
	_gear.wear(HEAD, COIF)
	assert_false(WornGear.fits(HER_COIF, _skeleton))
	assert_true(WornGear.fits(COIF, _skeleton))


func test_hers_is_made_on_her_skeleton() -> void:
	var rest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HER_REST))
	var made := HER_COIF.instantiate()
	var coif := _meshes(made)[0] as MeshInstance3D
	for bind in coif.skin.get_bind_count():
		var bone := coif.skin.get_bind_name(bind)
		if not rest.has(bone):
			continue  # helper bones are not in the reference
		var at: Array = rest[bone][0]
		var here := coif.skin.get_bind_pose(bind).affine_inverse().origin
		assert_true(here.distance_to(Vector3(at[0], at[2], -at[1])) < 0.001, bone)
	made.free()


func test_both_coifs_keep_to_the_limits_of_a_head_piece() -> void:
	for piece: PackedScene in [COIF, HER_COIF]:
		var made := piece.instantiate()
		var corners := 0
		for node in _meshes(made):
			var mesh := (node as MeshInstance3D).mesh
			for surface in mesh.get_surface_count():
				corners += mesh.surface_get_array_index_len(surface)
				var material := mesh.surface_get_material(surface) as BaseMaterial3D
				assert_eq(material.albedo_texture.get_width(), PICTURE_SIZE)
				assert_eq(material.normal_texture.get_width(), PICTURE_SIZE)
		assert_true(corners / 3 <= HEAD_BUDGET, "%d triangles" % (corners / 3))
		made.free()


func test_both_leave_the_ember_free_and_end_at_the_shoulders() -> void:
	var tops := EMBER_TOPS.duplicate()
	for piece: PackedScene in [COIF, HER_COIF]:
		var made := piece.instantiate()
		var front := INF
		var wide := 0.0
		for at in _points(made):
			wide = maxf(wide, absf(at.x))
			if at.z > 0.05:
				front = minf(front, at.y)
		var room := front - (tops.pop_front() as float)
		assert_true(room >= EMBER_ROOM, "%.0f mm over the ember" % (1000.0 * room))
		assert_true(wide <= CAPE, "%.0f mm from the midline" % (1000.0 * wide))
		made.free()


func test_the_iron_never_bends() -> void:
	for piece: PackedScene in [COIF, HER_COIF]:
		var made := piece.instantiate()
		var coif := _meshes(made)[0] as MeshInstance3D
		var arrays := coif.mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var at := _points(made)
		var each := bones.size() / at.size()
		var skeleton: Skeleton3D = made.find_children("*", "Skeleton3D", true, false)[0]
		var rim := skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.y + RIM
		var bent := 0
		for i in at.size():
			var on_head := 0.0
			for k in range(i * each, (i + 1) * each):
				if coif.skin.get_bind_name(bones[k]) == &"Head":
					on_head += weights[k]
			bent += 1 if at[i].y > rim and on_head < 0.99 else 0
		assert_eq(bent, 0, "points of the cap that move with more than the head")
		made.free()


func test_the_scalp_stays_when_the_hair_goes() -> void:
	var scalp := MeshInstance3D.new()
	scalp.name = "Head_HairBase"
	_skeleton.add_child(scalp)
	scalp.owner = _body
	_gear.wear(HEAD, COIF)
	assert_true(scalp.visible)


func test_armour_put_on_in_play_takes_the_heros_light() -> void:
	var stage := CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	var model := stage.player.model
	model.light.strength = 1.5
	model.light.set_process(false)
	model.gear.wear(HEAD, COIF)
	var coif := _meshes(model, "Head_Riveted_Coif")[0] as MeshInstance3D
	var painted := coif.get_surface_override_material(0) as ShaderMaterial
	assert_eq(painted.get_shader_parameter(HeroLight.PARAMETER), 1.5)
	await CombatStage.close(stage)


func _points(made: Node) -> PackedVector3Array:
	return (_meshes(made)[0] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


class Errors:
	extends Logger
	var found := []

	func _log_error(
		_function: String,
		_file: String,
		_line: int,
		code: String,
		rationale: String,
		_editor_notify: bool,
		_error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		found.append(rationale if rationale != "" else code)
