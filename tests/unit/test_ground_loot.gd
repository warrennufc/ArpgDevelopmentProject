extends "res://tests/unit/loot_case.gd"
## What a kill pays, where it lands, how long it stays and how its label reads (spec 0010,
## rules 1 to 7, 15 and 16).

const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
## Side of one square of the test course's walking map, in metres.
const CELL := 0.5
## Kept clear round whatever stands in the way.
const CLEAR := 0.4
const HIGH := 3.0
## Each place of the course: where the hero stands, where the bodies drop, and the box that
## is in the way, as [middle, size]. A pool has no box that stands up: only no map.
const COURSE := {
	"wall": [Vector3(0, 0, 3), Vector3(0, 0, 0.8), Vector3(0, 1, 0), Vector3(14, 2, 0.3)],
	"pool": [Vector3(20, 0, 4), Vector3(20, 0, 1.6), Vector3(20, -0.5, 0), Vector3(4, 0.9, 3)],
	"crag": [Vector3(40, 0, 4), Vector3(40, 0, 1.6), Vector3(40, 0.5, 0), Vector3(3, 1, 3)],
	"ledge": [Vector3(60, HIGH, 3), Vector3(60, HIGH, 0.6), Vector3(60, 1.5, 4), Vector3(8, 3, 8)],
	"foot of it": [Vector3(60, HIGH, 2), Vector3(60, 0, -1), Vector3(60, 1.5, 4), Vector3(8, 3, 8)],
}


func _ready_for(mobs: int, rank: String) -> void:
	for i in mobs:
		die(Vector3(3, 0, 0), {"rank": rank, "level": 18})


func test_a_kill_pays_on_its_own_tick() -> void:
	await open()
	var before := sheet.xp
	var mob := stage.spawn(CHASER, Vector3(2, 0, 0)) as MeleeChaser
	mob.set_meta(&"rank", "rare")
	await stage.ticks(2)
	mob.take_hit(99999.0, Vector3.ZERO)
	assert_true(sheet.xp > before, "experience on the tick of the blow")
	var items := loot.drops.filter(func(drop: GroundDrop) -> bool: return drop.item != null)
	assert_true(items.size() in [1, 2], "a rare mob drops one or two, not %d" % items.size())
	var paid := sheet.xp
	await stage.seconds(0.5)
	assert_almost_eq(sheet.xp, paid, 0.001, "and only once")


func test_nothing_for_dummies_summoned_mobs_and_gulls() -> void:
	await open()
	var before := sheet.xp
	for kind: String in ["summoned", "neutral"]:
		for i in 50:
			die(Vector3(3, 0, 0), {kind: true, "rank": "boss"})
	var dummy := stage.spawn(DUMMY, Vector3(3, 0, 0)) as TrainingDummy
	await stage.ticks(2)
	for i in 50:
		dummy.take_hit(99999.0)
	assert_false(GroundLoot.pays(dummy))
	assert_eq(loot.drops.size(), 0)
	assert_eq(sheet.xp, before)


func test_a_mob_has_the_level_and_rank_it_carries() -> void:
	await open()
	loot.zone_level = 23
	sheet.level = 30
	sheet.xp = 0.0
	die(Vector3(3, 0, 0), {"rank": "rare"})
	# Spec 0010, How to test: a level 30 hero gets 56.9 for a level 23 rare.
	assert_almost_eq(sheet.xp, 56.9, 0.1)
	for drop in loot.drops:
		if drop.item:
			assert_eq(drop.item.item_level, 25, "two above a rare mob's own level")


func test_it_lands_a_third_of_a_second_later() -> void:
	for hz in TICK_RATES:
		await open(WASD, hz)
		var tick := Engine.get_physics_frames()
		_ready_for(1, "boss")
		assert_true(loot.drops.size() >= 3)
		var times: Array[int] = []
		for drop in loot.drops:
			drop.landed.connect(func() -> void: times.append(Engine.get_physics_frames() - tick))
		await stage.seconds(0.6)
		assert_true(times.size() >= 3, "%d Hz: all land" % hz)
		for time in times:
			assert_almost_eq(time / float(hz), 0.35, 1.01 / hz, "%d Hz" % hz)


