extends "res://tests/test_case.gd"
## What the mob review found: hooves dragged through a strike, bodies that
## jumped when a move was cut off, and motion that changed with the frame rate.

const Course := preload("res://tests/support/creature_course.gd")
const CRAB := "res://scenes/world/mobs/shellback_crab.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce.tscn"
const FRONT := Vector3(0.0, 0.0, -3.0)


func _course(scene: String, yaw: float = 0.0) -> Course:
	var course := Course.new()
	course.setup(tree, scene)
	course.yaw = yaw
	course.creature.rig.place(Vector3.ZERO, yaw)
	course.run(0.3, Vector3.ZERO, 0.0, 60)
	return course


## Tip of a crab's claw as drawn, in the world.
func _claw(crab: ShellbackCrab, side: int) -> Vector3:
	var bone := crab.skeleton.find_bone("Arm%d_2" % side)
	return (
		crab.frame * (crab.skeleton.get_bone_pose(bone) * Vector3(0, crab.data.arms[side].tip, 0))
	)


func test_a_carried_hoof_never_drags_on_the_ground() -> void:
	for rate: int in [60, 120, 240]:
		var course := _course(HORSE)
		var rig := course.creature.rig
		course.creature.attack()
		var last := rig.feet.duplicate()
		var worst := 0.0
		for i in 2 * rate:
			course.run(1.0 / rate, Vector3.ZERO, 0.0, rate)
			for leg in 2:
				var step := rig.feet[leg] - last[leg]
				step.y = 0.0
				# Arriving counts too: the frame it is planted.
				if rig.states[leg] != LegRig.State.SWING and rig.feet[leg].y < 0.03:
					if last[leg].y < 0.03:
						worst = maxf(worst, step.length())
			last = rig.feet.duplicate()
		assert_true(worst < 0.01, "%d Hz dragged %.1f cm" % [rate, worst * 100.0])
		course.free_creature()


func test_hooves_land_where_the_telegraph_says() -> void:
	var course := _course(HORSE)
	var landed := []
	course.creature.foot.connect(func(_leg: int, at: Vector3) -> void: landed.append(at))
	course.creature.attack()
	course.run(1.05, Vector3.ZERO, 0.0, 60)
	var strike := course.creature.data.find_move(&"attack").strike_point
	assert_eq(landed.size(), 2)
	for at: Vector3 in landed:
		assert_true(absf(at.z - strike.z) < 0.15, "landed %.2f, ring %.2f" % [at.z, strike.z])
	course.run(0.12, Vector3.ZERO, 0.0, 60)
	for leg in 2:
		assert_almost_eq(course.creature.rig.feet[leg], landed[leg], 0.001, "hooves stay put")
	course.run(1.6, Vector3.ZERO, 0.0, 60)
	for leg in 2:
		var home := course.creature.rig.rest_point(leg, Vector3.ZERO, 0.0)
		assert_true(course.creature.rig.feet[leg].distance_to(home) < 0.16, "steps home")
	course.free_creature()


func test_a_cut_off_move_does_not_throw_the_body() -> void:
	# A jump shows as a sudden change of speed: metres a frame, from one frame
	# to the next at 60 fps. The slam itself reaches 0.11.
	var most := 0.16
	for scene: String in [CRAB, HORSE]:
		for when: float in [0.3, 0.5, 0.7, 0.76, 0.8, 0.95, 1.05]:
			for act: String in ["die", "heavy"]:
				var course := _course(scene)
				course.creature.attack()
				course.run(when, Vector3.ZERO, 0.0, 60)
				if act == "die":
					course.creature.die()
				else:
					course.creature.take_hit(80.0, true, FRONT)
				var worst := 0.0
				var steps := [Vector3.ZERO, Vector3.ZERO]
				var high := 0.5 if scene == CRAB else 1.2
				for i in 30:
					var before := course.creature.trunk
					course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
					for end in 2:
						var spot := Vector3(0.0, high, 0.9 * end - 0.4)
						var step := course.creature.trunk * spot - before * spot
						worst = maxf(worst, step.distance_to(steps[end]))
						steps[end] = step
				var label := "%s %s at %.2f s" % [scene.get_file(), act, when]
				assert_true(worst < most, "%s: %.1f cm in a frame" % [label, worst * 100.0])
				course.free_creature()


