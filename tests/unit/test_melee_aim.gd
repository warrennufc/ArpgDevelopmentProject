extends "res://tests/test_case.gd"
## Who a melee attack is meant for and who it reaches (spec 0003 section 4, spec 0002's
## arc), by plain geometry. The hero stands at the origin and the cursor is along +x.

const REACH := 2.5
const ARC := 150.0
const HERO := Vector3.ZERO

var bodies: Array[Node3D] = []


## A mob as MeleeAim sees one: a place, a radius and a Health.
class Body:
	extends Node3D
	var hit_radius := 0.4


func after_each() -> void:
	for body in bodies:
		if is_instance_valid(body):
			body.free()


func _mob(at: Vector3, radius := 0.4) -> Body:
	var body := Body.new()
	body.hit_radius = radius
	var health := Health.new()
	health.name = "Health"
	body.add_child(health)
	body.add_to_group(&"mobs")
	tree.root.add_child(body)
	body.global_position = at
	bodies.append(body)
	return body


## A place on the ground this far from the hero and this many degrees off +x.
func _at(metres: float, degrees: float) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)) * metres


func test_only_living_bodies_can_be_aimed_at() -> void:
	var well := _mob(Vector3.ZERO)
	var dead := _mob(Vector3.ZERO)
	(dead.get_node(^"Health") as Health).take_damage(INF)
	var leaving := _mob(Vector3.ZERO)
	leaving.queue_free()
	var lifeless := Node3D.new()
	lifeless.add_to_group(&"mobs")
	tree.root.add_child(lifeless)
	bodies.append(lifeless)
	var only: Array[Node3D] = [well]
	assert_eq(MeleeAim.living(tree), only)
	assert_false(MeleeAim.is_alive(null), "nobody")
	well.free()
	assert_false(MeleeAim.is_alive(well), "one that is gone")


func test_a_body_without_a_radius_counts_as_a_mans() -> void:
	var plain := Node3D.new()
	assert_almost_eq(MeleeAim.radius_of(plain), 0.4)
	plain.free()


func test_the_edge_is_measured_on_the_ground_and_never_below_zero() -> void:
	assert_almost_eq(MeleeAim.edge_distance(HERO, _mob(Vector3(3, 4, 4), 1.0)), 4.0)
	assert_eq(MeleeAim.edge_distance(HERO, _mob(Vector3(0.5, 0, 0), 1.0)), 0.0, "inside it")


## 1.3 times its radius, all the way up a standing body.
func test_the_cursor_is_on_a_body_a_little_wider_than_it_is() -> void:
	var mobs: Array[Node3D] = [_mob(Vector3.ZERO, 1.0)]
	var cases := {
		Vector3(1.29, 1.0, 0): true,
		Vector3(1.31, 1.0, 0): false,
		Vector3(1.29, 1.7, 0): true,
		Vector3(0, 1.7 + 1.29, 0): true,
		Vector3(0, 1.7 + 1.31, 0): false,
	}
	for past: Vector3 in cases:
		var found := MeleeAim.hovered(past + Vector3.BACK * 20.0, Vector3.FORWARD, mobs)
		assert_eq(found == mobs[0], cases[past], "a ray past %s" % past)
	var away := MeleeAim.hovered(Vector3(0, 1, 20), Vector3.BACK, mobs)
	assert_eq(away, null, "behind the camera")


func test_of_two_under_the_cursor_the_nearer_to_it_is_meant() -> void:
	var left := _mob(Vector3(-0.3, 0, 0))
	var right := _mob(Vector3(0.3, 0, 0))
	for mobs: Array[Node3D] in [[left, right] as Array[Node3D], [right, left] as Array[Node3D]]:
		for near: Node3D in mobs:
			var from := Vector3(near.global_position.x / 3.0, 1, 20)
			assert_eq(MeleeAim.hovered(from, Vector3.FORWARD, mobs), near)


