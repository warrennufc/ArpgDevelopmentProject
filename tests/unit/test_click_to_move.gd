extends "res://tests/test_case.gd"
## Click-to-move as a first-class scheme (M, 2026-12-21: both schemes built
## to full quality). Spec 0001 edge case #87: a click the hero can't reach
## walks it to the nearest reachable point.

const FloorScene := preload("res://scenes/world/test_floor.tscn")
const MAIN_SCENE := "res://scenes/main/main.tscn"
const PlayerScene := preload("res://scenes/player/player.tscn")


func _floor_in_tree() -> TestFloor:
	var arena: TestFloor = FloorScene.instantiate()
	tree.root.add_child(arena)
	return arena


## The navigation map syncs on a physics frame (and may still hold a region
## from a scene an earlier test freed): wait until this floor's area answers.
## Queries are only made after the map's first sync and only about regions
## still on the map, so waiting logs no engine errors.
func _await_navigation(arena: TestFloor) -> void:
	var area := arena.get_node("WalkArea") as WalkArea
	var map := area.get_world_3d().navigation_map
	for i in ticks_for(0.5):
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			var region := NavigationServer3D.map_get_closest_point_owner(map, Vector3.ZERO)
			if (
				Player.is_live_region(map, region)
				and NavigationServer3D.region_get_owner_id(region) == area.get_instance_id()
			):
				return
		await tree.physics_frame
	fail("the walk area never joined the navigation map")


func test_walk_areas_match_their_floors_minus_the_hero_radius() -> void:
	var arena := _floor_in_tree()
	var area := arena.get_node("WalkArea") as WalkArea
	assert_almost_eq(area.half_extent, arena.half_extent, 0.0001, "test floor walk area")
	var radius: float = (arena.get_node("Player/CollisionShape3D").shape as CapsuleShape3D).radius
	assert_almost_eq(area.edge_inset, radius, 0.0001, "inset keeps the capsule on the floor")
	arena.free()
	var main: Node = load(MAIN_SCENE).instantiate()
	var ground := main.get_node("Ground/CollisionShape3D").shape as BoxShape3D
	assert_almost_eq((main.get_node("WalkArea") as WalkArea).half_extent, ground.size.x / 2.0)
	main.free()


func test_click_off_the_floor_walks_to_the_nearest_edge_point() -> void:
	var arena := _floor_in_tree()
	var player := arena.get_node("Player") as Player
	await _await_navigation(arena)
	var edge := arena.half_extent - (arena.get_node("WalkArea") as WalkArea).edge_inset
	var cases := {
		Vector3(50, 0, 10): Vector3(edge, 0, 10),
		Vector3(-12, 0, -80): Vector3(-12, 0, -edge),
		Vector3(45, 0, 45): Vector3(edge, 0, edge),
	}
	for click: Vector3 in cases:
		player.set_move_target(click)
		var target := player.get_move_target()
		var expected: Vector3 = cases[click]
		assert_almost_eq(Vector2(target.x, target.z), Vector2(expected.x, expected.z), 0.01)
		assert_true(
			TestFloor.is_on_floor_area(target, arena.half_extent), "%s left the floor" % click
		)
		assert_true(player.has_move_target())
	arena.free()


func test_click_on_the_floor_is_kept_exactly() -> void:
	var arena := _floor_in_tree()
	var player := arena.get_node("Player") as Player
	await _await_navigation(arena)
	for click: Vector3 in [Vector3(3, 0, -2), Vector3(-29.5, 0, 0), Vector3.ZERO]:
		var target := player.reachable_point(click)
		assert_almost_eq(Vector2(target.x, target.z), Vector2(click.x, click.z), 0.01)
	arena.free()


func test_hero_walks_to_the_edge_and_stops_on_the_floor() -> void:
	var arena := _floor_in_tree()
	var player := arena.get_node("Player") as Player
	player.control_scheme = Player.ControlScheme.CLICK_TO_MOVE
	await _await_navigation(arena)
	player.global_position = Vector3(26, player.global_position.y, 0)
	player.reset_physics_interpolation()
	player.set_move_target(Vector3(60, 0, 0))
	for i in ticks_for(3.0):
		player._step(Vector3.ZERO, tick_delta)
		player.global_position += Vector3(player.velocity.x, 0, player.velocity.z) * tick_delta
		assert_true(TestFloor.is_on_floor_area(player.global_position, arena.half_extent))
	assert_false(player.has_move_target(), "should arrive at the edge and stop")
	assert_almost_eq(player.current_speed(), 0.0, 0.001)
	assert_true(
		player.global_position.x > 28.0, "stopped short at x = %s" % player.global_position.x
	)
	arena.free()


func test_without_navigation_the_click_point_is_used_as_is() -> void:
	var player: Player = PlayerScene.instantiate()
	assert_eq(player.reachable_point(Vector3(99, 0, 5)), Vector3(99, 0, 5), "outside the tree")
	player.free()


func test_hud_controls_line_follows_the_scheme() -> void:
	var click := DebugHud.controls_hint(Player.ControlScheme.CLICK_TO_MOVE)
	var wasd := DebugHud.controls_hint(Player.ControlScheme.WASD_MOUSE_AIM)
	assert_true(click.contains("click"), click)
	assert_true(wasd.contains("WASD"), wasd)
	assert_false(click == wasd, "the two schemes need different hints")


func test_first_tick_after_a_click_moves_and_turns_toward_the_path() -> void:
	# #35 parity with WASD: the tick that reads the click already moves the
	# hero and starts turning it (click mode faces where it walks).
	var player: Player = PlayerScene.instantiate()
	tree.root.add_child(player)
	player.control_scheme = Player.ControlScheme.CLICK_TO_MOVE
	player.rotation.y = 0.0
	player.set_move_target(player.global_position + Vector3(5, 0, 0))
	player._step(Vector3.ZERO, tick_delta)
	assert_true(player.current_speed() > 0.0, "no speed on the click tick")
	var target_yaw := Player.facing_yaw(Vector3.RIGHT)
	player.update_facing(Vector3.ZERO, tick_delta)
	assert_true(player.rotation.y != 0.0, "facing did not move on the click tick")
	assert_true(
		absf(angle_difference(player.rotation.y, target_yaw)) < absf(target_yaw),
		"facing turned away from the path"
	)
	player.free()


func test_a_level_freed_this_tick_does_not_pull_clicks_to_the_origin() -> void:
	# The freed floor's region stays in the map until the next sync and the
	# map then answers the origin; the click must be used as it is.
	var arena := _floor_in_tree()
	await _await_navigation(arena)
	arena.free()
	var player: Player = PlayerScene.instantiate()
	tree.root.add_child(player)
	var click := Vector3(99, 0, 5)  # off the freed floor, so any snap shows
	assert_eq(player.reachable_point(click), click, "same tick as the free")
	await tree.physics_frame
	assert_eq(player.reachable_point(click), click, "after the next sync")
	player.free()