## Knees and hips over an attack with one heavy hit in it: the furthest a knee
## moves in a frame, and the lowest hip and knee, in metres.
func _legs_through(scene: String, when: float, side: int) -> Array:
	var course := _course(scene)
	var creature := course.creature
	creature.attack()
	var legs := creature.data.legs.size()
	var knees := PackedVector3Array()
	knees.resize(legs)
	var jump := 0.0
	var hip := INF
	var low := INF
	var hit_at := roundi(when * 60.0)
	for i in hit_at + 50:
		for leg in legs:
			knees[leg] = creature.leg_joint(leg, 1)
		if i == hit_at:
			creature.take_hit(80.0, true, FRONT.rotated(Vector3.UP, side * PI / 4.0))
		course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
		for leg in legs:
			var knee := creature.leg_joint(leg, 1)
			jump = maxf(jump, knee.distance_to(knees[leg]))
			low = minf(low, knee.y)
			hip = minf(hip, creature.leg_joint(leg, 0).y)
	course.free_creature()
	return [jump, hip, low]


func test_a_hit_in_an_attack_from_any_side_never_snaps_a_leg() -> void:
	# The crab's slam alone moves a knee 22 cm in a frame and takes a hip down
	# to 20 cm; the horse's rear 18 cm and 81 cm.
	for want: Array in [[CRAB, 0.17, 0.5], [HORSE, 0.7, 0.4]]:
		for step in 11:
			var when := 0.02 + 0.16 * step if step < 4 else 0.1 * step + 0.24
			for side in 8:
				var got := _legs_through(want[0], when, side)
				var label := "%s, side %d at %.2f s" % [want[0].get_file(), side, when]
				assert_true(got[0] < 0.32, "%s: knee %.0f cm a frame" % [label, got[0] * 100.0])
				assert_true(got[1] > want[1], "%s: hip at %.0f cm" % [label, got[1] * 100.0])
				assert_true(got[2] > want[2], "%s: knee at %.0f cm" % [label, got[2] * 100.0])


func test_the_trunk_sinks_before_a_planted_leg_is_straight() -> void:
	# Straighter than this a knee snaps through its last few degrees.
	for speed: float in [1.5, 3.2, 8.0]:
		var course := _course(HORSE)
		var creature := course.creature
		var straightest := 0.0
		for i in 240:
			course.run_ahead(1.0 / 60.0, speed, 0.6, 60)
			for leg in creature.data.legs.size():
				if creature.rig.states[leg] != LegRig.State.DOWN:
					continue
				var spec := creature.data.legs[leg]
				var hip := creature.leg_joint(leg, 0)
				var ankle := creature.leg_joint(leg, spec.bone_count() - 1)
				straightest = maxf(straightest, hip.distance_to(ankle) / spec.reach())
		assert_true(straightest < 0.98, "%.1f m/s: %.3f of its reach" % [speed, straightest])
		course.free_creature()


func test_claws_stay_above_ground_facing_any_way() -> void:
	for yaw: float in [0.0, 0.5]:
		var course := _course(CRAB, yaw)
		var crab: ShellbackCrab = course.creature
		var lowest := 9.0
		crab.attack()
		for i in 240:
			course.run(1.0 / 120.0, Vector3.ZERO, 0.0, 120)
			lowest = minf(lowest, minf(_claw(crab, 0).y, _claw(crab, 1).y))
		crab.die()
		for i in 240:
			course.run(1.0 / 120.0, Vector3.ZERO, 0.0, 120)
			lowest = minf(lowest, minf(_claw(crab, 0).y, _claw(crab, 1).y))
		assert_true(lowest > -0.001, "yaw %.1f: claw at %.1f cm" % [yaw, lowest * 100.0])
		course.free_creature()


func test_death_finishes_once_in_a_long_frame() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		var ended := [0]
		course.creature.death_finished.connect(func() -> void: ended[0] += 1)
		course.creature.die()
		var length := course.creature.data.find_move(&"death").duration
		course.run(length - 0.05, Vector3.ZERO, 0.0, 60)
		for i in 3:
			course.creature._process(0.2)
		assert_eq(ended[0], 1, scene.get_file())
		course.free_creature()


