extends "res://tests/test_case.gd"
## ClothRig finds the cloth chains the art pipeline adds and puts colliders on
## the legs and trunk so cloth hangs over the body (QA review on PR 20).

const BODY_COLLIDER_BONES := [
	"Hips", "Spine", "Chest", "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"
]


func _make_skeleton(with_cloth: bool) -> Skeleton3D:
	var sk := Skeleton3D.new()
	var bones := [
		["Hips", ""],
		["Spine", "Hips"],
		["Chest", "Spine"],
		["UpperChest", "Chest"],
		["LeftUpperLeg", "Hips"],
		["LeftLowerLeg", "LeftUpperLeg"],
		["LeftFoot", "LeftLowerLeg"],
		["RightUpperLeg", "Hips"],
		["RightLowerLeg", "RightUpperLeg"],
		["RightFoot", "RightLowerLeg"],
	]
	if with_cloth:
		bones += [
			["SkirtFront1", "Hips"],
			["SkirtFront2", "SkirtFront1"],
			["SkirtFront3", "SkirtFront2"],
			["CapeLeft1", "UpperChest"],
			["CapeLeft2", "CapeLeft1"],
			["CapeLeft3", "CapeLeft2"],
			["CapeLeft4", "CapeLeft3"],
		]
	for pair in bones:
		var idx := sk.add_bone(pair[0])
		if pair[1] != "":
			sk.set_bone_parent(idx, sk.find_bone(pair[1]))
		sk.set_bone_rest(idx, Transform3D(Basis(), Vector3(0, 0.2, 0)))
	tree.root.add_child(sk)
	return sk


func _attach_rig(sk: Skeleton3D) -> ClothRig:
	var rig := ClothRig.new()
	sk.add_child(rig)
	return rig


func _collider_bones(rig: ClothRig) -> Array:
	var names := []
	for child in rig.get_children():
		if child is SpringBoneCollisionCapsule3D:
			names.append(child.bone_name)
	names.sort()
	return names


func test_one_setting_per_cloth_chain_found() -> void:
	var sk := _make_skeleton(true)
	var rig := _attach_rig(sk)
	assert_eq(rig.setting_count, 2, "skirt + cape chains")
	assert_eq(rig.get_root_bone_name(0), "SkirtFront1")
	assert_eq(rig.get_end_bone_name(0), "SkirtFront3")
	assert_eq(rig.get_root_bone_name(1), "CapeLeft1")
	assert_eq(rig.get_end_bone_name(1), "CapeLeft4")
	assert_almost_eq(rig.get_stiffness(0), rig.skirt_stiffness)
	assert_almost_eq(rig.get_drag(1), rig.cape_drag)
	sk.free()


func test_kit_without_cloth_bones_gets_no_settings() -> void:
	var sk := _make_skeleton(false)
	var rig := _attach_rig(sk)
	assert_eq(rig.setting_count, 0)
	sk.free()


func test_leg_and_body_colliders_are_added() -> void:
	var sk := _make_skeleton(true)
	var rig := _attach_rig(sk)
	var expected := BODY_COLLIDER_BONES.duplicate()
	expected.sort()
	assert_eq(_collider_bones(rig), expected)
	for child in rig.get_children():
		if child is SpringBoneCollisionCapsule3D:
			assert_true(child.radius > 0.0, "%s radius" % child.bone_name)
			assert_true(child.height >= child.radius * 2.0, "%s height" % child.bone_name)
	sk.free()


func test_a_long_tail_of_hair_swings_clear_of_the_shoulders() -> void:
	var sk := _make_skeleton(true)
	for pair: Array in [["Neck", "UpperChest"], ["Head", "Neck"], ["LeftShoulder", "UpperChest"]]:
		sk.set_bone_parent(sk.add_bone(pair[0]), sk.find_bone(pair[1]))
	for i in 4:
		var bone := sk.add_bone("Hair%d" % (i + 1))
		sk.set_bone_parent(bone, sk.find_bone("Head" if i == 0 else "Hair%d" % i))
		sk.set_bone_rest(bone, Transform3D(Basis(), Vector3(0, 0.1, 0)))
	var rig := _attach_rig(sk)
	assert_eq(rig.setting_count, 3, "skirt, cape and hair chains")
	assert_eq(rig.get_root_bone_name(2), "Hair1")
	assert_eq(rig.get_end_bone_name(2), "Hair4")
	assert_almost_eq(rig.get_stiffness(2), rig.hair_stiffness)
	var colliders := _collider_bones(rig)
	assert_true(colliders.has("Neck") and colliders.has("LeftShoulder"), "neck and shoulder")
	assert_eq(colliders.count("UpperChest"), 3, "a broad back, not one round post")
	var balls := rig.get_children().filter(
		func(part: Node) -> bool: return part is SpringBoneCollisionSphere3D
	)
	assert_eq(balls.size(), 2, "skull and jaw")
	for ball: SpringBoneCollisionSphere3D in balls:
		assert_eq(ball.bone_name, "Head")
	assert_true(rig.get_gravity(2) > rig.get_gravity(1), "hair hangs heavier than a cape")
	sk.free()


## Running backwards, her tail stood out level across her face for as long as she ran, and lay round
## her neck like a choker when she stopped. Runs back, turns about at a stand, and rests.
func test_a_tail_blown_forward_hangs_and_goes_back_behind_her() -> void:
	var body: Node3D = load("res://assets/models/shieldmaiden/shieldmaiden.glb").instantiate()
	tree.root.add_child(body)
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	_attach_rig(sk)
	sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var now := {}
	sk.skeleton_updated.connect(
		func() -> void:
			var last := sk.get_bone_global_pose(sk.find_bone("Hair4"))
			var tie := sk.get_bone_global_pose(sk.find_bone("Hair1")).origin
			now["angle"] = rad_to_deg((last.origin - tie).angle_to(Vector3.DOWN))
			var neck := sk.get_bone_global_pose(sk.find_bone("Neck")).origin
			now["ahead"] = (last * Vector3(0.0, 0.08, 0.0)).z - neck.z
	)
	var most := 0.0
	for step in 180:
		if step < 90:
			body.position -= body.basis.z * 6.0 / 60.0  # she faces +Z
		elif step < 105:
			body.rotate_y(PI / 15.0)
		sk.advance(1.0 / 60.0)
		await tree.process_frame  # the bones move at the end of the frame
		most = maxf(most, now["angle"])
		if step == 89:
			assert_true(now["ahead"] < 0.0, "%.2f m in front of her neck" % now["ahead"])
	assert_true(most < 60.0, "the tail stood out at %d degrees" % most)
	assert_true(now["ahead"] < -0.05, "it did not go back behind her: %.2f m" % now["ahead"])
	body.free()


func test_rig_without_skeleton_does_nothing() -> void:
	var rig := ClothRig.new()
	tree.root.add_child(rig)
	assert_eq(rig.setting_count, 0)
	assert_eq(rig.get_child_count(), 0)
	rig.free()
