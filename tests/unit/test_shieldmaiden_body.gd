extends "res://tests/test_case.gd"
## The shieldmaiden's model in the game's assets (#249): her own skeleton, whole arms within the
## budget, and a long tail of hair that only its own bones hold.

const BODY := preload("res://assets/models/shieldmaiden/shieldmaiden.glb")
const MADE := "res://docs/art/blender/export/emberfall_shieldmaiden_merged.glb"
const REST := "res://docs/art/blender/heroes/skeleton_rest_female.json"
const MOST_TRIANGLES := 110000
## Metres below the tie from which nothing but the Hair bones may hold a hair that hangs free.
const LOOSE := 0.12


func test_she_stands_on_the_female_reference() -> void:
	var body := BODY.instantiate()
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var rest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REST))
	assert_eq(rest.size(), 56, "humanoid bones")
	for bone: String in rest:
		var at: Array = rest[bone][0]  # Blender: Z up, facing -Y
		var index := skeleton.find_bone(bone)
		assert_true(index >= 0, bone)
		if index >= 0:
			var is_at := skeleton.get_bone_global_rest(index).origin
			var off := is_at.distance_to(Vector3(at[0], at[2], -at[1]))
			assert_true(off < 0.001, "%s is %.4f m off" % [bone, off])
	body.free()


func test_the_game_and_the_art_tools_have_the_same_shieldmaiden() -> void:
	assert_eq(FileAccess.get_sha256(BODY.resource_path), FileAccess.get_sha256(MADE))


func test_she_keeps_within_the_triangle_budget() -> void:
	var body := BODY.instantiate()
	var total := 0
	for drawn: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for surface in drawn.mesh.get_surface_count():
			total += drawn.mesh.surface_get_array_index_len(surface) / 3
	assert_true(total > 80000, "only %d triangles" % total)
	assert_true(total <= MOST_TRIANGLES, "%d triangles" % total)
	body.free()


## Brown flaps of the solid volume under the hair hung out behind her ears when the tail swung.
func test_her_hair_is_cards_only() -> void:
	var body := BODY.instantiate()
	var hair := body.find_child("Head_Hair", true, false) as MeshInstance3D
	assert_eq(hair.mesh.get_surface_count(), 1, "one surface, one draw call")
	var look := hair.mesh.surface_get_material(0)
	assert_true(look.resource_name.begins_with("HairCards"), look.resource_name)
	body.free()


## Her back held 30% of the tail lying on it, so a swinging tail shrank and dragged.
func test_nothing_but_its_own_bones_holds_the_loose_tail() -> void:
	var body := BODY.instantiate()
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var tie := skeleton.get_bone_global_rest(skeleton.find_bone("Hair1")).origin
	var hair := body.find_child("Head_Hair", true, false) as MeshInstance3D
	var arrays := hair.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / points.size()
	var loose := 0
	var least := 1.0
	for i in points.size():
		if points[i].y > tie.y - LOOSE or points[i].z > tie.z + 0.02:
			continue  # not the tail: the few strands loose at her temples hang from the head
		loose += 1
		var own := 0.0
		for k in range(i * each, i * each + each):
			if String(hair.skin.get_bind_name(bones[k])).begins_with("Hair"):
				own += weights[k]
		least = minf(least, own)
	assert_true(loose > 5000, "%d points hang loose" % loose)
	assert_true(least > 0.99, "something else holds %.2f of a point" % (1.0 - least))
	body.free()