func test_thirty_items_from_one_spot_lie_apart() -> void:
	await open()
	var at := Vector3(5, 0, 0)
	for i in 30:
		loot.drop_item(item(), at)
	send_off()
	var far := 0.0
	for i in 30:
		var spot := loot.drops[i].spot
		var out := MeleeChaser.planar_distance(spot, at)
		far = maxf(far, out)
		assert_true(out >= 0.79 and out <= 3.21, "%.2f m from the body" % out)
		for j in i:
			var gap := MeleeChaser.planar_distance(spot, loot.drops[j].spot)
			assert_true(gap >= 0.599, "%.2f m apart" % gap)
	assert_true(far > 1.7, "no thirty fit in the nearest 1.6 m")


func test_a_few_items_stay_close_to_the_body() -> void:
	await open()
	for i in 40:
		loot.drop_item(item(), Vector3(5, 0, 0))
		send_off()
		var spot := loot.drops[0].spot
		var out := MeleeChaser.planar_distance(spot, Vector3(5, 0, 0))
		assert_true(out >= 0.79 and out <= 1.61, "%.2f m" % out)
		loot.drops.pop_back().free()


func test_two_hundred_kills_land_where_he_walks() -> void:
	await open()
	_build_course()
	await _await_map()
	var map := stage.get_world_3d().navigation_map
	for place: String in COURSE:
		hero.global_position = COURSE[place][0]
		hero.reset_physics_interpolation()
		await stage.ticks(2)
		var body: Vector3 = COURSE[place][1]
		var spots := PackedVector3Array()
		for i in 40:
			loot.drop_item(item(), body)
			send_off()
			var spot := loot.drops[0].spot
			loot.drops.pop_back().free()
			spots.append(spot)
			var way := NavigationServer3D.map_get_path(map, hero.global_position, spot, true)
			var end := way[-1] if not way.is_empty() else Vector3.INF
			assert_almost_eq(end, spot, 0.15, "%s: he can walk to it" % place)
			assert_almost_eq(spot.y, hero.global_position.y, 0.1, "%s: on his floor" % place)
		for i in [0, 20, 39]:
			await _walk_to(spots[i], map, place)


## He really goes there, along the way the map gives.
func _walk_to(spot: Vector3, map: RID, place: String) -> void:
	hero.control_scheme = CLICK
	hero.global_position = COURSE[place][0]
	hero.reset_physics_interpolation()
	for corner in NavigationServer3D.map_get_path(map, hero.global_position, spot, true):
		hero.set_move_target(corner)
		for i in 400:
			if not hero.has_move_target():
				break
			await stage.ticks(1)
	var left := MeleeChaser.planar_distance(hero.global_position, spot)
	assert_true(left < 0.3, "%s: %.2f m short of it" % [place, left])


func _build_course() -> void:
	var mesh := NavigationMesh.new()
	var points := PackedVector3Array()
	var known := {}
	for place: String in COURSE:
		var box: Array = COURSE[place]
		var ledge: bool = box[0].y > 0.0
		if place == "foot of it":
			continue
		if place != "pool":
			_add_box(box[2], box[3])
		for x in range(-16, 16):
			for z in range(-12, 16):
				var at := Vector3(box[2].x + (x + 0.5) * CELL, 0, (z + 0.5) * CELL)
				var off: Vector3 = (at - box[2]).abs() - box[3] / 2.0
				var beside := maxf(off.x, off.z)
				if ledge and beside < -CLEAR:
					at.y = HIGH
				elif beside < CLEAR:
					continue
				var corners := PackedInt32Array()
				for way: Vector2 in [
					Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)
				]:
					var point := at + Vector3(way.x, 0, way.y) * CELL / 2.0
					if not known.has(point):
						known[point] = points.size()
						points.append(point)
					corners.append(known[point])
				mesh.add_polygon(corners)
	mesh.vertices = points
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	stage.add_child(region)


func _add_box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.position = at
	body.add_child(shape)
	stage.add_child(body)


func _await_map() -> void:
	var map := stage.get_world_3d().navigation_map
	for i in 240:
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			var at := NavigationServer3D.map_get_closest_point(map, Vector3(60, HIGH, 3))
			if at.distance_to(Vector3(60, HIGH, 3)) < 0.5:
				return
	fail("the walking map never came")


