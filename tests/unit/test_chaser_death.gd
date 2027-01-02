extends "res://tests/test_case.gd"
## A killed chaser is thrown, lies still and crumbles, and never stands up again
## (spec 0008, rule 8). Real player scene, real ticks.

const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const RATES: Array[int] = [60, 120]

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_an_axe_kill_reads_as_a_death_at_once() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		var label := "%d Hz" % hz
		var at := chaser.global_position
		var head := _head(chaser)
		var tilt := _tilt(chaser)
		chaser.health.take_damage(chaser.health.life - 1.0)
		stage.player.attack.swing.contact.emit(Vector3.FORWARD)
		assert_eq(chaser.collision_layer, 0, label + ": it blocks nobody from now on")
		assert_false(chaser.has_meta(&"flash"), label + ": a kill doesn't flash")
		for i in roundi(2.05 * hz):
			await stage.ticks(1)
			var seconds := (i + 1.0) / hz
			assert_true(_tilt(chaser) >= tilt - 0.001, "%s: back up at %.2f s" % [label, seconds])
			tilt = _tilt(chaser)
			if absf(seconds - 0.25) < 0.5 / hz:
				assert_true(_head(chaser).distance_to(head) > 0.3, label + ": seen within 0.25 s")
			if seconds > 0.6 + 0.5 / hz:
				assert_true(_top(chaser) < 0.6, "%s: %.2f m high" % [label, _top(chaser)])
				assert_true(
					_bottom(chaser) > -0.02, "%s: %.3f m, in the ground" % [label, _bottom(chaser)]
				)
		var thrown := chaser.global_position - at
		assert_almost_eq(
			thrown.length(),
			_throw_share() * HitTable.weight(stage.player.attack.data.weight)["push_m"],
			0.02,
			label
		)
		assert_true(thrown.normalized().dot(Vector3.FORWARD) > 0.99, label + ": along the blow")


## After a blow it leans at him, so the shortest way to the ground behind it would
## lead through standing.
func test_killed_leaning_forward_it_does_not_straighten_up_first() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		chaser.figure.lunge()
		chaser.figure.pose(0.0, 0.0)
		var tilt := _tilt(chaser)
		assert_true(tilt > 0.4, "it leans")
		chaser.take_hit(INF, stage.player.global_position)
		for i in hz:
			await stage.ticks(1)
			assert_true(_tilt(chaser) >= tilt - 0.001, "%d Hz: tick %d" % [hz, i])
			tilt = _tilt(chaser)


func test_it_lies_for_the_tables_time_and_is_gone() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		chaser.take_hit(INF, Vector3.ZERO)
		var body := chaser.get_node(^"Figure/Body") as MeshInstance3D
		await stage.seconds(2.0)
		assert_eq(body.transparency, 0.0, "whole until it has lain for 1.5 s")
		await stage.seconds(0.4)
		assert_true(body.transparency > 0.4, "crumbling")
		await stage.seconds(0.3)
		assert_false(is_instance_valid(chaser), "gone after 2.6 s")


func test_only_the_killing_blow_throws_it() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		var at := chaser.global_position
		chaser.health.take_damage(INF)
		chaser.push_away(Vector3.ZERO, 1.0)
		await stage.seconds(0.2)
		chaser.push_away(Vector3.ZERO, 1.0, true)
		await stage.seconds(0.6)
		assert_almost_eq(chaser.global_position, at)
		assert_true(_top(chaser) < 0.6, "it drops where it stood")


func test_a_wall_stops_it_and_it_lies_beside_it() -> void:
	for hz in RATES:
		# Degrees between the blow and the wall's normal; each ends another way round.
		for degrees: float in [0.0, 20.0, 40.0, 50.0, 55.0, 70.0]:
			var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
			var turn := Basis(Vector3.UP, deg_to_rad(degrees))
			var wall := Transform3D(turn, Vector3(0, 1.5, -1.4) + turn * Vector3(0, 0, -1.5))
			_add_box(Vector3(12, 3, 1), wall)
			await _kill(chaser, chaser.global_position + Vector3.BACK, 1.0, 0.7)
			var deepest := INF
			for point in _points(chaser):
				deepest = minf(deepest, (wall.affine_inverse() * point).z - 0.5)
			var label := "%d Hz, %.0f degrees" % [hz, degrees]
			assert_true(deepest > -0.04, "%s: %.3f m from the wall" % [label, deepest])
			assert_true(_top(chaser) < 0.6, label + ": and still lies down")


func test_it_does_not_lie_through_a_low_block() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		# Beside its way, where only its head and shoulder would meet it.
		_add_box(Vector3(0.4, 0.5, 0.4), Transform3D(Basis(), Vector3(0.45, 0.25, -3.6)))
		await _kill(chaser, chaser.global_position + Vector3.BACK, 1.0, 0.7)
		var block := AABB(Vector3(0.25, 0, -3.8), Vector3(0.4, 0.5, 0.4)).grow(-0.04)
		for point in _points(chaser):
			assert_false(block.has_point(point), "%d Hz: %s in the block" % [hz, point])


