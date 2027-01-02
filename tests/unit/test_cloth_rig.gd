extends "res://tests/test_case.gd"
## ClothRig finds the cloth chains the art pipeline adds and puts colliders on
## the legs and trunk so cloth hangs over the body (QA review on PR 20).

const FREE_CLOCK := true
const SHIELDMAIDEN := "res://assets/models/shieldmaiden/shieldmaiden.glb"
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
	assert_true(rig.get_children().back() is SpringBoneCollisionPlane3D, "the walls come last")
	assert_eq(rig.get_exclude_collision_count(2), 0, "the walls hold the hair")
	for cloth in 2:  # but not skirt and cape, for a wall has no end
		assert_eq(rig.get_exclude_collision_count(cloth), 2)
		for i in rig.get_exclude_collision_count(cloth):
			var left_out := rig.get_node(rig.get_exclude_collision_path(cloth, i))
			assert_true(left_out is SpringBoneCollisionPlane3D, "a wall is left out")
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
	var body: Node3D = load(SHIELDMAIDEN).instantiate()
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


## Backing off at an angle, the nod of her head threw the tail through her neck: it stood out in
## front of her throat for a few frames and snapped back, oftener at 60 frames a second than at 144.
func test_the_tail_stays_off_her_throat_when_she_backs_away_at_an_angle() -> void:
	for degrees: float in [135.0, 180.0, 225.0]:
		var hang: Array[float] = []
		for rate: int in [60, 144]:
			var name := "%d degrees off her aim at %d Hz" % [degrees, rate]
			var run := await _back_away(deg_to_rad(degrees), rate)
			assert_true(run.ahead < 0.03, "%s: %.2f m in front of her neck" % [name, run.ahead])
			assert_true(run.nearest > 0.05, "%s: %.3f m from its middle" % [name, run.nearest])
			assert_true(run.quickest < 3.0, "%s: it whips at %.1f m/s" % [name, run.quickest])
			hang.append(run.behind)
		assert_true(
			absf(hang[0] - hang[1]) < 0.03,
			"%d degrees: hangs %.2f m behind at 60 Hz, %.2f m at 144" % [degrees, hang[0], hang[1]]
		)


## Two seconds of her running [param heading] radians off her aim, on the real clips. Gives how
## far the end of the tail came in front of her neck, how far behind it hung on average,
## how fast it moved about her neck and how near the middle of her neck the tail came.
func _back_away(heading: float, rate: int) -> Dictionary:
	var body: Node3D = load(SHIELDMAIDEN).instantiate()
	body.basis = Basis(Vector3.UP, PI)  # she faces +Z and the player -Z
	tree.root.add_child(body)
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	_attach_rig(sk)
	var animator := HeroAnimator.new()
	animator.settings = HeroModel.SETTINGS
	tree.root.add_child(animator)
	animator.setup(sk, HeroModel.library(), Vector3.ZERO, 0.0)
	var now := {}
	sk.skeleton_updated.connect(
		func() -> void:
			var end := sk.get_bone_global_pose(sk.find_bone("Hair4")) * Vector3(0.0, 0.08, 0.0)
			var neck := sk.get_bone_global_pose(sk.find_bone("Neck")).origin
			var head := sk.get_bone_global_pose(sk.find_bone("Head")).origin
			var away := end - neck
			now.gap = INF
			for i in [2, 3, 4]:
				var from := sk.get_bone_global_pose(sk.find_bone("Hair%d" % i)).origin
				var to := end
				if i < 4:
					to = sk.get_bone_global_pose(sk.find_bone("Hair%d" % (i + 1))).origin
				var pair := Geometry3D.get_closest_points_between_segments(from, to, neck, head)
				now.gap = minf(now.gap, pair[0].distance_to(pair[1]))
			now.ahead = away.dot(Vector3.FORWARD.rotated(Vector3.UP, animator.hips_yaw))
			now.end = away
	)
	var step := 1.0 / rate
	var velocity := Vector3.FORWARD.rotated(Vector3.UP, heading) * 6.0
	var place := Vector3.ZERO
	var last := Vector3.INF
	var out := {"ahead": -INF, "behind": 0.0, "quickest": 0.0, "nearest": INF}
	for i in 2 * rate:
		place += velocity * step
		animator.advance(step, place, 0.0, velocity, velocity)
		body.position = place
		sk.advance(step)
		await tree.process_frame
		if last.is_finite() and i > rate / 2:
			out.quickest = maxf(out.quickest, now.end.distance_to(last) * rate)
		last = now.end
		out.nearest = minf(out.nearest, now.gap)
		out.ahead = maxf(out.ahead, now.ahead)
		out.behind -= now.ahead / (2.0 * rate)
	animator.free()
	body.free()
	return out


func test_rig_without_skeleton_does_nothing() -> void:
	var rig := ClothRig.new()
	tree.root.add_child(rig)
	assert_eq(rig.setting_count, 0)
	assert_eq(rig.get_child_count(), 0)
	rig.free()
