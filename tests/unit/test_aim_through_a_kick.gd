extends "res://tests/test_case.gd"
## A heavy blow knocks the picture (camera_kick.gd), not the player's hand: the hero aims
## at the same ground, and at the same enemy, however far the camera is knocked (#457).

const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const SPOT := Vector3(2.0, 0.0, -3.0)
## Design's hardest kick, in pixels, and long enough to last through the test.
const PIXELS := 8.0
const LASTS := 60.0
## The game camera's own height of view, in metres (IsometricCamera.ortho_size).
const VIEW := 18.0

var stage: CombatStage


func before_each() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 60)
	await stage.settle()
	stage.player.set_physics_process(false)
	stage.camera.size = VIEW
	stage.aim_at(SPOT)


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_the_ground_he_aims_at_stays_put() -> void:
	var before: Vector3 = stage.player._cursor_ground_point()
	for way: Vector3 in [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]:
		var kick := await _knock(way)
		assert_eq(stage.player._cursor_ground_point(), before, "knocked toward %s" % way)
		kick.free()


func test_the_enemy_under_the_cursor_stays_under_it() -> void:
	var crab := stage.spawn(CRAB, SPOT)
	crab.set_physics_process(false)
	# Put the cursor on the last centimetre of him, where a small knock takes it off.
	var side := stage.camera.global_basis.x
	var step := 0.01
	for i in 400:
		if stage.player._mob_under_cursor() != crab:
			break
		stage.camera.global_position += side * step
	stage.camera.global_position -= side * step
	assert_eq(stage.player._mob_under_cursor(), crab, "the cursor is on him")
	for way: Vector3 in [side, -side]:
		var kick := await _knock(way)
		assert_eq(stage.player._mob_under_cursor(), crab, "knocked toward %s" % way)
		kick.free()


func test_reading_the_cursor_leaves_the_knock_on_the_picture() -> void:
	var kick := await _knock(Vector3.LEFT)
	var knocked := Vector2(stage.camera.h_offset, stage.camera.v_offset)
	stage.player._cursor_ground_point()
	stage.player._mob_under_cursor()
	assert_eq(Vector2(stage.camera.h_offset, stage.camera.v_offset), knocked)
	kick.free()


func _knock(way: Vector3) -> CameraKick:
	var kick := CameraKick.new()
	stage.add_child(kick)
	kick.push(way, PIXELS, LASTS)
	await tree.process_frame
	await tree.process_frame
	var off := Vector2(stage.camera.h_offset, stage.camera.v_offset).length()
	assert_true(off > 0.02, "the camera is knocked %.3f m" % off)
	return kick