func test_without_room_it_slumps_on_the_spot() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var side := Transform3D(Basis(), Vector3(0, 1, -1.4) + way * 1.0)
			_add_box(Vector3(0.8 if way.x else 3.0, 2, 0.8 if way.z else 3.0), side)
		await _kill(chaser, chaser.global_position + Vector3.BACK, 1.0, 0.7)
		var cell := AABB(Vector3(-0.6, -0.1, -2.0), Vector3(1.2, 0.7, 1.2)).grow(0.03)
		for point in _points(chaser):
			assert_true(cell.has_point(point), "%d Hz: %s out of its cell" % [hz, point])


func test_thrown_off_a_ledge_it_falls_and_lies_on_the_ground_below() -> void:
	for hz in RATES:
		for drop: float in [0.8, 3.0]:
			var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
			# Its edge is 0.8 m behind the chaser.
			_add_box(Vector3(8, drop, 8), Transform3D(Basis(), Vector3(0, drop * 0.5, 1.8)))
			chaser.global_position = Vector3(0, drop, -1.4)
			var fastest := 0.0
			await stage.ticks(3)
			chaser.take_hit(INF, chaser.global_position + Vector3.BACK)
			chaser.push_away(chaser.global_position + Vector3.BACK, 1.0)
			var was := chaser.global_position.y
			for i in roundi(1.3 * hz):
				await stage.ticks(1)
				fastest = maxf(fastest, (was - chaser.global_position.y) * hz)
				was = chaser.global_position.y
			var label := "%d Hz, %.1f m" % [hz, drop]
			assert_true(
				fastest < sqrt(2.0 * 9.8 * drop) + _hop_speed() + 1.0,
				"%s: %.1f m/s" % [label, fastest]
			)
			assert_almost_eq(_bottom(chaser), 0.0, 0.02, label)
			for point in _points(chaser):
				assert_true(
					point.z < -2.16 or point.y > drop, "%s: %s in the ledge" % [label, point]
				)


func test_other_mobs_do_not_stop_the_body() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		stage.spawn(CHASER, Vector3(0, 0, -2.3))
		await stage.ticks(2)
		var at := chaser.global_position
		await _kill(chaser, at + Vector3.BACK, 1.0, 0.7)
		assert_almost_eq(
			MeleeChaser.planar_distance(chaser.global_position, at), _throw_share(), 0.02
		)


func test_the_eyes_go_out_and_a_lit_flash_too() -> void:
	var chaser := await _face_one(120, Vector3(0, 0, -1.4))
	var body := chaser.get_node(^"Figure/Body") as MeshInstance3D
	var face := chaser.get_node(^"Figure/FacingMarker") as MeshInstance3D
	BodyFlash.on(chaser, 0.45, 0.06)
	assert_true(body.material_overlay != null, "it is lit")
	chaser.take_hit(INF, Vector3.ZERO)
	assert_true(body.material_overlay == null, "the death puts it out")
	var paint := face.get_active_material(0) as StandardMaterial3D
	assert_true(paint.albedo_color.v < 0.2, "on the killing blow")


## Whatever it was doing, the first tick of its death goes on from there.
func test_the_death_starts_from_the_pose_it_is_in() -> void:
	for hz in RATES:
		for lunges: bool in [true, false]:
			var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
			if lunges:
				chaser.figure.lunge()
			chaser.figure.pose(0.0, 0.0 if lunges else 0.8)
			var head := _head(chaser)
			var feet := chaser.figure.global_position
			await _kill(chaser, stage.player.global_position, 0.0, 1.0 / hz)
			var label := "%d Hz, %s" % [hz, "lunging" if lunges else "winding up"]
			assert_true(_head(chaser).distance_to(head) < 0.03, label + ": its head jumps")
			assert_true(chaser.figure.global_position.distance_to(feet) < 0.03, label + ": feet")


func test_it_lies_along_a_slope() -> void:
	for hz in RATES:
		for degrees: float in [25.0, -25.0]:
			var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
			var tilt := Basis(Vector3.RIGHT, deg_to_rad(degrees))
			var slope := Transform3D(tilt, Vector3(0, 3, -1.4) - tilt.y * 0.5)
			_add_box(Vector3(10, 1, 14), slope)
			chaser.global_position = Vector3(0, 3.05, -1.4)
			await stage.ticks(20)
			chaser.take_hit(INF, chaser.global_position + Vector3.BACK)
			chaser.push_away(chaser.global_position + Vector3.BACK, 1.0)
			await stage.seconds(0.7)
			var label := "%d Hz, %.0f degrees" % [hz, degrees]
			for share: float in [0.0, 0.5, 1.0]:
				var part: Vector3 = (
					chaser.figure.global_transform * Vector3(0, 0.4 + 0.9 * share, 0)
				)
				var over := (slope.affine_inverse() * part).y - 0.5
				assert_true(over > 0.05 and over < 0.45, "%s: %.2f m over it" % [label, over])