func test_what_lies_there_stays_through_his_death() -> void:
	await open()
	var drop := lay(item(RARE), Vector3(6, 0, 0))
	hero.vitals.respawn_delay = 0.2
	hero.take_hit(99999.0, Vector3(9, 0, 0))
	await stage.seconds(0.5)
	assert_false(hero.vitals.is_down())
	assert_true(drop in loot.drops)


func test_a_kill_he_does_not_live_to_see_still_pays() -> void:
	await open()
	hero.global_position = Vector3(8, 0, 0)
	await stage.ticks(2)
	hero.take_hit(99999.0, Vector3(9, 0, 0))
	sheet.xp = sheet.xp_to_next() - 1.0
	var level := sheet.level
	die(Vector3(9, 0, 0), {"rank": "rare"})
	await stage.seconds(0.5)
	assert_true(sheet.level > level, "the experience comes")
	assert_true(hero.vitals.is_down(), "and doesn't wake him")
	assert_true(loot.drops.size() >= 1, "the item too")


func test_dead_he_is_thought_to_stand_where_he_will_rise() -> void:
	await open()
	_build_course()
	await _await_map()
	# He has the ledge for his start, and dies below it.
	hero.vitals.respawn_point = COURSE["ledge"][0]
	hero.global_position = Vector3(60, 0, -3)
	await stage.ticks(2)
	hero.take_hit(99999.0, Vector3(60, 0, -5))
	var drop := loot.drop_item(item(), COURSE["ledge"][1])
	send_off()
	assert_almost_eq(drop.spot.y, HIGH, 0.1, "up there, where he will stand")


func test_the_test_floor_keeps_the_newest_sixty() -> void:
	await open()
	loot.is_test_floor = true
	var kinds: Array[GearItem.Rarity] = [UNIQUE, COMMON, MAGIC, RARE, COMMON]
	var first: Array[GroundDrop] = []
	for i in 60:
		first.append(loot.drop_item(item(kinds[i % 5]), Vector3(5, 0, 0)))
	assert_eq(loot.drops.size(), 60)
	loot.drop_item(item(MAGIC), Vector3(5, 0, 0))
	send_off()
	assert_eq(loot.drops.size(), 60)
	assert_false(first[1] in loot.drops, "the oldest common goes first")
	for i in 60:
		loot.drop_item(item(RARE), Vector3(5, 0, 0))
	send_off()
	assert_eq(loot.drops.size(), 60)
	for i in 60:
		var stays: bool = first[i] in loot.drops
		assert_eq(stays, kinds[i % 5] == UNIQUE, "number %d" % i)


func test_labels_never_overlap() -> void:
	await open()
	var at := Vector3(5, 0, 0)
	look_toward(Vector3(5, 0, 0))
	for i in 10:
		lay(item(RARE, &"two_hand_axe_b2"), at)
	loot.labels.lay_out(0.01)
	var plates: Array = loot.labels.plates.values()
	assert_eq(plates.size(), 10)
	for i in 10:
		for j in i:
			assert_false(plates[i].intersects(plates[j]), "%d and %d" % [i, j])
			assert_true(plates[i].position.y < plates[j].position.y, "the newer one is above")
	# One is taken: the rest sink, and never through each other.
	loot._take(loot.drops[0])
	for step in 30:
		loot.labels.lay_out(0.016)
		plates = loot.labels.plates.values()
		for i in plates.size():
			for j in i:
				assert_false(plates[i].intersects(plates[j]), "sinking %d and %d" % [i, j])


func test_a_label_comes_when_the_item_lands() -> void:
	await open()
	look_toward(Vector3(5, 0, 0))
	var drop := loot.drop_item(item(), Vector3(5, 0, 0))
	await stage.seconds(0.3)
	loot.labels.lay_out(0.01)
	assert_false(loot.labels.plates.has(drop), "still in the air")
	await stage.seconds(0.1)
	loot.labels.lay_out(0.01)
	assert_true(loot.labels.plates.has(drop))
	assert_true(loot.labels._letters == 16)


