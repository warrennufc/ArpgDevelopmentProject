class_name CombatStage
extends Node3D
## A flat floor, the hero, a camera and a cursor, run by real physics ticks at a
## chosen rate, for tests of combat that need the whole player (#17, #35, #57).

## A tick is over: every node has had its turn. Input pressed now is read by the
## next tick, just as a real key press is.
signal ticked

const PLAYER := preload("res://scenes/player/player.tscn")
const ACTIONS: Array[StringName] = [
	&"dodge",
	&"attack_primary",
	&"move_to_cursor",
	&"move_up",
	&"move_down",
	&"move_left",
	&"move_right",
	&"pick_up"
]

var player: Player
var camera := Camera3D.new()
var hz := 120
var _was_hz := Engine.physics_ticks_per_second
var _was_scale := Engine.time_scale


static func create(tree: SceneTree, scheme: Player.ControlScheme, ticks: int) -> CombatStage:
	var stage := CombatStage.new()
	stage.process_physics_priority = 100000
	stage.hz = ticks
	Engine.physics_ticks_per_second = ticks
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	stage.add_child(body)
	stage.player = PLAYER.instantiate()
	stage.player.control_scheme = scheme
	stage.add_child(stage.player)
	stage.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.camera.rotation_degrees = Vector3(-35.264, 45.0, 0.0)
	stage.camera.position = Vector3(12, 12, 12)
	stage.camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stage.add_child(stage.camera)
	tree.root.add_child(stage)
	stage.camera.make_current()
	return stage


func _physics_process(_delta: float) -> void:
	ticked.emit()


## Lets the hero land and the first slow frames pass, and leaves him facing the
## cursor. How many ticks fall into those frames depends on the machine, so a hero
## still turning would begin every play of a test facing a little differently (#333).
func settle() -> void:
	for i in 6:
		await get_tree().process_frame
	var turn_speed := player.turn_speed
	player.turn_speed = 1000000.0
	await ticks(4)
	player.turn_speed = turn_speed


## Runs this many whole ticks.
func ticks(count: int) -> void:
	for i in count:
		await ticked


## Plays long fights this many times faster. More ticks a second and a faster clock
## cancel out, so every tick is still exactly 1/hz s long.
func hurry(times: int) -> void:
	Engine.physics_ticks_per_second = hz * times
	Engine.time_scale = times


func seconds(time: float) -> void:
	await ticks(ceili(time * hz - 0.001))


## Puts the cursor over a point on the ground by moving the camera.
func aim_at(point: Vector3) -> void:
	var mouse := get_viewport().get_mouse_position()
	var ground := Plane(Vector3.UP, point.y)
	var now: Vector3 = ground.intersects_ray(
		camera.project_ray_origin(mouse), camera.project_ray_normal(mouse)
	)
	camera.global_position += point - now


## A key or button down for one tick.
func tap(action: StringName) -> void:
	Input.action_press(action)
	await ticks(1)
	Input.action_release(action)


## The left button is both the attack and the click to walk.
func mouse(down: bool) -> void:
	for action: StringName in [&"attack_primary", &"move_to_cursor"]:
		if down:
			Input.action_press(action)
		else:
			Input.action_release(action)


func spawn(path: String, at: Vector3) -> Node3D:
	var mob: Node3D = (load(path) as PackedScene).instantiate()
	mob.position = at
	add_child(mob)
	return mob


## Ends a stage between two frames: a tick may still be busy with it.
static func close(stage: CombatStage) -> void:
	if stage == null:
		return
	await stage.get_tree().process_frame
	stage.free()


func _exit_tree() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	Engine.physics_ticks_per_second = _was_hz
	Engine.time_scale = _was_scale