## It rises off the ground, comes down at once, and slides a little after it has landed.
func test_it_flies_in_an_arc_and_lands_in_dust() -> void:
	for hz in RATES:
		var chaser := await _face_one(hz, Vector3(0, 0, -1.4))
		var show := stage.player.get_node(^"Feedback") as HitFeedback
		chaser.health.take_damage(chaser.health.life - 1.0)
		stage.player.attack.swing.contact.emit(Vector3.FORWARD)
		await stage.ticks(1)
		var ground := chaser.global_position.y
		var highest := 0.0
		for i in roundi(0.38 * hz):
			await stage.ticks(1)
			highest = maxf(highest, chaser.global_position.y)
		var label := "%d Hz" % hz
		var rise := _throw_share() * HitTable.limit(&"throw_rise")
		assert_almost_eq(highest, rise, 0.04, label + ": as high as the table says")
		assert_true(ground < highest * 0.5, label + ": from the ground up")
		await stage.ticks(roundi(0.04 * hz))
		var lands_at := chaser.global_position
		assert_almost_eq(lands_at.y, 0.0, 0.02, label + ": down")
		var dust := HitTable.death(&"physical")["land_dust"] as float
		assert_eq(show.spray.started, int(dust), label + ": dust as it lands")
		var lies := chaser.lies_along()
		var drawn := chaser.figure.global_basis.y.normalized()
		assert_true(lies.dot(drawn) > 0.95, label + ": the dust is laid along the body")
		await stage.seconds(0.3)
		var slid := MeleeChaser.planar_distance(lands_at, chaser.global_position)
		assert_true(slid > 0.1 and slid < 0.5, "%s: slides %.2f m" % [label, slid])


## Rule 9: over half of all its life in one blow, counted in full, and it is gone at once.
func test_only_a_blow_of_over_half_its_life_bursts_it() -> void:
	for damage: float in [40.0, 41.0]:
		var chaser := await _face_one(60, Vector3(0, 0, -1.4))
		var show := stage.player.get_node(^"Feedback") as HitFeedback
		var bursts := damage > 40.0
		var landed := [0]
		chaser.body_landed.connect(func() -> void: landed[0] += 1)
		var burst := [0]
		chaser.burst_apart.connect(func(_at: Vector3) -> void: burst[0] += 1)
		chaser.health.take_damage(chaser.health.life - 1.0)
		assert_almost_eq(chaser.health.max_life, 80.0)
		var data := stage.player.attack.data.duplicate() as AttackData
		data.damage = damage
		stage.player.attack.data = data
		stage.player.attack.swing.contact.emit(Vector3.FORWARD)
		await stage.ticks(1)
		var heavy := HitTable.weight(&"heavy")
		var extra: float = HitTable.event(&"overkill" if bursts else &"kill")["particles"]
		assert_eq(show.spray.started, int(heavy["particles"] + heavy["dust"] + extra))
		await stage.seconds(0.15)
		assert_eq(chaser.figure.visible, not bursts, "%.0f damage" % damage)
		await stage.seconds(0.5)
		assert_eq(landed[0], 0 if bursts else 1, "nothing of a burst body lands")
		assert_eq(burst[0], 1 if bursts else 0, "it is heard to burst once")


func _throw_share() -> float:
	return HitTable.death(&"physical")["throw_share"]


## Metres a second at which the arc alone comes down.
func _hop_speed() -> float:
	return 4.0 * _throw_share() * HitTable.limit(&"throw_rise") / HitTable.limit(&"throw_seconds")


func _face_one(hz: int, at: Vector3) -> MeleeChaser:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	stage.aim_at(at)
	var chaser := stage.spawn(CHASER, at) as MeleeChaser
	await stage.ticks(1)
	return chaser


func _kill(chaser: MeleeChaser, from: Vector3, push: float, seconds: float) -> void:
	if push > 0.0:
		await stage.ticks(2)
	chaser.take_hit(INF, from)
	chaser.push_away(from, push)
	await stage.seconds(seconds)


func _add_box(size: Vector3, at: Transform3D) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.transform = at
	stage.add_child(body)


func _head(chaser: MeleeChaser) -> Vector3:
	return chaser.figure.global_transform * Vector3(0, 1.7, 0)


func _tilt(chaser: MeleeChaser) -> float:
	return (chaser.figure.global_basis * Vector3.UP).angle_to(Vector3.UP)


func _top(chaser: MeleeChaser) -> float:
	return _box(chaser).end.y


## The face may press into the ground; the body may not.
func _bottom(chaser: MeleeChaser) -> float:
	return _box(chaser, "Body").position.y


## The exact box round every drawn part, in the world.
func _box(chaser: MeleeChaser, parts := "*") -> AABB:
	var points := _points(chaser, parts)
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box


## Every corner of the drawn body, in the world.
func _points(chaser: MeleeChaser, parts := "Body") -> PackedVector3Array:
	var points := PackedVector3Array()
	for mesh: MeshInstance3D in chaser.figure.find_children(parts, "MeshInstance3D", true, false):
		points.append_array(mesh.global_transform * mesh.mesh.get_faces())
	return points