func test_the_fight_comes_before_the_label() -> void:
	await open()
	look_toward(Vector3(5, 0, 0))
	var drop := lay(item(), Vector3(5, 0, 0))
	loot.labels.lay_out(1.0)
	loot.labels.lay_out(1.0)
	assert_almost_eq(loot.labels.alpha_of(drop), 1.0, 0.001)
	assert_eq(_ring_strokes(), 0)
	var mob := stand(Vector3(0, 0, 9))
	await stage.ticks(2)
	mob._ring.warn(mob.global_position, Vector3(4.6, 0, 0), 1.4, 0.55, AttackRing.Style.NORMAL)
	loot.labels.lay_out(0.001)
	assert_almost_eq(loot.labels.alpha_of(drop), 0.35, 0.001, "on that very frame")
	assert_eq(_ring_strokes(), 1, "its line is drawn over the label")
	assert_true(loot.labels._rings.get_index() > loot.labels._sheet.get_index(), "on top")
	mob._ring.hide()
	loot.labels.lay_out(1.0)
	assert_almost_eq(loot.labels.alpha_of(drop), 1.0, 0.001, "clear again")
	assert_eq(_ring_strokes(), 0)
	mob.global_position = Vector3(5, 0, 0)
	mob.reset_physics_interpolation()
	loot.labels.lay_out(0.001)
	assert_almost_eq(loot.labels.alpha_of(drop), 0.35, 0.001, "an enemy stands in it")


func _ring_strokes() -> int:
	var shown := 0
	for stroke: Control in loot.labels._rings.get_children():
		shown += int(stroke.visible)
	return shown


func test_the_floor_hides_what_is_too_poor() -> void:
	await open()
	sheet.level = 25
	look_toward(Vector3(5, 0, 0))
	var poor := lay(item(COMMON, &"plate_head_b1", 5), Vector3(5, 0, 0))
	var fair := lay(item(COMMON, &"plate_head_b2", 15), Vector3(6, 0, 2))
	var magic := lay(item(MAGIC, &"plate_head_b1", 5), Vector3(7, 0, 4))
	loot.labels.lay_out(0.01)
	loot._process(0.0)
	assert_eq(loot.labels.plates.keys(), [fair, magic])
	assert_false(poor.visible)
	hold_key(KEY_ALT)
	loot.labels.lay_out(0.01)
	loot._process(0.0)
	assert_eq(loot.labels.plates.size(), 3, "Alt shows it")
	assert_true(poor.visible)
	_key(KEY_ALT, false)
	loot.hides_poor = false
	assert_false(loot.is_hidden(poor), "the setting turns it off")


func test_only_other_classes_weapons_are_hollow() -> void:
	await open()
	assert_true(loot.is_for_others(item(RARE, &"bow_b2")))
	assert_false(loot.is_for_others(item(RARE, &"two_hand_axe_b2")))
	assert_false(loot.is_for_others(item(RARE, &"leather_head_b2")), "he can wear it")


func test_rare_and_unique_raise_a_beam() -> void:
	await open()
	var drops: Array[GroundDrop] = []
	for rarity: GearItem.Rarity in [COMMON, MAGIC, RARE, UNIQUE]:
		drops.append(loot.drop_item(item(rarity), Vector3(5, 0, 0)))
	await stage.seconds(0.4)
	var heights := drops.map(
		func(drop: GroundDrop) -> float:
			return (drop._beam.mesh as QuadMesh).size.y if drop._beam else 0.0
	)
	assert_eq(heights, [0.0, 0.0, 1.5, 6.0])


func test_a_level_flares_once() -> void:
	await open()
	sheet.level = 1
	sheet.xp = 0.0
	hero.health.take_damage(hero.health.max_life / 2.0)
	var life := hero.health.life
	var most := hero.health.max_life
	die(Vector3(5, 0, 0), {"rank": "boss", "level": 60, "role": "boss"})
	assert_true(sheet.level > 2, "several levels at once")
	var flares := hero.get_children().filter(func(node: Node) -> bool: return node is LevelFlare)
	assert_eq(flares.size(), 1)
	assert_true(hero.health.max_life > most, "the maximum rises")
	var rise := hero.health.max_life - most
	assert_almost_eq(hero.health.life - life, rise, 0.01, "and his life by just as much")
	await tree.create_timer(0.7).timeout
	await tree.process_frame
	assert_false(is_instance_valid(flares[0]), "gone after 0.6 s")
