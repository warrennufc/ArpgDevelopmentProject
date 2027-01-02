extends "res://tests/test_case.gd"
## The Shellback Crab at rest, as it notices the hero, and its legs beside the
## hatch.

const Course := preload("res://tests/support/creature_course.gd")
const CRAB := "res://scenes/world/mobs/shellback_crab.tscn"
const FRONT := Vector3(0.0, 0.0, -3.0)
const HERO := Vector3(-1.0, 1.4, -4.0)
const HEAVY := 80.0
## CreatureMob stands this long after it notices the hero.
const NOTICE_TIME := 0.3

## How the blockout's tubes and slabs lie in its mesh: see SkinnedBlockout.
const SIDES := SkinnedBlockout.SIDES
const LEG_RINGS := 10
const LEG_POINTS := LEG_RINGS * SIDES + 2
const SLAB_POINTS := 24
const HATCH_SLABS := 11
## Points tried along each leg between two rings.
const LEG_SAMPLES := 6
const LEAST_AIR := 0.02
const FAR := 0.1


func _course(rate: int = 60, seconds: float = 0.3) -> Course:
	var course := Course.new()
	course.setup(tree, CRAB)
	course.run(seconds, Vector3.ZERO, 0.0, rate)
	return course


func _bone(creature: ProceduralCreature, bone: String) -> Transform3D:
	return creature.skeleton.get_bone_pose(creature.skeleton.find_bone(bone))


## Tip of a claw as drawn, in the crab's yaw frame.
func _claw(creature: ProceduralCreature, side: int) -> Vector3:
	return _bone(creature, "Arm%d_2" % side) * Vector3(0.0, creature.data.arms[side].tip, 0.0)


## Both claw tips, the front of the hull and two corners of the hatch.
func _marks(creature: ProceduralCreature) -> PackedVector3Array:
	var hatch := _bone(creature, "Hatch")
	return PackedVector3Array(
		[
			_claw(creature, 0),
			_claw(creature, 1),
			creature.trunk * Vector3(0.0, 0.5, -0.5),
			hatch * Vector3(0.5, 0.8, -0.5),
			hatch * Vector3(-0.5, 0.8, 0.5),
		]
	)


func test_it_is_alive_at_rest() -> void:
	var course := _course(60, 1.5)
	var creature := course.creature
	var hatch_rest := creature.trunk.affine_inverse() * _bone(creature, "Hatch")
	var reach: Array[AABB] = []
	for at in _marks(creature):
		reach.append(AABB(at, Vector3.ZERO))
	var creak := 0.0
	for i in 12 * 60:
		course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
		var marks := _marks(creature)
		for k in marks.size():
			reach[k] = reach[k].expand(marks[k])
		var hatch := creature.trunk.affine_inverse() * _bone(creature, "Hatch")
		var turned := (hatch_rest.basis.inverse() * hatch.basis).get_rotation_quaternion()
		creak = maxf(creak, rad_to_deg(turned.get_angle()))
	# 1 m is about 50 pixels at the game camera.
	assert_true(reach[0].size.length() > 0.3, "left claw picks: %s" % reach[0].size)
	assert_true(reach[1].size.length() > 0.3, "right claw picks: %s" % reach[1].size)
	assert_true(reach[2].size.y > 0.04, "the hull breathes: %s" % reach[2].size)
	assert_true(creak > 1.0, "the hatch creaks %.1f degrees" % creak)
	assert_true(course.worst_slide < 0.001, "feet stay put")
	assert_eq(course.plants, 0, "and none steps")
	course.free_creature()


func test_rest_is_the_same_at_every_rate_and_stops_when_it_walks() -> void:
	var ends: Array[PackedVector3Array] = []
	for rate: int in [60, 240]:
		var course := _course(rate, 4.4)
		ends.append(_marks(course.creature))
		course.free_creature()
	for k in ends[0].size():
		assert_almost_eq(ends[0][k], ends[1][k], 0.006, "60 and 240 Hz, mark %d" % k)
	var course := _course(60, 2.5)
	course.run(0.5, Vector3(2.0, 0.0, 0.0), 0.0, 60)
	for channel: int in [MoveTrack.Channel.ARM_L_POS, MoveTrack.Channel.BODY_ROT]:
		assert_almost_eq(course.creature._keys[channel], Vector3.ZERO, 0.001, "walking")
	course.free_creature()


func test_each_eye_looks_at_the_hero_even_while_it_walks() -> void:
	var course := _course(60, 1.0)
	var creature := course.creature
	var turned := [0.0, 0.0]
	for i in 60:
		creature.look_point = course.at + Vector3(-3.0, 1.0, -3.0)
		course.run(1.0 / 60.0, Vector3(2.0, 0.0, 0.0), 0.0, 60)
	for side in 2:
		var stalk := creature.skeleton.find_bone("Eye%d" % side)
		assert_true(stalk >= 0, "its own stalk")
		if stalk < 0:
			continue
		var ahead := creature.skeleton.get_bone_pose(stalk).basis * Vector3.FORWARD
		turned[side] = rad_to_deg(atan2(-ahead.x, -ahead.z))
		assert_true(turned[side] > 25.0, "eye %d turned %.0f degrees" % [side, turned[side]])
	assert_true(absf(turned[0] - turned[1]) > 3.0, "not as one: %s" % [turned])
	course.free_creature()


