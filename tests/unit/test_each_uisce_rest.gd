extends "res://tests/test_case.gd"
## The water-horse as a live animal: at rest, as it notices the hero, and as the
## weight of its strike carries on.

const Course := preload("res://tests/support/creature_course.gd")
const HORSE := "res://scenes/world/mobs/each_uisce.tscn"
const RATE := 120
## Where the hero stands, a few metres ahead and to its left.
const HERO := Vector3(-1.0, 1.4, -4.0)
## Point of the left hip, which the eye follows as the croup sways.
const HIP_POINT := Vector3(-0.165, 1.52, 0.44)
## Half the thickness of each bone of a foreleg, from the shoulder down.
const LEG_THICK: Array[float] = [0.09, 0.055, 0.04]


func _course() -> Course:
	var course := Course.new()
	course.setup(tree, HORSE)
	return course


func _spot(course: Course, bone: int, rest_place: Vector3) -> Vector3:
	return course.creature.skeleton.get_bone_pose(bone) * rest_place


## Turning speed of a bone over one frame, in degrees a second.
static func _spin(from: Basis, to: Basis, rate: int) -> Vector3:
	var turn := (to * from.inverse()).get_rotation_quaternion()
	if turn.w < 0.0:
		turn = -turn
	return Vector3(turn.x, turn.y, turn.z) * (2.0 * rad_to_deg(1.0) * rate)


## Largest change of turning speed from one frame to the next, of head, chest
## and pelvis, over seconds of standing with act called at each of its times.
func _worst_jolt(course: Course, seconds: float, acts: Dictionary, rate: int) -> float:
	var horse: EachUisce = course.creature
	var bones: Array[int] = [horse.head, horse.chest, horse.pelvis]
	var poses: Array[Basis] = []
	var spins := PackedVector3Array()
	var worst := 0.0
	for bone in bones:
		poses.append(horse.skeleton.get_bone_pose(bone).basis.orthonormalized())
		spins.append(Vector3.ZERO)
	for i in roundi(seconds * rate):
		for when: float in acts:
			if i == roundi(when * rate):
				(acts[when] as Callable).call()
		course.run(1.0 / rate, Vector3.ZERO, 0.0, rate)
		for k in bones.size():
			var now := horse.skeleton.get_bone_pose(bones[k]).basis.orthonormalized()
			var spin := _spin(poses[k], now, rate)
			if i > 0:
				worst = maxf(worst, spin.distance_to(spins[k]))
			poses[k] = now
			spins[k] = spin
	return worst


func test_it_is_never_frozen_at_rest() -> void:
	# At the game camera a metre is about 50 pixels.
	var course := _course()
	var horse: EachUisce = course.creature
	course.run(2.0, Vector3.ZERO, 0.0, RATE)
	var muzzle := AABB(_spot(course, horse.head, EachUisce.MUZZLE), Vector3.ZERO)
	var croup := AABB(_spot(course, horse.pelvis, HIP_POINT), Vector3.ZERO)
	var narrow := INF
	var wide := 0.0
	for i in 11 * RATE:
		course.run(1.0 / RATE, Vector3.ZERO, 0.0, RATE)
		muzzle = muzzle.expand(_spot(course, horse.head, EachUisce.MUZZLE))
		croup = croup.expand(_spot(course, horse.pelvis, HIP_POINT))
		var girth := horse.skeleton.get_bone_pose(horse.chest).basis.x.length()
		narrow = minf(narrow, girth)
		wide = maxf(wide, girth)
	assert_true(muzzle.size.length() > 0.2, "head travels %.2f m" % muzzle.size.length())
	assert_true(croup.size.length() > 0.08, "croup sways %.3f m" % croup.size.length())
	assert_true(wide - narrow > 0.03, "ribs swell by %.3f" % (wide - narrow))
	assert_true(course.worst_slide < 0.001, "hooves stay: %.2f mm" % (course.worst_slide * 1000.0))
	assert_eq(course.fewest_down, 4, "all four hooves are on the ground")
	assert_eq(course.bend_flips, 0)
	course.free_creature()


