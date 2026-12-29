extends "res://tests/test_case.gd"
## The drawn body as a whole (HeroModel): what a single drawn frame may do to it.

const WASD := Player.ControlScheme.WASD_MOUSE_AIM
const FRAME := 1.0 / 60.0
const DODGES: Array[DodgeData] = [
	preload("res://data/dodges/warrior_leap.tres"),
	preload("res://data/dodges/ranger_dash.tres"),
]
## Degrees the drawn chest may stand aside, for one frame, of the way from the frame
## before it to the frame after it (#319). A fast turn that goes on is not a jump.
const MOST_ASIDE := 20.0

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_dodge_pressed_in_a_turn_never_throws_the_body_aside_for_a_frame() -> void:
	for data in DODGES:
		for side: float in [-1.0, 1.0]:
			var worst := await _worst_jump_of_a_dodge_in_a_turn(data, side)
			var label := "%s, turning %s" % [data.kind, "left" if side < 0.0 else "right"]
			assert_true(
				worst < MOST_ASIDE, "%s: the chest jumps %.0f degrees aside" % [label, worst]
			)


## Plays a dodge pressed while the hero swings round to a new aim, with every frame
## drawn exactly on a tick, as films under --fixed-fps 60 are. Returns the furthest the
## drawn chest stands, on any one frame, from halfway between the frames before and
## after it, in degrees: a body thrown aside and put back, not a turn that goes on.
func _worst_jump_of_a_dodge_in_a_turn(data: DodgeData, side: float) -> float:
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
	var seen: Array[Quaternion] = [_chest()]
	Input.action_press(&"dodge")
	for i in 14:
		await _frame()
		seen.append(_chest())
	Input.action_release(&"dodge")
	Input.action_release(&"move_up")
	var worst := 0.0
	for i in range(1, seen.size() - 1):
		var between := seen[i - 1].slerp(seen[i + 1], 0.5)
		worst = maxf(worst, rad_to_deg(seen[i].angle_to(between)))
	return worst


func _frame() -> void:
	await stage.ticks(1)
	stage.player.model.show_at(stage.player.global_transform, FRAME, 0.0)


func _chest() -> Quaternion:
	var skeleton := stage.player.model.skeleton
	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("Chest"))
	return (skeleton.global_transform.orthonormalized() * chest).basis.get_rotation_quaternion()
