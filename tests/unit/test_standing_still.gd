extends "res://tests/test_case.gd"
## Standing still and holding attack must be punished: a normal mob's wind-up
## holds its ground (PROPOSED for spec 0002, PR 42). Real player, real ticks.

const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const FIGHT_SECONDS := 30.0
## Share of the hits an idle hero takes that a swinging one must still take.
const LEAST_SHARE := 0.75

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_holding_attack_does_not_keep_one_chaser_off() -> void:
	for hz: int in [60, 120]:
		await _check_fight(hz, 1)


func test_holding_attack_does_not_keep_three_chasers_off() -> void:
	for hz: int in [60, 120]:
		await _check_fight(hz, 3)


func test_a_hit_in_the_windup_shows_but_neither_stops_nor_moves_it() -> void:
	for hz: int in [60, 120]:
		var chaser := await _face_one_chaser(hz)
		var label := "%d Hz" % hz
		await stage.seconds(0.2)
		assert_eq(chaser.brain.state, ChaserBrain.State.WINDUP, label)
		var at := chaser.global_position
		var full := chaser.health.life
		var share := chaser.brain.windup_share()
		var lean := _trunk(chaser)
		stage.player.attack.swing.contact.emit(Vector3.FORWARD)
		await stage.ticks(1)
		assert_almost_eq(
			full - chaser.health.life, stage.player.attack.data.damage, 0.001, label + ": it hurts"
		)
		assert_true(chaser.has_meta(&"flash"), label + ": it flashes")
		assert_true(_trunk(chaser).angle_to(lean) > 0.2, label + ": it rocks at once")
		assert_true(chaser.brain.windup_share() > share, label + ": the wind-up goes on")
		chaser.push_away(stage.player.global_position, 1.0)
		await stage.seconds(0.2)
		assert_almost_eq(chaser.global_position, at)
		assert_eq(stage.player.health.life, stage.player.health.max_life, label)
		await stage.seconds(0.3)
		assert_true(
			stage.player.health.life < stage.player.health.max_life, label + ": its blow lands"
		)


func test_outside_a_windup_the_axe_pushes_as_far_as_its_data_says() -> void:
	for hz: int in [60, 120]:
		var chaser := await _face_one_chaser(hz)
		await stage.seconds(0.7)
		assert_eq(chaser.brain.state, ChaserBrain.State.RECOVER, "%d Hz" % hz)
		var from := chaser.global_position
		stage.player.attack.swing.contact.emit(Vector3.FORWARD)
		await stage.seconds(0.06)
		var halfway := MeleeChaser.planar_distance(from, chaser.global_position)
		assert_true(halfway > 0.7, "%d Hz: fast first, then easing out" % hz)
		await stage.seconds(0.09)
		assert_eq(chaser.brain.state, ChaserBrain.State.FLINCH, "%d Hz" % hz)
		var pushed := MeleeChaser.planar_distance(from, chaser.global_position)
		assert_almost_eq(
			pushed, HitTable.weight(stage.player.attack.data.weight)["push_m"], 0.01, "%d Hz" % hz
		)


func test_a_push_stops_at_a_wall_and_never_moves_the_dead() -> void:
	var chaser := await _face_one_chaser(120)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4, 3, 0.2)
	wall.add_child(shape)
	wall.position = Vector3(0, 1.5, chaser.global_position.z - 0.8)
	stage.add_child(wall)
	await stage.seconds(0.7)
	stage.player.attack.swing.contact.emit(Vector3.FORWARD)
	await stage.seconds(0.15)
	var gap := chaser.global_position.z - wall.position.z
	assert_true(gap > 0.45 and gap < 0.7, "against the wall, not through it: %.2f" % gap)
	chaser.take_hit(INF, Vector3.ZERO)
	var at := chaser.global_position
	chaser.push_away(Vector3(-2, 0, at.z), 1.0)
	await stage.seconds(0.15)
	assert_almost_eq(chaser.global_position, at, 0.01)


## A chaser in reach of the hero, whose wind-up began on the last tick.
## The way its chest points up.
func _trunk(chaser: MeleeChaser) -> Vector3:
	var skeleton: Skeleton3D = chaser.figure.find_children("*", "Skeleton3D", true, false)[0]
	return skeleton.get_bone_global_pose(skeleton.find_bone("UpperChest")).basis.y


func _face_one_chaser(hz: int) -> MeleeChaser:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	stage.aim_at(Vector3(0, 0, -3))
	await stage.settle()
	var chaser := stage.spawn(CHASER, Vector3(0, 0, -1.5)) as MeleeChaser
	for i in hz:
		if chaser.brain.state == ChaserBrain.State.WINDUP:
			break
		await stage.ticks(1)
	assert_eq(chaser.brain.state, ChaserBrain.State.WINDUP, "it winds up when in reach")
	return chaser


func _check_fight(hz: int, count: int) -> void:
	var idle := await _fight(hz, count, false)
	var swinging := await _fight(hz, count, true)
	print("  %d Hz, %d chaser(s): idle %s, holding attack %s" % [hz, count, idle, swinging])
	for i in count:
		var label := "%d Hz, chaser %d of %d" % [hz, i + 1, count]
		assert_true(idle[i] > 15, label + ": lands blows on an idle hero")
		assert_true(
			swinging[i] >= idle[i] * LEAST_SHARE,
			"%s: %d blows on a swinging hero, %d on an idle one" % [label, swinging[i], idle[i]]
		)


## Blows each chaser lands in one fight where nobody can die.
func _fight(hz: int, count: int, swings: bool) -> Array[int]:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	stage.aim_at(Vector3(0, 0, -3))
	await stage.settle()
	_make_endless(stage.player.health)
	var chasers: Array[MeleeChaser] = []
	for i in count:
		var side := (i - (count - 1) * 0.5) * 0.55
		var at := Vector3(0, 0, -3.0 - 0.3 * i).rotated(Vector3.UP, side)
		var chaser := stage.spawn(CHASER, at) as MeleeChaser
		_make_endless(chaser.health)
		chasers.append(chaser)
	var landed: Array[int] = []
	landed.resize(count)
	# Two chasers never stand in the same place, so the place names the striker.
	stage.player.vitals.hurt.connect(
		func(_amount: float, from: Vector3) -> void:
			for i in count:
				if chasers[i].global_position.is_equal_approx(from):
					landed[i] += 1
	)
	if swings:
		Input.action_press(&"attack_primary")
	stage.hurry(16)
	await stage.seconds(FIGHT_SECONDS)
	return landed


func _make_endless(health: Health) -> void:
	health.base_life = 1000000.0
	health.stamina = 0
	health.restore_full()