## Walks a creature on a mover that only moves on 60 Hz ticks, drawn at any
## rate, through the creature's own tick blending. Returns mean pitch (deg),
## mean feet down, steps a second, and the longest move in one frame against
## the usual one.
func _over_ticks(scene: String, velocity: Vector3, rate: int) -> Array:
	var mover := Node3D.new()
	# The ticks here are made by hand, so the engine must not blend them too.
	mover.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tree.root.add_child(mover)
	var creature: ProceduralCreature = (load(scene) as PackedScene).instantiate()
	mover.add_child(creature)
	creature.set_process(false)
	creature.set_physics_process(false)
	creature.set_ground_height(func(_at: Vector3) -> float: return 0.0)
	creature.snap()
	var steps := [0]
	creature.foot.connect(func(_leg: int, _at: Vector3) -> void: steps[0] += 1)
	var ticks := 0
	var pitch := 0.0
	var down := 0.0
	var longest := 0.0
	for i in 7 * rate:
		var time := (i + 1) * 60.0 / rate
		while ticks < floori(time + 0.0001):
			ticks += 1
			mover.position += velocity / 60.0
			creature._physics_process(1.0 / 60.0)
		if i == 2 * rate:
			steps[0] = 0
		var was := creature.rig.origin
		creature.move_to(1.0 / rate, creature._parent_place(time - ticks))
		if i >= 2 * rate:
			pitch += rad_to_deg(creature.trunk.basis.get_euler().x) / (5 * rate)
			longest = maxf(longest, was.distance_to(creature.rig.origin))
			down += float(creature.rig.feet_down()) / (5 * rate)
	mover.free()
	return [pitch, down, steps[0] / 5.0, longest * rate / velocity.length()]


func test_motion_is_the_same_at_any_frame_rate_over_60_hz_ticks() -> void:
	for want: Array in [
		[CRAB, Vector3(1.3, 0, 0)],
		[CRAB, Vector3(3.2, 0, 0)],
		[HORSE, Vector3(0, 0, -1.6)],
		[HORSE, Vector3(0, 0, -7.5)]
	]:
		var base := _over_ticks(want[0], want[1], 60)
		for rate: int in [144, 240]:
			var other := _over_ticks(want[0], want[1], rate)
			var label := "%s %d fps: %s, 60 fps: %s" % [want[0].get_file(), rate, other, base]
			assert_almost_eq(other[0], base[0], 0.5, label + " pitch")
			assert_almost_eq(other[1], base[1], 0.15, label + " feet down")
			assert_almost_eq(other[2], base[2], base[2] * 0.08, label + " steps")
			assert_almost_eq(other[3], 1.0, 0.02, label + " glides, no staircase")


func test_uneven_steps_leave_no_false_lean() -> void:
	# Fed the raw staircase of a 60 Hz mover drawn at 240 fps.
	var course := _course(HORSE)
	var pitch := 0.0
	var at := Vector3.ZERO
	for i in 240 * 6:
		if i % 4 == 0:
			at.z -= 1.6 / 60.0
		course.creature.advance(1.0 / 240.0, at, 0.0)
		if i >= 240 * 2:
			pitch += rad_to_deg(course.creature.trunk.basis.get_euler().x) / (240 * 4)
	assert_true(absf(pitch) < 0.7, "mean pitch %.1f deg" % pitch)
	course.free_creature()


## Counts what a telegraph would hear: started, landed, cancelled.
func _listen(creature: ProceduralCreature) -> Array:
	var heard := [0, 0, 0]
	creature.attack_started.connect(func(_move: KeyedMove) -> void: heard[0] += 1)
	creature.contact.connect(
		func(move: StringName, _at: Vector3) -> void: heard[1] += int(move == &"attack")
	)
	creature.attack_cancelled.connect(func(_move: KeyedMove) -> void: heard[2] += 1)
	return heard


func test_every_telegraph_ends() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		var heard := _listen(course.creature)
		var starts := 0
		for i in 5:
			starts += int(course.creature.attack())
			course.run(0.5, Vector3.ZERO, 0.0, 60)
		assert_eq(starts, heard[0], "a refused attack says nothing")
		course.run(3.0, Vector3.ZERO, 0.0, 60)
		assert_eq(heard[1], starts, "asked every half second, each attack still lands")
		assert_eq(heard[2], 0)
		for end: String in ["snap", "die"]:
			course.creature.attack()
			course.run(0.4, Vector3.ZERO, 0.0, 60)
			course.creature.call(end)
			course.creature.call(end)
		assert_eq(heard, [starts + 2, starts, 2], "one cancel each")
		course.free_creature()


