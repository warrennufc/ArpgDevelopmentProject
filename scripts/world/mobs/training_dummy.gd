class_name TrainingDummy
extends StaticBody3D
## Stationary target for judging hits on the test floor. It never dies:
## damage that would kill it leaves it at 1 life, and after a few quiet
## seconds it snaps back to full and clears its damage meter.
##
## Anything that deals damage calls [method take_hit]. What the hit looks
## like is [HitFeedback]'s job.

## Emitted for every hit, after damage is applied.
signal hit_taken(amount: float, from_position: Vector3)

## Seconds without hits before the dummy resets.
@export var reset_after: float = 4.0
## Rolling window for the DPS readout, in seconds.
@export var dps_window: float = 5.0
## Metres from its middle to its edge, for attacks aimed at it.
@export var hit_radius: float = 0.35
## Its row under "materials" in the feedback table: what sprays when it is hit.
@export var made_of: StringName = &"dummy"

var meter := DamageMeter.new()
var _clock: float = 0.0

@onready var health: Health = $Health


func _ready() -> void:
	meter.window = dps_window
	health.life_regen_per_second = 0.0
	health.restore_full()
	BodyMark.on(self)


func _physics_process(delta: float) -> void:
	_clock += delta
	if meter.total > 0.0 and meter.idle_time(_clock) >= reset_after:
		health.restore_full()
		meter.reset()


## Applies damage without ever killing the dummy.
func take_hit(amount: float, from_position := Vector3.ZERO, _heavy := false) -> void:
	if amount <= 0.0:
		return
	meter.record(amount, _clock)
	health.take_damage(minf(amount, health.life - 1.0))
	hit_taken.emit(amount, from_position)


## Sustained damage per second over the last dps_window seconds.
func current_dps() -> float:
	return meter.dps(_clock)
