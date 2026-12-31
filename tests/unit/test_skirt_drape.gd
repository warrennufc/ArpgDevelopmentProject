extends "res://tests/test_case.gd"
## The mail's whole skirt lies over the leading leg: in a long stride the front goes with the
## raised thigh and the back with the trailing one, and it does so only while mail is worn.

const BODIES: Array[PackedScene] = [
	preload("res://assets/models/soldier/soldier.glb"),
	preload("res://assets/models/shieldmaiden/shieldmaiden.glb"),
]
const HAUBERKS: Array[PackedScene] = [
	preload("res://assets/models/gear/riveted_hauberk_soldier.glb"),
	preload("res://assets/models/gear/riveted_hauberk_shieldmaiden.glb"),
]
## Not body armour, and it carries no mark: stands in for a jerkin or a robe.
const LOOSE := preload("res://assets/models/gear/riveted_coif_soldier.glb")
const CHEST := WornGear.Slot.CHEST
## A long stride: how far one thigh is raised and the other trails.
const RAISED := 60.0
const TRAILING := -35.0

var _body: Node3D
var _skeleton: Skeleton3D
var _gear: WornGear


func after_each() -> void:
	if is_instance_valid(_body):
		_body.free()


func _dress(hero: int) -> void:
	if is_instance_valid(_body):
		_body.free()
	_body = BODIES[hero].instantiate()
	tree.root.add_child(_body)
	_skeleton = _body.find_children("*", "Skeleton3D", true, false)[0]
	_gear = WornGear.new()
	_skeleton.add_child(_gear)
	_gear.wear(CHEST, HAUBERKS[hero])


func _raise(side: String, degrees: float) -> void:
	var thigh := _skeleton.find_bone(side + "UpperLeg")
	var rest := _skeleton.get_bone_global_rest(thigh)
	var turn := Basis(Vector3.LEFT, deg_to_rad(degrees))
	_skeleton.set_bone_global_pose(thigh, Transform3D(turn * rest.basis, rest.origin))


## How far each named bone is raised forward as drawn, in degrees.
func _drawn(bones: Array[String]) -> Array[float]:
	var out: Array[float] = []
	var read := func() -> void:
		out.clear()
		for bone in bones:
			var id := _skeleton.find_bone(bone)
			var rest := _skeleton.get_bone_global_rest(id).basis.orthonormalized()
			var turn := _skeleton.get_bone_global_pose(id).basis.orthonormalized() * rest.inverse()
			out.append(rad_to_deg(SkirtDrape.forward(turn)))
	_skeleton.skeleton_updated.connect(read)
	await tree.process_frame
	await tree.process_frame
	_skeleton.skeleton_updated.disconnect(read)
	return out


func test_the_front_goes_with_the_raised_thigh_and_the_back_with_the_other() -> void:
	for hero in 2:
		for lead: String in JointHelpers.SIDES:
			_dress(hero)
			_raise(lead, RAISED)
			_raise("Right" if lead == "Left" else "Left", TRAILING)
			var drawn: Array[float] = await _drawn(["SkirtFront1", "SkirtBack1"])
			assert_almost_eq(drawn[0], RAISED, 0.5, "front, %s leads" % lead)
			assert_almost_eq(drawn[1], TRAILING, 0.5, "back, %s leads" % lead)


func test_the_back_comes_over_later_than_the_front() -> void:
	# The thighs 25 degrees apart: the front lies on the leading one already, the back is on its way.
	for hero in 2:
		_dress(hero)
		_raise("Left", 15.0)
		_raise("Right", -10.0)
		var drawn: Array[float] = await _drawn(["SkirtFront1", "SkirtBack1"])
		assert_almost_eq(drawn[0], 15.0, 0.5, "front")
		assert_true(drawn[1] > -9.0 and drawn[1] < -5.0, "back at %.1f" % drawn[1])


func test_the_front_gives_way_under_an_arm() -> void:
	# In the Leap and as an axe comes back up, forearm and fist lie across his lap.
	var at := Vector3(0.0, 0.95, 0.1)
	var over := SkirtDrape.gives_way(Vector3(0.2, 0.8, 0.35), Vector3(0.0, 0.7, 0.35), at)
	assert_eq(over, 0.0, "an arm above the cloth")
	var aside := SkirtDrape.gives_way(Vector3(0.4, 1.0, 0.1), Vector3(0.4, 0.75, 0.1), at)
	assert_eq(aside, 0.0, "an arm hanging at his side")
	var before := 0.0
	for step in 40:  # down through the cloth, a centimetre at a time
		var z := 0.35 - step * 0.01
		var turn := SkirtDrape.gives_way(Vector3(0.2, 0.8, z), Vector3(0.0, 0.7, z), at)
		assert_true(absf(turn - before) < 0.12, "%.2f m: a jump of %.2f" % [z, turn - before])
		assert_true(turn <= deg_to_rad(SkirtDrape.GIVES) + 0.001)
		if step == 20:
			assert_true(turn > 0.2, "an arm under the cloth: %.2f" % turn)
		before = turn