func test_stagger_cancels_a_wind_up_but_not_a_landed_blow() -> void:
	var course := _course(HORSE)
	var heard := _listen(course.creature)
	course.creature.attack()
	course.run(0.5, Vector3.ZERO, 0.0, 60)
	course.creature.take_hit(80.0, true, FRONT)
	assert_eq(heard, [1, 0, 1])
	course.run(1.5, Vector3.ZERO, 0.0, 60)
	course.creature.attack()
	course.run(1.2, Vector3.ZERO, 0.0, 60)
	course.creature.take_hit(80.0, true, FRONT)
	assert_eq(heard, [2, 1, 1])
	course.free_creature()


func test_a_staggered_elite_builds_no_poise() -> void:
	var course := _course(HORSE)
	course.creature.take_hit(80.0, true, FRONT)
	assert_eq(course.creature.take_hit(80.0, true, FRONT), HitRules.Reaction.NONE)
	assert_eq(course.creature.poise, 0.0)
	var staggers := 0
	for i in 40:
		var answer := course.creature.take_hit(25.0, true, FRONT)
		staggers += int(answer == HitRules.Reaction.STAGGER)
		course.run(0.4, Vector3.ZERO, 0.0, 60)
	assert_true(staggers <= 8, "%d staggers in 16 s" % staggers)
	course.free_creature()


func test_reset_brings_a_dead_creature_back_as_new() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		var creature := course.creature
		var ended := [0]
		creature.death_finished.connect(func() -> void: ended[0] += 1)
		for life in 2:
			creature.take_hit(20.0, true, FRONT)
			creature.die()
			course.run(4.0, Vector3.ZERO, 0.0, 60)
			assert_eq(ended[0], life + 1)
			creature.reset()
			assert_false(creature.dead or creature.is_finished())
			assert_eq(creature.poise, 0.0)
			assert_eq(creature.rig.feet_down(), creature.data.legs.size())
			assert_true(creature.trunk.origin.length() < 0.03, "stands up straight")
		course.at = Vector3.ZERO
		assert_true(creature.attack())
		course.run(2.0, Vector3.FORWARD, 0.0, 60)
		assert_true(course.plants > 2, "walks again")
		course.free_creature()


func test_crab_legs_clear_the_hatch() -> void:
	# Middle of the hatch slab: half as wide as the wood, legs are 7 cm thick. In the
	# slam the hull swings out over its planted feet, and 8 cm here leaves 1 cm
	# between the wood and the knee beside it (#157).
	var least := {"guard and slam": 0.08, "walk": 0.03}
	for act: String in least:
		var course := _course(CRAB)
		var crab := course.creature
		var hatch := crab.skeleton.find_bone("Hatch")
		if act != "walk":
			crab.attack()
		var worst := 9.0
		for i in 110:
			course.run(1.0 / 60.0, Vector3(3.0 if act == "walk" else 0.0, 0, 0), 0.0, 60)
			var into := crab.skeleton.get_bone_pose(hatch).affine_inverse()
			for leg in 8:
				for part in 40:
					var k := part / 20
					var share := (part % 20) / 20.0
					var at := into * crab.leg_joint(leg, k).lerp(crab.leg_joint(leg, k + 1), share)
					var out := (at - Vector3(0.0, 0.76, 0.0)).abs() - Vector3(0.6, 0.08, 0.6)
					worst = minf(worst, out.max(Vector3.ZERO).length())
		assert_true(worst > least[act], "%s: leg %.1f cm from the hatch" % [act, worst * 100.0])
		course.free_creature()


func test_crab_corpse_folds_its_legs() -> void:
	# Elbowed out beside the hull, tip tucked back in: not a stump under it.
	var course := _course(CRAB)
	course.creature.die()
	course.run(3.0, Vector3.ZERO, 0.0, 60)
	for leg in 8:
		var hip := course.creature.leg_joint(leg, 0)
		var ankle := course.creature.leg_joint(leg, 2)
		var foot := course.creature.drawn_foot(leg)
		assert_true(ankle.y > -0.01 and foot.y > -0.01, "above ground")
		assert_true(absf(ankle.x) > absf(hip.x) + 0.2, "lower leg shows beside the hull")
		assert_true(absf(foot.x) < absf(ankle.x) - 0.1, "tip folds in")
	course.free_creature()
