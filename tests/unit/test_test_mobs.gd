extends "res://tests/test_case.gd"

const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const PLAYER := "res://scenes/player/player.tscn"

var arena: Node3D


func before_each() -> void:
	arena = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	arena.add_child(floor_body)
	tree.root.add_child(arena)


func after_each() -> void:
	arena.free()


func _spawn(path: String, at: Vector3) -> Node3D:
	# security-ok: gd-dynamic-load callers pass res:// scene constants only
	var node: Node3D = load(path).instantiate()
	arena.add_child(node)
	node.global_position = at
	return node


func test_dummy_never_dies_and_resets_when_left_alone() -> void:
	var dummy := _spawn(DUMMY, Vector3.ZERO) as TrainingDummy
	dummy.reset_after = 0.2
	var hits := [0]
	dummy.hit_taken.connect(func(_a: float, _f: Vector3) -> void: hits[0] += 1)
	dummy.take_hit(50.0)
	dummy.take_hit(99999.0)
	assert_eq(hits[0], 2)
	assert_true(dummy.health.is_alive(), "the dummy must never die")
	assert_eq(dummy.health.life, 1.0)
	assert_true(dummy.current_dps() > 0.0)
	for i in ticks_for(1.0 / 3.0):  # well past reset_after (0.2 s)
		await tree.physics_frame
	assert_eq(dummy.health.life, dummy.health.max_life, "dummy resets after a quiet spell")
	assert_eq(dummy.meter.total, 0.0)


func test_chaser_walks_to_player_and_hits_them() -> void:
	var player := _spawn(PLAYER, Vector3(0, 0, 0)) as Player
	player.set_physics_process(false)
	var chaser := _spawn(CHASER, Vector3(6, 0, 0)) as MeleeChaser
	chaser.windup_time = 0.1
	chaser.brain.windup_time = 0.1
	var start_life := player.health.life
	for i in ticks_for(2.5):
		await tree.physics_frame
		if player.health.life < start_life:
			break
	assert_true(
		MeleeChaser.planar_distance(chaser.global_position, player.global_position) <= 1.7,
		"chaser should close to attack range"
	)
	assert_almost_eq(player.health.life, start_life - chaser.attack_damage, 0.5)


func test_chaser_flinches_is_knocked_back_and_dies_once() -> void:
	var chaser := _spawn(CHASER, Vector3.ZERO) as MeleeChaser
	chaser.corpse_time = 0.05
	var deaths := [0]
	chaser.died_at.connect(func(_w: Vector3) -> void: deaths[0] += 1)
	await tree.physics_frame
	chaser.take_hit(10.0, Vector3(-2, 0, 0))
	chaser.push_away(Vector3(-2, 0, 0), 0.5)
	assert_eq(chaser.brain.state, ChaserBrain.State.FLINCH)
	for i in ticks_for(1.0 / 6.0):
		await tree.physics_frame
	assert_true(chaser.global_position.x > 0.3, "knocked away from the attacker")
	chaser.take_hit(1000.0, Vector3.ZERO)
	chaser.take_hit(10.0, Vector3.ZERO)
	assert_eq(deaths[0], 1)
	assert_eq(chaser.brain.state, ChaserBrain.State.DEAD)
	assert_eq(chaser.collision_layer, 0, "corpses don't block")
	for i in ticks_for(1.0 / 6.0):  # well past corpse_time (0.05 s)
		await tree.physics_frame
	assert_false(is_instance_valid(chaser), "corpse is freed after corpse_time")


func test_knockback_points_away_from_source() -> void:
	var push := MeleeChaser.knockback_offset(Vector3(0, 5, 0), Vector3(0, 0, 3), 0.5)
	assert_almost_eq(push, Vector3(0, 0, 0.5))
	assert_eq(MeleeChaser.knockback_offset(Vector3.ONE, Vector3.ONE, 1.0), Vector3.ZERO)
