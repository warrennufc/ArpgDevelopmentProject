extends "res://tests/test_case.gd"
## What the male and female heroes rely on. The committed skeleton references
## (docs/art/blender/heroes) that every hero build is checked against: the game's
## hero must match the male one, and the female one must be the same bones. And
## the look their hair gets.

const BODY := preload("res://assets/models/soldier/soldier.glb")
const MALE := "res://docs/art/blender/heroes/skeleton_rest.json"
const FEMALE := "res://docs/art/blender/heroes/skeleton_rest_female.json"


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Blender is Z up and faces -Y; the game is Y up and faces +Z.
func _head(rest: Dictionary, bone: String) -> Vector3:
	var at: Array = rest[bone][0]
	return Vector3(at[0], at[2], -at[1])


func test_the_games_hero_stands_on_the_male_reference() -> void:
	var body := BODY.instantiate()
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var rest := _read(MALE)
	assert_eq(rest.size(), 56, "humanoid bones")
	for bone: String in rest:
		var index := skeleton.find_bone(bone)
		assert_true(index >= 0, bone)
		if index >= 0:
			var off := skeleton.get_bone_global_rest(index).origin.distance_to(_head(rest, bone))
			assert_true(off < 0.001, "%s is %.4f m off" % [bone, off])
	body.free()


func test_the_game_and_the_art_tools_have_the_same_soldier() -> void:
	var made := "res://docs/art/blender/export/emberfall_soldier_merged.glb"
	assert_eq(FileAccess.get_sha256(BODY.resource_path), FileAccess.get_sha256(made))


func test_the_games_hero_keeps_real_arms_within_the_triangle_budget() -> void:
	var body := BODY.instantiate()
	var total := 0
	var forearm := {"LeftLowerArm": 0, "RightLowerArm": 0}
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var drawn := node as MeshInstance3D
		for surface in drawn.mesh.get_surface_count():
			var arrays := drawn.mesh.surface_get_arrays(surface)
			var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			total += corners.size() / 3
			if not drawn.mesh.surface_get_material(surface).resource_name.begins_with("Skin"):
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var each := bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for i in range(0, corners.size(), 3):
				var first := corners[i] * each
				var most := first
				for k in range(first, first + each):
					if weights[k] > weights[most]:
						most = k
				var bone := String(drawn.skin.get_bind_name(bones[most]))
				if bone in forearm:
					forearm[bone] += 1
	assert_true(total <= 110000, "%d triangles, docs/art/performance-budget.md allows 110k" % total)
	for bone: String in forearm:
		# thinned to 60 or so they were straight tubes with a corner for an elbow
		assert_true(forearm[bone] > 250, "%s has only %d triangles" % [bone, forearm[bone]])
	body.free()


## The shirt tail hangs on the skirt chains. Loose in front, the thighs came through it in a run, a
## landing and even standing; stiff behind, it would stop swinging.
func test_the_shirt_tail_goes_with_the_thighs_in_front_and_swings_behind() -> void:
	var body := BODY.instantiate()
	var loose := {"front": [], "behind": []}
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var drawn := node as MeshInstance3D
		if drawn.skin == null:
			continue
		for surface in drawn.mesh.get_surface_count():
			var arrays := drawn.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var each := bones.size() / points.size()
			for i in points.size():
				var chains := 0.0
				for k in range(i * each, i * each + each):
					if String(drawn.skin.get_bind_name(bones[k])).begins_with("Skirt"):
						chains += weights[k]
				if chains > 0.005 and points[i].y < 0.86 and absf(points[i].z) > 0.09:
					loose["front" if points[i].z > 0.0 else "behind"].append(chains)
	for side: String in loose:
		assert_true(loose[side].size() > 50, "%s: %d points" % [side, loose[side].size()])
	assert_true(loose["front"].max() < 0.1, "in front the chains hold %.2f" % loose["front"].max())
	assert_true(loose["behind"].min() > 0.15, "behind only %.2f" % loose["behind"].min())
	body.free()


## The tail moves with the thighs, so a tail that flares out in front turns with them and stands out
## like a shelf when he lunges into a blow. It stood 7.5 cm further out than the trousers under it.
func test_the_shirt_tail_hangs_down_onto_the_thighs() -> void:
	var body := BODY.instantiate()
	var tail := 0.0
	var trousers := 0.0
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var drawn := node as MeshInstance3D
		for surface in drawn.mesh.get_surface_count():
			if not drawn.mesh.surface_get_material(surface).resource_name.begins_with("Kit"):
				continue
			for point: Vector3 in drawn.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				if point.y > 0.83 and point.y < 0.86:
					tail = maxf(tail, point.z)
				elif point.y > 0.77 and point.y < 0.81:
					trousers = maxf(trousers, point.z)
	assert_true(trousers > 0.1, "the trousers' front is at %.3f" % trousers)
	assert_true(tail > trousers, "the tail is outside them")
	assert_true(tail - trousers < 0.035, "it stands %.3f m further out" % (tail - trousers))
	body.free()


func test_both_references_hold_the_same_bones() -> void:
	var male := _read(MALE)
	var female := _read(FEMALE)
	var bones := male.keys()
	var hers := female.keys()
	bones.sort()
	hers.sort()
	assert_eq(hers, bones)
	assert_true(_head(female, "Head").y < _head(male, "Head").y - 0.05, "she is the shorter one")


func test_cropped_hair_gets_no_dark_roots() -> void:
	var src := StandardMaterial3D.new()
	src.resource_name = "HairCardsCrop"
	var crop := PainterlyLook.restyle(src)
	src.resource_name = "HairCards"
	var long := PainterlyLook.restyle(src)
	assert_eq(crop.shader, long.shader, "both are hair")
	assert_true(crop.get_shader_parameter("root_dark") < 0.1, "a crop would show rows of shingles")
	assert_true(
		crop.get_shader_parameter("value_scale") > 0.45,
		"greying hair goes black under the dusk key"
	)
	assert_eq(
		long.get_shader_parameter("root_dark"), null, "long hair keeps the shader's own roots"
	)