func test_over_a_lap_the_front_spans_both_knees() -> void:
	# Landing from a Leap one knee comes up past the belt. If the cloth went with that one alone it
	# would fold back over his belly and bare the other thigh.
	for hero in 2:
		_dress(hero)
		_raise("Left", 110.0)
		_raise("Right", 80.0)
		var drawn: Array[float] = await _drawn(["SkirtFront1"])
		assert_almost_eq(drawn[0], 95.0, 0.5)


func test_it_stops_when_the_mail_comes_off() -> void:
	_dress(0)
	_gear.wear(CHEST, HAUBERKS[0])
	assert_eq(_skeleton.find_children("*", "SkirtDrape", false, false).size(), 1, "one, not two")
	_gear.take_off(CHEST)
	await tree.process_frame
	assert_eq(_skeleton.find_children("*", "SkirtDrape", false, false).size(), 0)


func test_only_a_piece_that_asks_for_it_has_its_skirt_laid() -> void:
	# A jerkin or a robe swings on the same chains, so it must be left to them.
	_dress(0)
	_gear.wear(CHEST, LOOSE)
	await tree.process_frame
	assert_eq(_skeleton.find_children("*", "SkirtDrape", false, false).size(), 0, "loose")
	_raise("Left", RAISED)
	_raise("Right", TRAILING)
	var drawn: Array[float] = await _drawn(["SkirtFront1"])
	assert_true(absf(drawn[0]) < 5.0, "left where it hangs: %.1f" % drawn[0])
	_gear.wear(CHEST, HAUBERKS[0])
	assert_eq(_skeleton.find_children("*", "SkirtDrape", false, false).size(), 1, "mail again")


func test_it_goes_over_from_leg_to_leg_without_a_jump() -> void:
	# The share a degree of stride may move: behind, heavy mail has to come round more slowly.
	for limit: Array in [[SkirtDrape.LEAD, 0.08], [SkirtDrape.LEAD_BEHIND, 0.045]]:
		var before := SkirtDrape.left_share(_raised(-60.0), _raised(60.0), limit[0])
		assert_eq(before, 0.0)
		for degrees in range(-59, 61):
			var share := SkirtDrape.left_share(_raised(degrees), _raised(-degrees), limit[0])
			var step := share - before
			assert_true(step >= 0.0 and step < limit[1], "%d: %.3f" % [degrees, step])
			before = share
		assert_eq(before, 1.0)


func test_a_knee_above_the_belt_still_leads() -> void:
	assert_almost_eq(rad_to_deg(SkirtDrape.forward(_raised(110.0))), 110.0, 0.01)
	assert_eq(SkirtDrape.left_share(_raised(115.0), _raised(90.0)), 1.0)


func test_the_lap_is_there_only_when_both_thighs_are_up() -> void:
	assert_eq(SkirtDrape.lap_share(_raised(60.0), _raised(-20.0)), 0.0, "a stride")
	assert_eq(SkirtDrape.lap_share(_raised(80.0), _raised(75.0)), 1.0, "a crouch")


func test_no_thigh_leads_the_skirt_it_is_under() -> void:
	# Near the middle the cloth has to hang on SkirtFront1 in front, on SkirtBack1 behind, and on the
	# thigh of its own side, never on the thigh across from it.
	for piece in HAUBERKS:
		var made := piece.instantiate()
		var mesh: MeshInstance3D = made.find_children("*", "MeshInstance3D", true, false)[0]
		var arrays := mesh.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var each := bones.size() / at.size()
		var front := 0
		var back := 0
		var across := 0.0
		for i in at.size():
			if at[i].y > 0.75 or absf(at[i].x) < 0.02:
				continue
			for k in range(i * each, (i + 1) * each):
				var bone := mesh.skin.get_bind_name(bones[k])
				if bone == (&"RightUpperLeg" if at[i].x > 0.0 else &"LeftUpperLeg"):
					across = maxf(across, weights[k])
				if bone == &"SkirtFront1" and weights[k] > 0.5:
					front += 1
				if bone == &"SkirtBack1" and weights[k] > 0.5:
					back += 1
		assert_true(front > 50, "%d points hang on the middle in front" % front)
		assert_true(back > 50, "%d points hang on the middle behind" % back)
		assert_true(across < 0.1, "%.2f on the thigh across" % across)
		made.free()


func _raised(degrees: float) -> Basis:
	return Basis(Vector3.LEFT, deg_to_rad(degrees))