func test_notice_is_a_threat_that_shows_before_it_sets_off() -> void:
	var course := _course(60, 3.0)
	var creature := course.creature
	var nose := (creature.trunk * Vector3(0.0, 0.5, -0.5)).y
	creature.look_point = HERO
	creature.notice()
	var peak := 0.0
	var highest := 0.0
	var lowest_nose := 0.0
	var steepest := 0.0
	var topmost := 0.0
	var snaps := 0
	var was_open := false
	for i in roundi(NOTICE_TIME * 60.0):
		course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
		var raised := minf(_claw(creature, 0).y, _claw(creature, 1).y)
		if raised > highest + 0.01:
			highest = raised
			peak = (i + 1) / 60.0
		steepest = maxf(steepest, rad_to_deg(creature.trunk.basis.get_euler().x))
		topmost = maxf(topmost, maxf(_claw(creature, 0).y, _claw(creature, 1).y))
		var grip := creature._keys[MoveTrack.Channel.GRIP]
		if was_open and maxf(grip.x, grip.y) < 0.15:
			snaps += 1
			was_open = false
		elif minf(grip.x, grip.y) > 0.8:
			was_open = true
		lowest_nose = minf(lowest_nose, (creature.trunk * Vector3(0.0, 0.5, -0.5)).y - nose)
	assert_true(highest > 0.85, "both claws up: %.2f m" % highest)
	assert_true(peak >= 0.1 and peak <= 0.24, "peaks at %.2f s" % peak)
	var spread := _claw(creature, 1).x - _claw(creature, 0).x
	assert_true(spread > 1.6, "flung wide: %.2f m" % spread)
	# The slam's wind-up goes down behind the hatch first, then rears by 24
	# degrees with its crusher at 1.9 m. This does neither.
	assert_true(steepest < 9.0, "stays level: %.1f degrees" % steepest)
	assert_true(topmost < 1.4, "claws stay below the slam's: %.2f m" % topmost)
	assert_eq(snaps, 2, "both claws snap twice before it sets off")
	assert_true(lowest_nose > -0.02, "hull only rises: %.2f m" % lowest_nose)
	course.run(1.0, Vector3(2.0, 0.0, 0.0), 0.0, 60)
	assert_false(creature.hit_move.is_playing(), "melts into the walk")
	assert_true(course.worst_slide < 0.001, "slid %.2f mm" % (course.worst_slide * 1000.0))
	course.free_creature()


func test_an_attack_takes_over_from_notice_without_a_pop() -> void:
	for rate: int in [60, 120]:
		for when: float in [0.05, 0.12, 0.2, 0.3, 0.4, 0.55]:
			var course := _course(rate, 3.0)
			var creature := course.creature
			assert_true(creature.data.find_move(&"notice") != null, "has a notice")
			creature.look_point = HERO
			creature.notice()
			course.run(when, Vector3.ZERO, 0.0, rate)
			var last := _marks(creature)
			assert_true(creature.attack(), "never held up")
			var jump := 0.0
			for i in roundi(0.4 * rate):
				course.run(1.0 / rate, Vector3.ZERO, 0.0, rate)
				var marks := _marks(creature)
				for k in marks.size():
					jump = maxf(jump, marks[k].distance_to(last[k]) * rate)
				last = marks
			# The slam itself throws the claw at 43 m/s.
			assert_true(jump < 25.0, "%d Hz at %.2f s: %.0f m/s" % [rate, when, jump])
			course.run(creature.contact_time(), Vector3.ZERO, 0.0, rate)
			assert_true(course.worst_slide < 0.001, "feet hold")
			course.free_creature()


func test_the_slam_carries_on_after_the_blow() -> void:
	var course := _course(120)
	var creature := course.creature
	creature.attack()
	course.run(creature.contact_time(), Vector3.ZERO, 0.0, 120)
	var hull := Vector3(0.0, 0.5, 0.0)
	var struck := (creature.trunk * hull).y
	var dug := _claw(creature, 1)
	var lowest := struck
	var rebound := struck
	var moved := 0.0
	for i in roundi(0.25 * 120):
		course.run(1.0 / 120.0, Vector3.ZERO, 0.0, 120)
		var now := (creature.trunk * hull).y
		if now < lowest:
			lowest = now
			rebound = now
		rebound = maxf(rebound, now)
		moved = maxf(moved, _claw(creature, 1).distance_to(dug))
	assert_true(struck - lowest > 0.03, "sinks past the blow: %.3f m" % (struck - lowest))
	assert_true(rebound - lowest > 0.05, "and rebounds: %.3f m" % (rebound - lowest))
	assert_true(moved < 0.06, "the claw stays dug in: %.3f m" % moved)
	course.free_creature()


