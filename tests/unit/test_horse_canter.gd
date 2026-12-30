extends "res://tests/test_case.gd"
## The Each-uisce's leading leg in a canter, and a body without hops (#157).

const Course := preload("res://tests/support/creature_course.gd")
const HORSE := "res://scenes/world/mobs/each_uisce.tscn"
const RATE := 120

var _course: Course


func before_each() -> void:
	_course = Course.new()
	_course.setup(tree, HORSE)


func after_each() -> void:
	_course.free_creature()


## A fresh horse at the start, standing.
func _again() -> void:
	after_each()
	before_each()


func _offsets(quad_gait: float, lead: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	Gait.fill_offsets(out, 4, quad_gait, 0.0, Vector4.ONE * lead)
	return out


## Seconds from the right fore's landing to the left fore's, over the stride.
## A little over a half to nearly one: the right one leads. Under a half: the left.
func _left_after_right(turn: float, speed: float) -> float:
	var landed := [-1.0, -1.0]
	var clock := [0.0]
	var watch := func(leg: int, _at: Vector3) -> void:
		if leg < 2:
			landed[leg] = clock[0]
	_course.creature.foot.connect(watch)
	var stride := 0.0
	for i in 2 * RATE:
		clock[0] = i / float(RATE)
		_course.run_ahead(1.0 / RATE, speed, turn, RATE)
	stride = _course.creature.rig.stride / speed
	_course.creature.foot.disconnect(watch)
	return fposmod((landed[0] - landed[1]) / stride, 1.0)


func test_walk_and_trot_have_no_lead() -> void:
	for gait: float in [Gait.Quad.WALK, 0.5, Gait.Quad.TROT]:
		var right := _offsets(gait, 1.0)
		var left := _offsets(gait, -1.0)
		for i in 4:
			assert_almost_eq(right[i], left[i], 0.0001, "leg %d at %.1f" % [i, gait])


func test_left_lead_mirrors_the_right() -> void:
	for gait: float in [Gait.Quad.CANTER, 2.5, Gait.Quad.GALLOP]:
		var right := _offsets(gait, 1.0)
		var left := _offsets(gait, -1.0)
		for i in 4:
			var apart := Gait.phase(left[i], right[i ^ 1])
			assert_almost_eq(apart, 0.5, 0.0001, "leg %d at %.1f" % [i, gait])
			assert_true(absf(left[i] - right[i]) <= 0.4, "short way from lead to lead")


func test_canter_leads_with_the_inside_leg() -> void:
	# The leading fore leg lands 0.3 of a stride after the other one.
	for speed: float in [5.0, 6.0]:
		assert_almost_eq(_left_after_right(1.2, speed), 0.3, 0.04, "left bend")
		assert_almost_eq(_left_after_right(-1.2, speed), 0.7, 0.04, "right bend")
	assert_almost_eq(_left_after_right(0.0, 6.0), 0.7, 0.04, "keeps its lead when straight")


func test_change_of_lead_leaves_every_stance_alone() -> void:
	# A flying change happens in the air. Shortest and longest time a foot stands
	# on the straight, against those through two changes.
	var ranges := []
	for turn: float in [0.0, 1.2]:
		_again()
		_course.run_ahead(1.6, 5.0, 0.0, RATE)
		var since := {}
		var stands := []
		var clock := [0.0]
		var lift := func(leg: int, _at: Vector3) -> void:
			if since.has(leg):
				stands.append(clock[0] - since[leg])
		var plant := func(leg: int, _at: Vector3) -> void: since[leg] = clock[0]
		_course.creature.rig.foot_lifted.connect(lift)
		_course.creature.rig.foot_planted.connect(plant)
		for i in 4 * RATE:
			clock[0] = i / float(RATE)
			_course.run_ahead(1.0 / RATE, 5.0, turn if i < 2 * RATE else -turn, RATE)
		_course.creature.rig.foot_lifted.disconnect(lift)
		_course.creature.rig.foot_planted.disconnect(plant)
		ranges.append([stands.min(), stands.max()])
	assert_true(ranges[1][0] > ranges[0][0] - 0.02, "shortest %s" % str(ranges))
	assert_true(ranges[1][1] < ranges[0][1] + 0.02, "longest %s" % str(ranges))
	assert_true(_course.worst_slide < 0.001, "planted feet hold")


func test_the_body_does_not_hop_when_it_sets_off() -> void:
	# It used to jump up 10 cm in one frame, on the first steps of a walk.
	for speed: float in [1.6, 5.0]:
		_again()
		_course.run(0.3, Vector3.ZERO, 0.0, RATE)
		var last := _course.creature.trunk.origin.y
		for i in RATE:
			_course.run_ahead(1.0 / RATE, speed, 0.0, RATE)
			var now := _course.creature.trunk.origin.y
			assert_true(absf(now - last) < 0.03, "%.1f m/s: %.1f cm" % [speed, 100 * (now - last)])
			last = now


func test_no_hop_or_hoof_flick_in_a_wild_chase() -> void:
	# A minute of changing speeds and turns: every gait change and early step.
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var speed := 0.0
	var turn := 0.0
	var hoofs := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	var height := 0.0
	var worst_hop := 0.0
	var worst_flick := 0.0
	var started := false
	for part in 80:
		var to_speed := dice.randf_range(0.0, 7.5)
		var to_turn := dice.randf_range(-3.0, 3.0)
		for i in roundi(dice.randf_range(0.3, 1.2) * RATE):
			speed = move_toward(speed, to_speed, 9.0 / RATE)
			turn = move_toward(turn, to_turn, 12.0 / RATE)
			_course.run_ahead(1.0 / RATE, speed, turn, RATE)
			var creature := _course.creature
			var now := creature.trunk.origin.y
			for leg in 4:
				var hoof := creature.skeleton.get_bone_pose(leg * 4 + 3).basis.y
				if started:
					worst_flick = maxf(worst_flick, rad_to_deg(hoof.angle_to(hoofs[leg])))
				hoofs[leg] = hoof
			if started:
				worst_hop = maxf(worst_hop, absf(now - height))
			height = now
			started = true
	assert_true(worst_hop < 0.05, "trunk %.1f cm in a frame" % (worst_hop * 100.0))
	assert_true(worst_flick < 30.0, "hoof %.0f degrees in a frame" % worst_flick)
	assert_true(_course.worst_slide < 0.001)
