extends "res://tests/test_case.gd"
## Edge cases for Health: ignored inputs, signals and regeneration in the tree.

var health: Health
var changes: Array[Vector2] = []


func before_each() -> void:
	health = Health.new()
	health.base_life = 50.0
	health.life_per_stamina = 5.0
	health.stamina = 10
	health.restore_full()
	changes = []
	health.life_changed.connect(
		func(current: float, maximum: float) -> void: changes.append(Vector2(current, maximum))
	)


func after_each() -> void:
	if is_instance_valid(health):
		health.free()


func test_zero_and_negative_damage_are_ignored() -> void:
	health.take_damage(0.0)
	health.take_damage(-25.0)
	assert_eq(health.life, 100.0, "negative damage must not heal")
	assert_eq(changes.size(), 0)


func test_heal_is_clamped_and_ignored_when_dead_or_negative() -> void:
	health.take_damage(20.0)
	health.heal(-5.0)
	assert_eq(health.life, 80.0, "negative heal must not hurt")
	health.heal(500.0)
	assert_eq(health.life, 100.0)
	health.take_damage(1000.0)
	health.heal(50.0)
	assert_eq(health.life, 0.0, "heal must not revive")


func test_life_changed_reports_current_and_maximum() -> void:
	health.take_damage(30.0)
	assert_eq(changes.size(), 1)
	assert_eq(changes[0], Vector2(70.0, 100.0))


func test_regen_at_full_life_emits_nothing() -> void:
	health.regenerate(5.0)
	assert_eq(changes.size(), 0, "no signal spam at full life")


func test_restore_full_revives_and_allows_death_again() -> void:
	var deaths := [0]
	health.died.connect(func() -> void: deaths[0] += 1)
	health.take_damage(1000.0)
	health.restore_full()
	assert_true(health.is_alive())
	assert_eq(health.life, 100.0)
	health.take_damage(1000.0)
	assert_eq(deaths[0], 2, "a respawned character can die again")


func test_exact_lethal_damage_kills() -> void:
	var deaths := [0]
	health.died.connect(func() -> void: deaths[0] += 1)
	health.take_damage(100.0)
	assert_false(health.is_alive())
	assert_eq(deaths[0], 1)


func test_regenerates_on_physics_ticks_inside_the_tree() -> void:
	health.life_regen_per_second = 60.0
	health.take_damage(50.0)
	var from := health.life
	tree.root.add_child(health)
	for i in 10:
		await tree.physics_frame
	# The signal comes before the tick's own work, so nine or ten ticks have run.
	var gained := health.life - from
	assert_true(gained >= 60.0 * 9 * tick_delta - 0.001, "gained only %.3f" % gained)
	assert_true(gained <= 60.0 * 10 * tick_delta + 0.001, "gained %.3f: not by ticks" % gained)
	assert_true(health.life <= health.max_life)
	health.queue_free()
	await tree.process_frame