func test_no_leg_touches_the_hatch() -> void:
	var clear := _Clearance.new()
	var course := _course()
	clear.setup(course.creature)
	course.creature.attack()
	for i in 105:
		course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
		clear.measure()
	assert_true(clear.least > LEAST_AIR, "slam: %.0f mm" % (clear.least * 1000.0))
	course.free_creature()
	# A negative moment: hit while it stands.
	for when: float in [-1.0, 0.2, 0.5, 0.65, 0.75, 0.82, 0.88, 0.95, 1.1]:
		for side in 8:
			course = _course()
			clear.setup(course.creature)
			if when > 0.0:
				course.creature.attack()
				course.run(when, Vector3.ZERO, 0.0, 60)
			course.creature.take_hit(HEAVY, true, FRONT.rotated(Vector3.UP, side * PI / 4.0))
			for i in 24:
				course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
				clear.measure()
			var label := "hit from side %d at %.2f s" % [side, when]
			assert_true(clear.least > LEAST_AIR, "%s: %.0f mm" % [label, clear.least * 1000.0])
			course.free_creature()


## Measures the air between the skin of the legs and the wood of the hatch.
class _Clearance:
	## Least air so far in metres, negative inside the wood. Starts at FAR.
	var least := FAR
	var _skeleton: Skeleton3D
	var _hatch: int
	## Leg points as [bone, place on it, other bone, place on it, its share].
	var _skin: Array[Array] = []
	## Slabs as the way into each and its half size.
	var _into: Array[Transform3D] = []
	var _halves := PackedVector3Array()
	var _bounds := AABB()

	func setup(creature: ProceduralCreature) -> void:
		least = FAR
		_skeleton = creature.skeleton
		_hatch = _skeleton.find_bone("Hatch")
		var arrays := creature.body_mesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		_read_slabs(points, bones)
		_skin.clear()
		for leg in creature.data.legs.size():
			var bone := _skeleton.find_bone("Leg%d_0" % leg)
			var first := 0
			while bones[first * 4] != bone:
				first += 1
			for i in range(first, first + LEG_POINTS - 2):
				var a := bones[i * 4]
				var b := bones[i * 4 + 1]
				var on_a := _skeleton.get_bone_rest(a).affine_inverse() * points[i]
				var on_b := _skeleton.get_bone_rest(b).affine_inverse() * points[i]
				_skin.append([a, on_a, b, on_b, weights[i * 4 + 1]])

	func _read_slabs(points: PackedVector3Array, bones: PackedInt32Array) -> void:
		_into.clear()
		_halves.clear()
		var first := 0
		while bones[first * 4] != _hatch:
			first += 1
		for slab in HATCH_SLABS:
			# Six faces of four points: both ends of each axis in turn.
			var faces := PackedVector3Array()
			for face in 6:
				var middle := Vector3.ZERO
				for k in 4:
					middle += points[first + slab * SLAB_POINTS + face * 4 + k] * 0.25
				faces.append(middle)
			var axes := Basis(faces[1] - faces[0], faces[3] - faces[2], faces[5] - faces[4])
			var half := axes.get_scale() * 0.5
			var place := Transform3D(axes.orthonormalized(), (faces[0] + faces[1]) * 0.5)
			_into.append(place.affine_inverse())
			_halves.append(half)
			var box := place * AABB(-half, half * 2.0)
			_bounds = box if slab == 0 else _bounds.merge(box)
		_bounds = _bounds.grow(FAR)

	func measure() -> void:
		var back := _skeleton.get_bone_pose(_hatch).affine_inverse()
		var now := PackedVector3Array()
		for point in _skin:
			var at: Vector3 = _skeleton.get_bone_pose(point[0]) * (point[1] as Vector3)
			if point[4] > 0.0:
				at = at.lerp(_skeleton.get_bone_pose(point[2]) * (point[3] as Vector3), point[4])
			now.append(back * at)
		for i in now.size():
			if i % (LEG_RINGS * SIDES) >= (LEG_RINGS - 1) * SIDES:
				continue
			var end := now[i + SIDES]
			if not AABB(now[i], Vector3.ZERO).expand(end).intersects(_bounds):
				continue
			for k in LEG_SAMPLES:
				least = minf(least, _air(now[i].lerp(end, float(k) / LEG_SAMPLES)))

	func _air(at: Vector3) -> float:
		var nearest := FAR
		if not _bounds.has_point(at):
			return nearest
		for slab in _into.size():
			var out := (_into[slab] * at).abs() - _halves[slab]
			var deepest := maxf(out.x, maxf(out.y, out.z))
			var away := out.max(Vector3.ZERO).length() if deepest > 0.0 else deepest
			nearest = minf(nearest, away)
		return nearest
