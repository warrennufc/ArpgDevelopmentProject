extends "res://tests/test_case.gd"
## The bones that keep skin whole at the joints, on the hero's own skeleton.

const BODY := preload("res://assets/models/castaway/castaway.glb")
const CASES := "res://tests/data/shoulder_helper_cases.json"
const HELPERS: Array[String] = ["ShoulderHalf", "ArmUnrolled", "ArmHalfRolled"]

var _body: Node3D
var _skeleton: Skeleton3D


func before_each() -> void:
	_body = BODY.instantiate()
	_skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton.add_child(JointHelpers.new())
	tree.root.add_child(_body)


func after_each() -> void:
	_body.free()


func test_the_game_turns_shoulders_as_the_art_tools_do() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string(CASES))
	assert_true(cases.size() > 20, "cases are there")
	for case: Dictionary in cases:
		var n: Array = case["neutral"]
		var neutral := Vector3(n[0], n[1], n[2]).normalized()
		var to_neutral := Quaternion(Vector3.UP, neutral)
		var turns := JointHelpers.shoulder_turns(_turn(case["turn"]), neutral, to_neutral)
		for i in turns.size():
			var wanted := _turn(case["helpers"][i])
			assert_true(turns[i].normalized().angle_to(wanted) < 0.002, "%s %d" % [case, i])


func test_the_body_has_every_helper() -> void:
	for side in JointHelpers.SIDES:
		for bone: String in HELPERS + JointHelpers.HALVES.keys():
			assert_true(_skeleton.find_bone(side + bone) >= 0, side + bone)


func test_rest_pose_stays_the_rest_pose() -> void:
	var drawn := await _drawn()
	for bone in _skeleton.get_bone_count():
		var rest := _skeleton.get_bone_global_rest(bone)
		assert_true(drawn[bone].is_equal_approx(rest), _skeleton.get_bone_name(bone))


func test_shoulder_helpers_share_out_the_arm() -> void:
	for side in JointHelpers.SIDES:
		var arm := _skeleton.find_bone(side + "UpperArm")
		var rest := _skeleton.get_bone_rest(arm).basis.get_rotation_quaternion()
		var lift := Quaternion(Vector3(1, 0, 0.3).normalized(), -1.2)
		_skeleton.set_bone_pose_rotation(arm, rest * lift * Quaternion(Vector3.UP, 1.4))
		var drawn := await _drawn()
		var points := drawn[arm].basis.y.normalized()
		for bone: String in ["ArmUnrolled", "ArmHalfRolled"]:
			var helper := drawn[_skeleton.find_bone(side + bone)]
			assert_almost_eq(helper.basis.y.normalized(), points, 0.001, side + bone + " points")
			assert_almost_eq(helper.origin, drawn[arm].origin, 0.001, side + bone + " sits")
		var half := drawn[_skeleton.find_bone(side + "ShoulderHalf")].basis.y.normalized()
		var from := _skeleton.get_bone_global_rest(arm).basis.y.normalized()
		assert_almost_eq(half.angle_to(from), half.angle_to(points), 0.01, side + " half way")


func test_a_clip_without_helper_keys_still_folds_the_elbow() -> void:
	var elbow := _skeleton.find_bone("LeftLowerArm")
	var rest := _skeleton.get_bone_rest(elbow).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(elbow, rest * Quaternion(Vector3.RIGHT, 1.6))
	var drawn := await _drawn()
	var half := drawn[_skeleton.find_bone("LeftElbowHalf")].basis.y.normalized()
	var upper := _skeleton.get_bone_global_rest(elbow).basis.y.normalized()
	assert_almost_eq(half.angle_to(upper), 0.8, 0.001, "half the bend")


func test_the_hero_in_the_game_has_them_after_his_hits_and_before_his_cloth() -> void:
	var player: Player = preload("res://scenes/player/player.tscn").instantiate()
	tree.root.add_child(player)
	var order: Array[String] = []
	for child in player.model.skeleton.get_children():
		for type: Script in [HitReactions, JointHelpers, ClothRig]:
			if is_instance_of(child, type):
				order.append(type.get_global_name())
	assert_eq(order, ["HitReactions", "JointHelpers", "ClothRig"] as Array[String])
	player.free()


## Every bone's place as drawn: the pose is put back once the modifiers have run.
func _drawn() -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	var read := func() -> void:
		poses.clear()
		for bone in _skeleton.get_bone_count():
			poses.append(_skeleton.get_bone_global_pose(bone))
	_skeleton.skeleton_updated.connect(read)
	await tree.process_frame
	await tree.process_frame
	_skeleton.skeleton_updated.disconnect(read)
	return poses


static func _turn(wxyz: Array) -> Quaternion:
	return Quaternion(wxyz[1], wxyz[2], wxyz[3], wxyz[0]).normalized()