func test_it_rests_the_same_at_every_rate_and_stops_as_it_walks() -> void:
	var ends := PackedVector3Array()
	for rate: int in [60, 240]:
		var course := _course()
		var horse: EachUisce = course.creature
		course.run(7.0, Vector3.ZERO, 0.0, rate)
		ends.append(_spot(course, horse.head, EachUisce.MUZZLE))
		ends.append(_spot(course, horse.pelvis, HIP_POINT))
		course.run(1.2, Vector3(0.0, 0.0, -2.0), 0.0, rate)
		var loose := horse.skeleton.get_bone_pose(horse.pelvis).basis.orthonormalized()
		var tip := rad_to_deg((horse.trunk.basis.inverse() * loose).get_euler().z)
		assert_almost_eq(tip, 0.0, 0.5, "the pelvis is level again as it walks")
		course.free_creature()
	assert_almost_eq(ends[0], ends[2], 0.01, "head at 60 and 240 Hz")
	assert_almost_eq(ends[1], ends[3], 0.01, "croup at 60 and 240 Hz")


func test_notice_throws_its_head_up_before_it_sets_off() -> void:
	var course := _course()
	var horse: EachUisce = course.creature
	course.run(3.0, Vector3.ZERO, 0.0, RATE)
	var before := _spot(course, horse.head, EachUisce.POLL).y
	horse.look_point = HERO
	horse.notice()
	assert_true(horse.hit_move.is_playing(), "it has a move for it")
	var high := before
	var peak := 0.0
	for i in roundi(0.3 * RATE):
		course.run(1.0 / RATE, Vector3.ZERO, 0.0, RATE)
		var now := _spot(course, horse.head, EachUisce.POLL).y
		if now > high:
			high = now
			peak = float(i + 1) / RATE
	assert_true(high - before > 0.15, "head comes up %.2f m" % (high - before))
	assert_true(peak >= 0.1 and peak <= 0.22, "highest at %.3f s" % peak)
	assert_eq(course.fewest_down, 4, "no hoof leaves the ground")
	course.run(0.6, Vector3.ZERO, 0.0, RATE)
	assert_false(horse.hit_move.is_playing(), "and it is over soon after")
	course.free_creature()


func test_nothing_jolts_at_rest_or_as_it_notices() -> void:
	# The stagger, the sharpest thing it does, changes its head by 950.
	for rate: int in [60, 120]:
		var course := _course()
		var horse: EachUisce = course.creature
		var rest := _worst_jolt(course, 14.0, {}, rate)
		assert_true(rest > 0.5 and rest < 120.0, "rest: %.0f deg/s in a frame" % rest)
		horse.look_point = HERO
		var seen := _worst_jolt(course, 1.5, {0.0: horse.notice}, rate)
		assert_true(seen > 20.0 and seen < 250.0, "notice: %.0f deg/s in a frame" % seen)
		course.free_creature()


func test_an_attack_takes_over_from_notice_without_a_pop() -> void:
	# A strike shows on its first frame, so even from rest it sets off sharply.
	# Out of a notice it may be little sharper. Only the wind-up: the slam is
	# meant to be sudden.
	var alone := _course()
	alone.run(2.0, Vector3.ZERO, 0.0, 60)
	var usual := _worst_jolt(alone, 0.5, {0.05: alone.creature.attack}, 60)
	alone.free_creature()
	# It stands 0.3 s before it may strike (notice_time).
	for when: float in [0.3, 0.4, 0.5, 0.65]:
		var course := _course()
		var horse: EachUisce = course.creature
		course.run(2.0, Vector3.ZERO, 0.0, 60)
		horse.look_point = HERO
		horse.notice()
		assert_true(horse.hit_move.is_playing(), "it has noticed")
		course.run(when, Vector3.ZERO, 0.0, 60)
		var worst := _worst_jolt(course, 0.5, {0.05: horse.attack}, 60)
		assert_true(horse.hit_move.move == null, "the notice is dropped")
		assert_eq(horse.main_move.move.name, &"attack")
		var label := "at %.2f s: %.0f deg/s in a frame, %.0f alone" % [when, worst, usual]
		assert_true(worst < usual + 90.0, label)
		course.free_creature()


func test_the_weight_of_the_strike_carries_on() -> void:
	var course := _course()
	var horse: EachUisce = course.creature
	var withers := Vector3(0.0, 1.6, -0.36)
	var stands := _spot(course, horse.chest, withers).y
	horse.attack()
	course.run(horse.contact_time(), Vector3.ZERO, 0.0, RATE)
	var landed := _spot(course, horse.chest, withers).y
	var low := landed
	var low_at := 0.0
	var high := 0.0
	for i in RATE:
		course.run(1.0 / RATE, Vector3.ZERO, 0.0, RATE)
		var now := _spot(course, horse.chest, withers).y
		if now < low:
			low = now
			low_at = float(i + 1) / RATE
			high = now
		high = maxf(high, now)
	assert_true(landed - low > 0.1, "chest sinks %.3f m on" % (landed - low))
	assert_true(low_at > 0.1 and low_at < 0.3, "lowest %.2f s after the blow" % low_at)
	assert_true(high - stands > 0.015, "rebounds %.3f m past standing" % (high - stands))
	assert_true(course.worst_slide < 0.001, "hooves stay where they struck")
	course.free_creature()


