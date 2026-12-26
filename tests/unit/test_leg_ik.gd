extends "res://tests/test_case.gd"
## The leg solver: reaches, keeps bone lengths, never bends the wrong way.

const DATA := ["res://data/animation/shellback_crab.tres", "res://data/animation/each_uisce.tres"]


func _joints() -> PackedVector3Array:
	var joints := PackedVector3Array()
	joints.resize(5)
	return joints


## Foot places on a grid around rest, near and far, high and low.
func _places(leg: LegSpec) -> Array[Vector3]:
	var places: Array[Vector3] = []
	for x: float in [-0.35, 0.0, 0.35]:
		for y: float in [0.0, 0.2, 0.45]:
			for z: float in [-0.35, 0.0, 0.35]:
				places.append(leg.foot + Vector3(x, y, z))
	return places


func test_reaches_and_keeps_bone_lengths() -> void:
	for path: String in DATA:
		for leg: LegSpec in (load(path) as CreatureMotionData).legs:
			for foot in _places(leg):
				var joints := _joints()
				var short := LegIK.solve(joints, 0, leg, leg.hip, foot, Vector3.UP, leg.bend)
				var last := leg.bone_count()
				var lengths: Array[float] = [leg.upper, leg.middle, leg.tip]
				if leg.lower > 0.0:
					lengths = [leg.upper, leg.middle, leg.lower, leg.tip]
				for k in last:
					assert_almost_eq(joints[k].distance_to(joints[k + 1]), lengths[k], 0.0005)
				if (foot + Vector3.UP * leg.tip).distance_to(leg.hip) < leg.reach():
					assert_almost_eq(short, 0.0, 0.0005)
					assert_almost_eq(joints[last], foot, 0.0005)


func test_first_joint_never_leaves_its_side() -> void:
	for path: String in DATA:
		for leg: LegSpec in (load(path) as CreatureMotionData).legs:
			for foot in _places(leg):
				var joints := _joints()
				LegIK.solve(joints, 0, leg, leg.hip, foot, Vector3.UP, leg.bend)
				var line := joints[leg.bone_count() - 1] - joints[0]
				var knee := joints[1] - joints[0]
				var out := knee - line * (knee.dot(line) / line.length_squared())
				assert_true(out.dot(leg.bend) >= -0.0001)


func test_horse_knee_and_hock_never_hyperextend() -> void:
	# Carpus points forward and hock backward: the joint sits on the opposite
	# side of the line from the elbow or stifle to the fetlock.
	for leg: LegSpec in (load(DATA[1]) as CreatureMotionData).legs:
		for foot in _places(leg):
			var joints := _joints()
			LegIK.solve(joints, 0, leg, leg.hip, foot, Vector3.UP, leg.bend)
			var line := joints[3] - joints[1]
			var joint := joints[2] - joints[1]
			var out := joint - line * (joint.dot(line) / line.length_squared())
			assert_true(out.dot(leg.bend) <= 0.0001, "bends against the first joint")


func test_folding_is_continuous() -> void:
	# Lower the hip from full stretch to a crouch: no joint may jump, also
	# where the straight and the folded solutions meet.
	for leg: LegSpec in (load(DATA[1]) as CreatureMotionData).legs:
		var before := PackedVector3Array()
		for i in 400:
			var joints := _joints()
			var hip := leg.hip + Vector3.UP * (0.12 - i * 0.002)
			LegIK.solve(joints, 0, leg, hip, leg.foot, Vector3.UP, leg.bend)
			if i > 0:
				assert_true(joints[1].distance_to(before[1]) < 0.03, "knee step %d" % i)
				assert_true(joints[2].distance_to(before[2]) < 0.03, "hock step %d" % i)
			before = joints


func test_out_of_reach_stretches_toward_the_foot() -> void:
	var leg: LegSpec = (load(DATA[0]) as CreatureMotionData).legs[0]
	var joints := _joints()
	var far := leg.foot * 3.0
	var short := LegIK.solve(joints, 0, leg, leg.hip, far, Vector3.UP, leg.bend)
	assert_true(short > 0.5)
	assert_true(joints[3].is_finite())
