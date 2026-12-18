class_name BasicAttack
extends RefCounted
## Phase machine for a basic attack (Spec 0002): windup, one contact frame,
## recovery. Holds no scene state, so the player, tests and later mobs can
## drive it one physics frame at a time.
##
## Each frame: call press() if the attack action was just pressed, then
## step(delta, held). Movement input calls request_move(); a dodge calls request_dodge().

## The windup began; the hero should turn to aim on this frame.
signal started(aim: Vector3)
## The single contact frame: apply damage, spawn projectiles, emit hit_landed.
signal contact(aim: Vector3)
## Recovery finished or was cancelled; the hero is free.
signal finished
## A dodge pressed during windup may fire now (the frame after contact).
signal dodge_released

enum Phase { IDLE, WINDUP, RECOVERY }

## Small allowance so float accumulation never adds a frame.
const EPSILON := 0.0001

var data: AttackData
## Scales every phase together; gear will raise it later.
var attack_speed: float = 1.0
var phase := Phase.IDLE
## Seconds since the current attack started.
var elapsed := 0.0

var _aim := Vector3.ZERO
var _has_buffered_press := false
var _buffered_aim := Vector3.ZERO
var _dodge_buffered := false
var _contact_this_frame := false


func _init(attack: AttackData) -> void:
	data = attack


func windup_time() -> float:
	return data.windup / maxf(attack_speed, 0.01)


func total_time() -> float:
	return data.total_time(attack_speed)


func is_busy() -> bool:
	return phase != Phase.IDLE


## The attack action was pressed this frame, aimed at a ground point.
## Starts at once when idle; otherwise one press is buffered, and a later
## press replaces the earlier one.
func press(aim: Vector3) -> void:
	if phase == Phase.IDLE:
		_start(aim)
	else:
		_has_buffered_press = true
		_buffered_aim = aim


func has_buffered_press() -> bool:
	return _has_buffered_press


## Advances one physics frame. held is whether the attack action is down;
## hold_aim is the current aim, used when holding repeats the attack.
func step(delta: float, held: bool = false, hold_aim: Vector3 = Vector3.ZERO) -> void:
	if _contact_this_frame:
		_contact_this_frame = false
		if _dodge_buffered:
			_dodge_buffered = false
			cancel_recovery()
			dodge_released.emit()
			return
	if phase == Phase.IDLE:
		if _has_buffered_press:
			_has_buffered_press = false
			_start(_buffered_aim)
		return
	elapsed += delta
	if phase == Phase.WINDUP and elapsed + EPSILON >= windup_time():
		phase = Phase.RECOVERY
		_contact_this_frame = true
		contact.emit(_aim)
	if phase == Phase.RECOVERY and elapsed + EPSILON >= total_time():
		_end()
		if _has_buffered_press:
			_has_buffered_press = false
			_start(_buffered_aim)
		elif held:
			_start(hold_aim)


## Whether the hero may walk this frame. Movement during recovery cancels
## it; during windup the hero is rooted.
func request_move() -> bool:
	if phase == Phase.WINDUP:
		return false
	cancel_recovery()
	return true


## A dodge was pressed. Returns true if it may fire now (cancelling any
## recovery); during windup it is buffered until the frame after contact.
func request_dodge() -> bool:
	if phase == Phase.WINDUP:
		_dodge_buffered = true
		return false
	cancel_recovery()
	return true


## Ends recovery early (dodge, movement or a skill). Does nothing in windup.
## A buffered press is kept and fires on the next frame, so it is never lost.
func cancel_recovery() -> void:
	if phase == Phase.RECOVERY:
		_end()


func _start(aim: Vector3) -> void:
	phase = Phase.WINDUP
	elapsed = 0.0
	_aim = aim
	started.emit(aim)


func _end() -> void:
	phase = Phase.IDLE
	elapsed = 0.0
	finished.emit()
