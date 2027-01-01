extends "res://tests/test_case.gd"
## The crab and the water-horse as mobs to fight (#157), against the real hero.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce_mob.tscn"

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(path: String, at: Vector3, hz := 120) -> CreatureMob:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	return stage.spawn(path, at) as CreatureMob


func _until(state: ChaserBrain.State, mob: CreatureMob, limit := 5.0) -> bool:
	for i in ceili(limit * stage.hz):
		if mob.brain.state == state:
			return true
		await stage.ticks(1)
	return false


func test_it_comes_over_warns_and_hits_on_the_contact_tick() -> void:
	for path: String in [CRAB, HORSE]:
		for hz in TICK_RATES:
			var mob: CreatureMob = await _open(path, Vector3(4, 0, 0), hz)
			var label := "%s %d Hz" % [path.get_file(), hz]
			var seen: bool = await _until(ChaserBrain.State.WINDUP, mob)
			assert_true(seen, label + ": attacks")
			assert_true(mob._ring.visible, label + ": ring from the first tick")
			var facing := mob.rotation.y
			var life := stage.player.health.life
			var blow := mob.creature.contact_time()
			# It may glide to its place first (spec 0007, "Weight").
			var glides := roundi(0.12 * hz)
			await stage.ticks(glides)
			var at := mob.global_position
			await stage.ticks(PlayerDodge.tick_of(blow, hz) - 3 - glides)
			assert_eq(stage.player.health.life, life, label + ": no early hit")
			assert_almost_eq(mob.global_position, at, 0.01, label + ": stands to strike")
			assert_almost_eq(mob.rotation.y, facing, 0.001, label + ": and keeps its facing")
			await stage.ticks(5)
			assert_almost_eq(life - stage.player.health.life, mob.attack_damage, 0.6, label)
			assert_false(mob._ring.visible, label + ": ring gone")


func test_stepping_out_of_the_ring_saves_the_hero() -> void:
	var mob: CreatureMob = await _open(CRAB, Vector3(2.5, 0, 0))
	await _until(ChaserBrain.State.WINDUP, mob)
	var life := stage.player.health.life
	stage.player.global_position = Vector3(-6, 0, 0)
	await stage.seconds(mob.creature.contact_time() + 0.1)
	assert_eq(stage.player.health.life, life)


func test_a_wall_between_them_stops_the_blow() -> void:
	for path: String in [CRAB, HORSE]:
		for hz in TICK_RATES:
			var mob: CreatureMob = await _open(path, Vector3(4, 0, 0), hz)
			await _until(ChaserBrain.State.WINDUP, mob)
			var life := stage.player.health.life
			var wall := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			(shape.shape as BoxShape3D).size = Vector3(0.1, 3.0, 6.0)
			wall.add_child(shape)
			var hero := stage.player.global_position
			wall.position = hero.lerp(mob.global_position, 0.4) + Vector3.UP * 1.5
			wall.rotation.y = Player.facing_yaw(mob.global_position - hero) + PI / 2
			stage.add_child(wall)
			await stage.seconds(mob.creature.contact_time() + 0.1)
			assert_eq(stage.player.health.life, life, "%s %d Hz" % [path.get_file(), hz])


func test_crab_shrugs_off_hits_and_elite_staggers() -> void:
	var crab: CreatureMob = await _open(CRAB, Vector3(2.5, 0, 0))
	await _until(ChaserBrain.State.WINDUP, crab)
	crab.take_hit(18.0, Vector3.ZERO, true)
	assert_eq(crab.brain.state, ChaserBrain.State.WINDUP, "a bruiser finishes its blow")
	var horse: CreatureMob = await _open(HORSE, Vector3(2.5, 0, 0))
	await _until(ChaserBrain.State.WINDUP, horse)
	horse.take_hit(horse.health.max_life * 0.3, Vector3.ZERO, true)
	assert_true(horse.creature.is_staggered(), "a quarter of its life staggers an elite")
	assert_false(horse._ring.visible, "the warning goes with the attack")
	var life := stage.player.health.life
	await stage.seconds(horse.creature.contact_time())
	assert_eq(stage.player.health.life, life, "and no blow lands")


func test_death_lets_the_hero_walk_through_and_clears_the_body() -> void:
	var mob: CreatureMob = await _open(CRAB, Vector3(5, 0, 0))
	mob.corpse_time = 0.2
	await stage.ticks(10)
	mob.take_hit(99999.0, Vector3.ZERO)
	assert_eq(mob.collision_layer, 0)
	assert_true(MeleeAim.living(tree).is_empty(), "nobody aims at a corpse")
	await stage.seconds(mob.creature.data.find_move(&"death").duration + 0.5)
	assert_false(is_instance_valid(mob), "gone")


func test_mobs_leave_a_dead_hero_alone() -> void:
	var mob: CreatureMob = await _open(CRAB, Vector3(5, 0, 0))
	await stage.ticks(10)
	stage.player.take_hit(99999.0, mob.global_position)
	await stage.ticks(3)
	assert_eq(mob.brain.state, ChaserBrain.State.IDLE)


func test_hero_can_kill_a_crab_with_swings_alone() -> void:
	var mob: CreatureMob = await _open(CRAB, Vector3(2.2, 0, 0))
	mob.health.life = 30.0
	stage.aim_at(mob.position)
	stage.mouse(true)
	for i in 3 * stage.hz:
		await stage.ticks(1)
		if not mob.health.is_alive():
			break
	assert_false(mob.health.is_alive())


func test_spawner_brings_the_next_one() -> void:
	await _open(CRAB, Vector3(30, 0, 0))
	var spawner := MobSpawner.new()
	spawner.mob_scene = load("res://scenes/world/mobs/melee_chaser.tscn")
	spawner.respawn_after = 0.1
	spawner.position = Vector3(20, 0, 5)
	stage.add_child(spawner)
	await stage.ticks(4)
	var first := spawner.mob
	assert_almost_eq(first.global_position, spawner.position, 0.2)
	first.queue_free()
	await stage.seconds(0.2)
	assert_true(is_instance_valid(spawner.mob), "a new one stands there")
