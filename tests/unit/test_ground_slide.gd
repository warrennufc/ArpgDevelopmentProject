extends "res://tests/test_case.gd"
## The hero runs past the corner of a prop he brushes; move_and_slide() alone now and
## then froze him there until he turned away. Mobs move the same way (#318).

const FREE_CLOCK := true
const KEYS: Array[StringName] = [&"move_up", &"move_right", &"move_down", &"move_left"]
const RADIUS := 0.4
const MOBS: Array[String] = [
	"res://scenes/world/mobs/melee_chaser.tscn", "res://scenes/world/mobs/shellback_crab_mob.tscn"
]
const BOX := Vector3(1.4, 1.0, 1.4)
## Metres past the corner at which a touching body froze.
const PAST := 0.0001

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(hz: int) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()


## Stands a box on the floor and returns where the hero touches its side, on his right
## as he looks along way, just past its far corner.
func _past_a_corner(way: Vector3, radius := RADIUS) -> Vector3:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = BOX
	body.add_child(shape)
	body.basis = Basis.looking_at(way)
	body.position = Vector3(20.0, BOX.y / 2.0, 0.0)
	stage.add_child(body)
	var side := body.position - body.basis.x * (BOX.x / 2.0 + radius)
	side.y = stage.player.global_position.y
	return side + way * (BOX.z / 2.0 + PAST)


func test_he_runs_on_past_a_corner_he_brushes() -> void:
	for hz: int in [60, 120]:
		for key in KEYS:
			await _open(hz)
			var hero := stage.player
			var start := hero.global_position
			Input.action_press(key)
			await stage.seconds(0.5)
			var corner := _past_a_corner((hero.global_position - start).normalized())
			await stage.ticks(2)
			hero.global_position = corner
			await stage.seconds(0.2)
			Input.action_release(key)
			var went := hero.global_position.distance_to(corner)
			assert_true(went > 1.0, "%s at %d Hz: %.2f m in 0.2 s" % [key, hz, went])


func test_no_height_or_heading_freezes_a_body_for_two_ticks() -> void:
	await _open(120)
	var hero := stage.player
	hero.set_physics_process(false)
	var ahead := Vector3(-1.0, 0.0, -1.0).normalized()
	var corner := _past_a_corner(ahead)
	await stage.ticks(2)
	var outward := ahead.cross(Vector3.UP) * -1.0
	var frozen := 0
	var starts := 0
	# A little into the box, touching it and a little clear of it: where a body rests
	# differs by that much from one machine to the next.
	for micrometres_out: int in [-200, 0, 50]:
		for micrometres_up in range(-900, 1300, 10):
			for degrees: float in [-30.0, -5.0, 0.0, 5.0, 30.0]:
				var way := ahead.rotated(Vector3.UP, deg_to_rad(degrees))
				var start := corner + outward * micrometres_out * 1e-6
				start += Vector3.UP * micrometres_up * 1e-6
				hero.global_position = start
				for i in 2:
					hero.velocity = way * hero.move_speed
					GroundSlide.move(hero)
				frozen += int(hero.global_position.distance_to(start) < 0.03)
				starts += 1
	assert_eq(frozen, 0, "of %d starts" % starts)


func test_a_mob_walks_on_past_a_corner_it_brushes() -> void:
	for hz: int in [60, 120]:
		for path in MOBS:
			await _open(hz)
			var frozen := 0
			var starts := 0
			var ahead := Vector3(-1.0, 0.0, -1.0).normalized()
			var mob := stage.spawn(path, Vector3(-20, 0, -20)) as CharacterBody3D
			var corner := _past_a_corner(ahead, mob.get(&"hit_radius"))
			stage.player.global_position = corner + ahead * 6.0
			await stage.seconds(0.2)
			# It has noticed him and runs at full speed before the first start.
			mob.global_position = corner - ahead * 2.0
			await stage.seconds(0.75)
			var ground := mob.global_position.y
			stage.hurry(8)
			for micrometres in range(-900, 1300, 40):
				mob.global_position = corner
				mob.global_position.y = ground + micrometres * 1e-6
				var start := mob.global_position
				await stage.ticks(3)
				frozen += int(mob.global_position.distance_to(start) < 0.02)
				starts += 1
			assert_eq(frozen, 0, "%s at %d Hz, of %d starts" % [path.get_file(), hz, starts])


func test_two_walls_hold_him_in_the_nook_between_them() -> void:
	await _open(120)
	var hero := stage.player
	hero.set_physics_process(false)
	var stood := _past_a_corner(Vector3.FORWARD) + Vector3.BACK * 0.5
	var across := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4.0, 1.0, 1.0)
	across.add_child(shape)
	across.position = Vector3(stood.x, 0.5, stood.z - RADIUS - 0.5)
	stage.add_child(across)
	hero.global_position = stood
	await stage.ticks(2)
	var furthest := 0.0
	for i in 120:
		hero.velocity = Vector3(1.0, 0.0, -1.0).normalized() * hero.move_speed
		await stage.ticks(1)
		GroundSlide.move(hero)
		furthest = maxf(furthest, hero.global_position.distance_to(stood))
	assert_true(furthest < 0.005, "moved %.4f m" % furthest)


func test_a_wall_still_stops_him_and_nothing_lifts_him() -> void:
	for hz: int in [60, 120]:
		await _open(hz)
		var hero := stage.player
		hero.set_physics_process(false)
		hero.global_position = _past_a_corner(Vector3.FORWARD) + Vector3.BACK * 0.5
		await stage.ticks(2)
		var stood := hero.global_position
		var highest := 0.0
		for i in hz:
			hero.velocity = Vector3.RIGHT * hero.move_speed
			await stage.ticks(1)
			GroundSlide.move(hero)
			highest = maxf(highest, hero.global_position.y - stood.y)
		assert_almost_eq(hero.global_position.x, stood.x, 0.005, "into the box")
		assert_true(highest < 0.002, "lifted %.4f m" % highest)


func test_only_a_push_nearly_straight_into_a_wall_counts_as_no_way() -> void:
	await _open(120)
	var hero := stage.player
	hero.set_physics_process(false)
	var stood := _past_a_corner(Vector3.FORWARD) + Vector3.BACK * 0.5
	hero.global_position = stood
	await stage.ticks(2)
	for degrees: float in [0.0, 10.0, 20.0, 45.0, 70.0]:
		var asked := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees)) * hero.move_speed
		hero.global_position = stood
		hero.velocity = asked
		hero.move_and_slide()
		var left := GroundSlide._way_left(hero, asked).length()
		var wanted := 0.0 if degrees < 15.0 else sin(deg_to_rad(degrees)) * hero.move_speed
		assert_almost_eq(left, wanted, 0.01, "%.0f degrees off straight in" % degrees)
