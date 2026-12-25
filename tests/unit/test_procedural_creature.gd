extends "res://tests/test_case.gd"
## Keyed moves on the two creatures: attacks, hit rules, deaths.

const Course := preload("res://tests/support/creature_course.gd")
const CRAB := "res://scenes/world/mobs/shellback_crab.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce.tscn"
const LIFE := 100.0

var _hits: Array = []


func _course(scene: String) -> Course:
	var course := Course.new()
	course.setup(tree, scene)
	course.run(0.3, Vector3.ZERO, 0.0, 60)
	_hits = []
	course.creature.contact.connect(
		func(move: StringName, at: Vector3) -> void: _hits.append([move, at])
	)
	return course


## All bone poses, to see whether a body moved.
func _pose(creature: ProceduralCreature) -> PackedVector3Array:
	var pose := PackedVector3Array()
	for i in creature.skeleton.get_bone_count():
		var place := creature.frame * creature.skeleton.get_bone_pose(i)
		pose.append(place.origin)
		pose.append(place.origin + place.basis.y)
	return pose


func _moved(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var furthest := 0.0
	for i in a.size():
		furthest = maxf(furthest, a[i].distance_to(b[i]))
	return furthest


func test_heavy_attacks_wind_up_long_enough_to_dodge() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		assert_true(course.creature.contact_time() >= 0.8)
		var move := course.creature.data.find_move(&"attack")
		assert_true(move.strike_radius > 0.0, "has a ground telegraph")
		course.free_creature()


func test_blow_lands_once_on_its_contact_time() -> void:
	for scene: String in [CRAB, HORSE]:
		for rate: int in [60, 120]:
			var course := _course(scene)
			var wait := course.creature.contact_time()
			assert_true(course.creature.attack())
			var frames := 0
			while _hits.is_empty() and frames < 400:
				course.run(1.0 / rate, Vector3.ZERO, 0.0, rate)
				frames += 1
			assert_almost_eq(float(frames) / rate, wait, 1.01 / rate, "%d Hz" % rate)
			assert_eq(_hits[0][0], &"attack")
			course.run(2.0, Vector3.ZERO, 0.0, rate)
			assert_eq(_hits.size(), 1)
			assert_false(course.creature.main_move.is_playing(), "attack ends")
			course.free_creature()


func test_every_move_shows_on_its_first_frame() -> void:
	var acts := {
		"attack": func(c: ProceduralCreature) -> void: c.attack(),
		"heavy":
		func(c: ProceduralCreature) -> void: c.take_hit(80.0, LIFE, true, Vector3(0, 0, -3)),
		"die": func(c: ProceduralCreature) -> void: c.die(),
	}
	for scene: String in [CRAB, HORSE]:
		for act: String in acts:
			var course := _course(scene)
			var before := _pose(course.creature)
			(acts[act] as Callable).call(course.creature)
			course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
			var moved := _moved(before, _pose(course.creature))
			assert_true(moved > 0.008, "%s %s moved %.4f m" % [scene.get_file(), act, moved])
			course.free_creature()


func test_hits_peak_fast() -> void:
	# The furthest the body is knocked comes 3 to 10 frames after the blow.
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		var middle := Vector3(0.0, 1.0, 0.0)
		var rest := course.creature.trunk * middle
		course.creature.take_hit(80.0, LIFE, true, Vector3(0, 0, -3))
		var peak := 0
		var furthest := 0.0
		for i in 40:
			course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
			var knocked := (course.creature.trunk * middle).z - rest.z
			if knocked > furthest:
				furthest = knocked
				peak = i + 1
		assert_true(furthest > 0.1, "knocked away from the blow")
		assert_true(peak >= 3 and peak <= 10, "peak on frame %d" % peak)
		course.free_creature()


func test_planted_feet_hold_through_attack_and_hit() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		course.creature.attack()
		course.run(1.0, Vector3.ZERO, 0.0, 120)
		course.creature.take_hit(80.0, LIFE, true, Vector3(-3, 0, 0))
		course.run(2.0, Vector3.ZERO, 0.0, 120)
		assert_true(course.worst_slide < 0.001, "slid %.2f mm" % (course.worst_slide * 1000.0))
		assert_eq(course.bend_flips, 0)
		course.free_creature()


func test_horse_strikes_with_both_forefeet_at_contact() -> void:
	var course := _course(HORSE)
	var landed := []
	course.creature.foot.connect(
		func(leg: int, _at: Vector3) -> void: landed.append([leg, course.creature.main_move.time])
	)
	course.creature.attack()
	course.run(0.8, Vector3.ZERO, 0.0, 120)
	assert_eq(landed.size(), 0, "forefeet are up")
	assert_true(course.creature.rig.feet[0].y > 0.5, "well up")
	assert_eq(course.creature.rig.states[2], LegRig.State.DOWN, "hind foot carries it")
	course.run(0.25, Vector3.ZERO, 0.0, 120)
	assert_eq(landed.size(), 2)
	for step: Array in landed:
		assert_almost_eq(step[1], course.creature.contact_time(), 0.02)
	course.free_creature()


func test_crab_shrugs_off_light_hits() -> void:
	var course := _course(CRAB)
	var before := course.creature.trunk
	var answer := course.creature.take_hit(5.0, LIFE, false, Vector3(0, 0, -3))
	assert_eq(answer, HitRules.Reaction.CLICK)
	course.run(3.0 / 60.0, Vector3.ZERO, 0.0, 60)
	assert_true(course.creature.trunk.origin.distance_to(before.origin) < 0.005, "body firm")
	assert_true(course.creature.hit_move.is_playing(), "the hatch rattles")
	course.free_creature()


func test_heavy_hit_rocks_the_crab_but_not_its_attack() -> void:
	var course := _course(CRAB)
	course.creature.attack()
	course.run(0.5, Vector3.ZERO, 0.0, 60)
	assert_eq(
		course.creature.take_hit(5.0, LIFE, true, Vector3(0, 0, -3)), HitRules.Reaction.FLINCH
	)
	course.run(0.5, Vector3.ZERO, 0.0, 60)
	assert_eq(_hits.size(), 1, "the slam still lands")
	course.free_creature()


func test_elite_staggers_only_at_its_threshold() -> void:
	var course := _course(HORSE)
	course.creature.attack()
	assert_eq(course.creature.take_hit(10.0, LIFE, true, Vector3.ZERO), HitRules.Reaction.NONE)
	assert_eq(course.creature.take_hit(10.0, LIFE, true, Vector3.ZERO), HitRules.Reaction.NONE)
	assert_eq(course.creature.take_hit(10.0, LIFE, false, Vector3.ZERO), HitRules.Reaction.STAGGER)
	assert_false(course.creature.attack(), "no attack while staggered")
	course.run(1.5, Vector3.ZERO, 0.0, 60)
	assert_eq(_hits.size(), 0, "the stagger broke its attack")
	assert_true(course.creature.attack(), "and it recovers")
	course.free_creature()


func test_elite_poise_recovers() -> void:
	var course := _course(HORSE)
	course.creature.take_hit(20.0, LIFE, true, Vector3.ZERO)
	course.run(5.0, Vector3.ZERO, 0.0, 60)
	assert_almost_eq(course.creature.poise, 0.1, 0.001, "2% of its life a second")
	assert_eq(course.creature.take_hit(14.0, LIFE, true, Vector3.ZERO), HitRules.Reaction.NONE)
	assert_eq(course.creature.take_hit(2.0, LIFE, true, Vector3.ZERO), HitRules.Reaction.STAGGER)
	course.free_creature()


## Hits needed to kill it, how often it staggers on the way, and the blow that did it first.
func _fight(life: float, damage: float) -> Array:
	var course := _course(HORSE)
	var left := life
	var blows := 0
	var staggers := 0
	var first := 0
	while left > 0.0:
		blows += 1
		left -= damage
		var answer := course.creature.take_hit(damage, life, false, Vector3(0, 0, -3))
		if answer == HitRules.Reaction.STAGGER:
			staggers += 1
			first = first if first else blows
		course.run(0.85, Vector3.ZERO, 0.0, 60)
	course.free_creature()
	return [blows, staggers, first]


func test_an_elite_staggers_as_often_at_every_level() -> void:
	# Life and damage both grow about thirty times over the game (spec #149).
	var early := _fight(400.0, 24.0)
	assert_eq(early[1], 2, "twice in a fight, %d blows" % early[0])
	assert_true(early[2] > 3, "never on the first blows")
	for growth: float in [5.0, 30.0]:
		assert_eq(_fight(400.0 * growth, 24.0 * growth), early, "%d times the numbers" % growth)


func test_hit_rules_per_role() -> void:
	var fodder := HitRules.reaction(HitRules.Role.FODDER, false, 1.0, 0.0)
	assert_eq(fodder, HitRules.Reaction.FLINCH, "small mobs flinch on every hit")
	assert_eq(HitRules.reaction(HitRules.Role.BRUISER, false, 999.0, 1.0), HitRules.Reaction.CLICK)
	assert_eq(HitRules.reaction(HitRules.Role.ELITE, true, 0.24, 0.25), HitRules.Reaction.NONE)


func test_reactions_never_touch_the_clock() -> void:
	var course := _course(CRAB)
	course.creature.take_hit(50.0, LIFE, true, Vector3.ZERO)
	assert_eq(Engine.time_scale, 1.0)
	var before := course.creature.hit_move.time
	course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
	assert_almost_eq(course.creature.hit_move.time - before, 1.0 / 60.0, 0.0001)
	course.free_creature()


func test_death_ends_still() -> void:
	for scene: String in [CRAB, HORSE]:
		var course := _course(scene)
		course.run_ahead(0.8, 2.5, 0.0, 60)
		var ended := [0]
		course.creature.death_finished.connect(func() -> void: ended[0] += 1)
		course.creature.die()
		assert_false(course.creature.attack(), "the dead don't attack")
		assert_eq(course.creature.take_hit(99.0, LIFE, true, Vector3.ZERO), HitRules.Reaction.NONE)
		var last := PackedVector3Array()
		var frames := 0
		while not course.creature.is_finished() and frames < 400:
			last = _pose(course.creature)
			course.run(1.0 / 60.0, Vector3.ZERO, 0.0, 60)
			frames += 1
		assert_eq(ended[0], 1, scene.get_file())
		var moved := _moved(last, _pose(course.creature))
		assert_true(moved < 0.002, "%s last frame moved %.4f m" % [scene.get_file(), moved])
		course.free_creature()


func test_crab_carcass_lies_on_the_ground() -> void:
	var course := _course(CRAB)
	course.creature.die()
	course.run(3.0, Vector3.ZERO, 0.0, 60)
	assert_true(course.creature.trunk.origin.y < -0.25, "shell is down")
	for foot in course.creature.rig.feet:
		assert_true(foot.y >= -0.001 and foot.y < 0.3)
		assert_true(foot.distance_to(course.at) < 1.1, "legs curled in")
	course.free_creature()