func test_the_hovered_enemy_comes_first_then_the_cursors_then_the_cones() -> void:
	var cursor := Vector3(6, 0, 0)
	var hovered := _mob(Vector3(0, 0, 9))
	var at_cursor := _mob(Vector3(6, 0, 1))
	var in_cone := _mob(Vector3(2, 0, 0))
	var mobs: Array[Node3D] = [in_cone, at_cursor, hovered]
	assert_eq(MeleeAim.pick(HERO, cursor, hovered, REACH, mobs), hovered)
	assert_eq(MeleeAim.pick(HERO, cursor, null, REACH, mobs), at_cursor)
	mobs.erase(at_cursor)
	assert_eq(MeleeAim.pick(HERO, cursor, null, REACH, mobs), in_cone)
	mobs.erase(in_cone)
	assert_eq(MeleeAim.pick(HERO, cursor, null, REACH, mobs), null, "nobody near")


## The spec's own numbers, with the enemy outside the cone.
func test_an_edge_one_metre_from_the_cursor_is_near_enough() -> void:
	var cursor := Vector3(1, 0, 0)
	for gap: float in [0.99, 1.1]:
		var mobs: Array[Node3D] = [_mob(Vector3(1, 0, 0.4 + gap))]
		var found := MeleeAim.pick(HERO, cursor, null, REACH, mobs)
		assert_eq(found == mobs[0], gap < 1.0, "edge %.2f m from the cursor" % gap)


func test_the_cone_is_thirty_degrees_to_each_side() -> void:
	for degrees: float in [29.0, -29.0, 31.0, -31.0]:
		var mobs: Array[Node3D] = [_mob(_at(3.0, degrees))]
		var found := MeleeAim.pick(HERO, Vector3(9, 0, 0), null, REACH, mobs)
		assert_eq(found == mobs[0], absf(degrees) < 30.0, "%.0f degrees off" % degrees)


func test_the_cone_ends_two_metres_past_the_reach() -> void:
	for past: float in [1.99, 2.01]:
		var mobs: Array[Node3D] = [_mob(_at(REACH + past + 0.4, 0.0))]
		var found := MeleeAim.pick(HERO, Vector3(20, 0, 0), null, REACH, mobs)
		assert_eq(found == mobs[0], past < 2.0, "edge %.2f m past the reach" % past)


func test_the_nearest_of_several_is_picked_in_any_order() -> void:
	var near := _mob(_at(2.0, 20.0))
	var far := _mob(_at(3.0, 0.0))
	for mobs: Array[Node3D] in [[near, far] as Array[Node3D], [far, near] as Array[Node3D]]:
		var label := "first in the list: %s" % ("near" if mobs[0] == near else "far")
		var in_cone := MeleeAim.pick(HERO, Vector3(20, 0, 0), null, REACH, mobs)
		assert_eq(in_cone, near, "to the hero, " + label)
		var at_cursor := MeleeAim.pick(HERO, Vector3(2.8, 0, 0), null, REACH, mobs)
		assert_eq(at_cursor, far, "to the cursor, " + label)


## Spec 0002: an edge at 2.45 m and 74 degrees is hit; one at 2.55 m or 76 degrees is not.
func test_a_swing_reaches_what_its_arc_touches() -> void:
	var to_side := rad_to_deg(asin(0.4 / 2.5))
	var cases := [
		[2.45 + 0.4, 0.0, true],
		[2.55 + 0.4, 0.0, false],
		[2.5, 74.0 + to_side, true],
		[2.5, -74.0 - to_side, true],
		[2.5, 76.0 + to_side, false],
		[2.5, -76.0 - to_side, false],
		[2.5, 180.0, false],
	]
	for case: Array in cases:
		var mob := _mob(_at(case[0], case[1]))
		var hit := MeleeAim.reaches(HERO, Vector3.RIGHT, REACH, ARC, mob)
		assert_eq(hit, case[2], "centre at %.2f m, %.1f degrees" % [case[0], case[1]])


func test_one_he_stands_inside_is_hit_even_from_behind() -> void:
	var big := _mob(Vector3(-0.9, 0, 0), 1.0)
	assert_true(MeleeAim.reaches(HERO, Vector3.RIGHT, REACH, ARC, big))
	big.global_position = Vector3(-1.1, 0, 0)
	assert_false(MeleeAim.reaches(HERO, Vector3.RIGHT, REACH, 60.0, big), "but not beside it")


func test_height_never_matters_to_a_swing() -> void:
	var mob := _mob(Vector3(2, 3, 0))
	assert_true(MeleeAim.reaches(HERO, Vector3(1, -2, 0), REACH, ARC, mob))