func test_it_runs_with_its_eyes_on_the_hero_but_its_neck_easy() -> void:
	var course := _course()
	var horse: EachUisce = course.creature
	for i in 2 * RATE:
		horse.look_point = course.at + Vector3(-4.0, 1.2, -2.0)
		course.run(1.0 / RATE, Vector3(0.0, 0.0, -5.0), 0.0, RATE)
	var nose := _spot(course, horse.head, EachUisce.MUZZLE)
	nose -= _spot(course, horse.head, EachUisce.POLL)
	var yaw := rad_to_deg(atan2(-nose.x, -nose.z))
	assert_true(yaw > 10.0 and yaw < 32.0, "turned %.0f degrees to the left" % yaw)
	course.free_creature()


## Least distance in links between two points of the chain that are not neighbours.
static func _tightest(chain: HangingChain) -> float:
	var least := INF
	for i in chain.points.size():
		for k in range(i + 2, chain.points.size()):
			least = minf(least, chain.points[i].distance_to(chain.points[k]))
	return least / chain.link


## Points of the chain inside a foreleg, as thick as the bare bones of one.
static func _points_in_forelegs(horse: EachUisce) -> int:
	var inside := 0
	for at in horse._links.points:
		var place := horse.frame.affine_inverse() * at
		for leg in 2:
			for bone in LEG_THICK.size():
				var from := horse.leg_joint(leg, bone)
				var to := horse.leg_joint(leg, bone + 1)
				var near := Geometry3D.get_closest_point_to_segment(place, from, to)
				inside += int(place.distance_to(near) < LEG_THICK[bone])
	return inside


func test_the_chain_never_balls_up_and_hangs_soon_after_the_strike() -> void:
	for rate: int in [60, 120]:
		for act: StringName in [&"notice", &"attack"]:
			var course := _course()
			var horse: EachUisce = course.creature
			course.run(2.0, Vector3.ZERO, 0.0, rate)
			var stands := _spot(course, horse.head, EachUisce.BIT).y
			horse.look_point = HERO
			if act == &"notice":
				horse.notice()
			else:
				horse.attack()
			var tightest := INF
			var inside := 0
			var head_up := 0.0
			var askew := 0.0
			for i in 3 * rate:
				course.run(1.0 / rate, Vector3.ZERO, 0.0, rate)
				var now := float(i + 1) / rate
				var chain := horse._links
				tightest = minf(tightest, _tightest(chain))
				inside += _points_in_forelegs(horse)
				if act == &"attack" and now > horse.contact_time() + 0.15 and head_up == 0.0:
					if chain.points[0].y > 0.85 * stands:
						head_up = now
				var hangs := chain.points[chain.points.size() - 1] - chain.points[0]
				if rad_to_deg(hangs.angle_to(Vector3.DOWN)) > 35.0:
					askew = now
			var label := "%s at %d Hz" % [act, rate]
			assert_true(tightest > 1.2, "%s: links come within %.2f of one" % [label, tightest])
			assert_eq(inside, 0, label + ": points inside the forelegs")
			assert_true(askew - head_up < 0.35, "%s: askew %.2f s on" % [label, askew - head_up])
			course.free_creature()


func test_the_chain_survives_being_put_somewhere_else() -> void:
	# A little way off it is dragged along, far off it is laid out anew.
	for off: float in [0.5, 1.1, 1.9, 30.0]:
		for rate: int in [60, 120]:
			var course := _course()
			var horse: EachUisce = course.creature
			course.run(1.0, Vector3.ZERO, 0.0, rate)
			course.at.x += off
			var label := "%.1f m at %d Hz" % [off, rate]
			for i in 2 * rate:
				course.run(1.0 / rate, Vector3.ZERO, 0.0, rate)
				var points := horse._links.points
				for at in points:
					var far := at.distance_to(points[0])
					assert_true(far < 1.5, "%s: thrown %.1f m off" % [label, far])
			var hangs := horse._links.points[EachUisce.CHAIN_LINKS] - horse._links.points[0]
			assert_true(rad_to_deg(hangs.angle_to(Vector3.DOWN)) < 20.0, label + ": hangs again")
			course.free_creature()
