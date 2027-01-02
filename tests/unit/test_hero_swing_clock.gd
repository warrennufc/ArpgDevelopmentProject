extends "res://tests/test_case.gd"
## No hit-stop on the hero himself, 0 ms (M, 18 December; #35, #481): in every drawn frame
## of a swing his clip moves on by that frame's time, and the axe with it, whether the
## blow strikes nobody, one enemy or kills. test_no_hit_stop.gd watches the showcase.

## Frames all last the same, so one that is held back stands out.
const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
## Seconds round the blow in which the axe has to be at speed, and how fast, in m/s.
const FAST := 0.05
const AXE_SPEED := 2.0

var stage: CombatStage
## For every drawn frame of the swing: seconds from the blow, the game's seconds since the
## last frame, the clip's, and metres the axe's tip has moved.
var _frames: Array[Array] = []
var _last_clip := INF
var _last_tip := Vector3.ZERO


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_the_swing_never_stops_for_a_blow() -> void:
	for hz: int in [60, 120]:
		for what: String in ["nobody", "an enemy", "a kill"]:
			await _swing_at(what, hz)
			_check("%s at %d Hz" % [what, hz])
			await CombatStage.close(stage)
			stage = null


func _swing_at(what: String, hz: int) -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	stage.aim_at(Vector3(0, 0, -5))
	await stage.seconds(0.5)
	var struck := [0]
	stage.player.attack.hit_landed.connect(func(_hit: Dictionary) -> void: struck[0] += 1)
	if what != "nobody":
		var mob := stage.spawn(CHASER, Vector3(0, 0, -1.5)) as MeleeChaser
		if what == "a kill":
			mob.health.take_damage(mob.health.life - 1.0)
	_frames = []
	_last_clip = INF
	stage.player.model.held.modification_processed.connect(_look)
	await stage.tap(&"attack_primary")
	await stage.seconds(stage.player.attack.data.total_time())
	assert_eq(struck[0], 0 if what == "nobody" else 1, "struck " + what)


## Runs once the frame's pose is done.
func _look() -> void:
	var model := stage.player.model
	if model.animator.state != HeroAnimator.State.SWINGING:
		return
	var swing := model.animator.swing
	var tip := model.held.axe.global_transform * HeroModel.BLADE_TIP
	if _last_clip != INF:
		var moved := tip.distance_to(_last_tip)
		var passed := model.get_process_delta_time()
		_frames.append([swing.since_contact(), passed, swing.seconds - _last_clip, moved])
	_last_clip = swing.seconds
	_last_tip = tip


func _check(label: String) -> void:
	var clip := HeroModel.library().clip(PlayerAttack.CLIP)
	var data := stage.player.attack.data
	# The wind-up and the recovery each play at one speed of their own.
	var before := clip.contact / data.windup
	var after := (clip.cancel_from - clip.contact) / data.recovery
	var slowest := INF
	var axe := INF
	for frame: Array in _frames:
		var speed := minf(before, after)
		slowest = minf(slowest, frame[2] / (frame[1] * speed))
		if absf(frame[0]) < FAST:
			axe = minf(axe, frame[3] / frame[1])
	assert_true(_frames.size() > 60, "%s: %d frames seen" % [label, _frames.size()])
	assert_true(slowest > 0.9, "%s: a frame ran at %.2f of its speed" % [label, slowest])
	assert_true(axe > AXE_SPEED, "%s: the axe slowed to %.2f m/s at the blow" % [label, axe])
