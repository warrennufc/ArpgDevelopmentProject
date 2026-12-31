class_name ChaserSounds
extends MobSounds
## Gives a [MeleeChaser] its sounds, on the tick its brain or its body does the
## thing. Put it under the chaser and name its voice.
##
## Events: spot (it notices the hero), tell (its wind-up), blow or miss (the strike,
## landed or not), hurt, death, fall (the body hits the ground) and crumble. No steps:
## a capsule has no feet (#6).

## Chasers that notice the hero together speak with one voice.
const SPOT_GAP := 0.4
const CHEST := Vector3(0.0, 1.2, 0.0)

var _chaser: MeleeChaser
var _was := ChaserBrain.State.IDLE


func _ready() -> void:
	super()
	_chaser = get_parent() as MeleeChaser
	_chaser.brain.state_changed.connect(_on_state_changed)
	_chaser.struck.connect(_on_struck)
	_chaser.hit_taken.connect(_on_hit_taken)
	_chaser.died_at.connect(func(at: Vector3) -> void: _play_struck(&"death", at + CHEST))
	# One swing kills a whole pack, and then they land and crumble together too.
	_chaser.body_landed.connect(func() -> void: _play_struck(&"fall", _chaser.global_position))
	_chaser.body_crumbling.connect(
		func() -> void: _play_struck(&"crumble", _chaser.global_position)
	)


func _on_state_changed(state: ChaserBrain.State) -> void:
	if state == ChaserBrain.State.WINDUP:
		_start_tell(&"tell", _at())
	elif _was == ChaserBrain.State.WINDUP and state != ChaserBrain.State.RECOVER:
		_cut_tell()
	elif _was == ChaserBrain.State.IDLE and state == ChaserBrain.State.CHASE:
		_play(&"spot", _at(), SPOT_GAP)
	_was = state


func _on_struck(landed: bool) -> void:
	_play(&"blow" if landed else &"miss", _at())


func _on_hit_taken(_amount: float, _from: Vector3) -> void:
	# The killing blow is heard as a death.
	if _chaser.health.is_alive():
		_play_struck(&"hurt", _at())


func _at() -> Vector3:
	return _chaser.global_position + CHEST
