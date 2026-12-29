extends "res://tests/test_case.gd"
## The drawn body as a whole (HeroModel): what a single drawn frame may do to it.

const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const FRAME := 1.0 / 60.0
const DODGES: Array[DodgeData] = [
	preload("res://data/dodges/warrior_leap.tres"),
	preload("res://data/dodges/ranger_dash.tres"),
]
## Degrees the drawn chest may turn in the world from one frame to the next (#319).
const MOST_TURN := 20.0

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_dodge_pressed_in_a_turn_never_throws_the_body_aside_for_a_frame() -> void:
	for data in DODGES:
		for side: float in [-1.0, 1.0]:
			var worst := await _worst_turn_of_a_dodge_in_a_turn(data, side)
			var label := "%s, turning %s" % [data.kind, "left" if side < 0.0 else "right"]
			assert_true(
				worst < MOST_TURN, "%s: the chest turns %.0f degrees in a frame" % [label, worst]
			)


## Plays a dodge pressed while the hero swings round to a new aim, with every frame
## drawn exactly on a tick, as films under --fixed-fps 60 are. Returns the most the
## drawn chest turns in the world between two frames, in degrees.
func _worst_turn_of_a_dodge_in_a_turn(data: DodgeData, side: float) -> float:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, WASD, 60)
	stage.aim_at(Vector3(0, 0, -8))
	await stage.settle()
	var player := stage.player
	player.dodge_data = data
	player.model.set_process(false)
	Input.action_press(&"move_up")
	for i in 30:
		await _frame()
	stage.aim_at(player.global_position + Vector3(8.0 * side, 0, 6))
	for i in 2:
		await _frame()
	var before := _chest()
	var worst := 0.0
	Input.action_press(&"dodge")
	for i in 12:
		await _frame()
		var now := _chest()
		worst = maxf(worst, rad_to_deg(now.angle_to(before)))
		before = now
	Input.action_release(&"dodge")
	Input.action_release(&"move_up")
	return worst


func _frame() -> void:
	await stage.ticks(1)
	stage.player.model.show_at(stage.player.global_transform, FRAME, 0.0)


func _chest() -> Quaternion:
	var skeleton := stage.player.model.skeleton
	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("Chest"))
	return (skeleton.global_transform.orthonormalized() * chest).basis.get_rotation_quaternion()
