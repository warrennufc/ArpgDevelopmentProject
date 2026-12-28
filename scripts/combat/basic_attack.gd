class_name BasicAttack
extends RefCounted
## Phase machine for a basic attack (Spec 0002): windup, one contact frame,
## recovery. Holds no scene state, so the player, tests and later mobs can
## drive it one physics frame at a time.
##
## Each frame: call press() if the attack action was just pressed, then
## step(delta, held). Movement input calls request_move(new_input), with
## new_input true when a WASD key went down or the floor was clicked this
## frame; a dodge calls
## request_dodge(), which cancels any phase at once. Read all input (press,
## request_dodge, request_move) before step() so same-tick priority works:
## a press only starts inside step(), so a dodge on the same tick drops it
## before the hero turns or shows a windup pose (#35). The rule does not
## depend on call order: a press made after request_dodge() on the same
## tick is dropped too. Attack beats move on the same tick (spec 0003): once
## all input is read, ask may_move() whether the hero may walk this frame, so
## the answer is the same whichever of press() and request_move() ran first.
##
## Moving never makes him attack faster (PROPOSED, spec 0002): a move ends the
## recovery for his feet only. The next attack still waits until one total_time()
## after the last began, and starts on the same tick it would have without the
## move. Only a dodge, or reset(), clears that wait.

## The windup began; the hero should turn to aim on this frame.
signal started(aim: Vector3)
## The single contact frame: apply damage, spawn projectiles, emit hit_landed.
signal contact(aim: Vector3)
## Recovery finished or the attack was cancelled; the hero is free.
signal finished

enum Phase { IDLE, WINDUP, RECOVERY }

## Small allowance so float accumulation never adds a frame.
const EPSILON := 0.0001

var data: AttackData
## Scales every phase together; gear will raise it later.
var attack_speed: float = 1.0
var phase := Phase.IDLE
## Seconds since the current attack started, 0 between attacks.
var elapsed: float:
	get:
		return _since_start if is_busy() else 0.0

## Seconds since the last attack started, also once a move cut it short. INF
## when there is nothing to wait for.
var _since_start := INF
var _aim := Vector3.ZERO
var _has_buffered_press := false
var _buffered_aim := Vector3.ZERO
## Seconds since the buffered press; it expires past data.input_buffer_time.
var _buffer_age := 0.0
## Whether the buffer slot was filled by a press on this tick, and what the
## slot held before that, so a same-tick dodge can drop only this tick's
## press and keep a press buffered on an earlier tick (QA, #35).
var _buffered_this_tick := false
var _prev_had_buffer := false
var _prev_buffered_aim := Vector3.ZERO
var _prev_buffer_age := 0.0
var _dodged_this_tick := false
## A press made while idle this tick; step() starts it.
var _has_pending_start := false
var _pending_aim := Vector3.ZERO
## Seconds of dodge left. Nothing starts until it runs out; presses buffer.
var _dodge_left := 0.0
## The last physics delta, so may_move() can tell whether a buffered press
## will still be inside its window when this tick's step() ages it.
var _last_delta := 0.0


func _init(attack: AttackData) -> void:
	data = attack


func windup_time() -> float:
	return data.windup / maxf(attack_speed, 0.01)


func total_time() -> float:
	return data.total_time(attack_speed)


func is_busy() -> bool:
	return phase != Phase.IDLE


## Whether the last attack was cut short by a move and its time is not up yet.
func is_waiting() -> bool:
	return phase == Phase.IDLE and _time_left() > EPSILON


## Whether an attack asked for now would start on the coming step().
func can_start(delta: float) -> bool:
	return phase != Phase.WINDUP and not is_dodging() and _time_left() <= delta + EPSILON


## The attack action was pressed this frame, aimed at a ground point.
## When free it starts on this tick's step(); otherwise one press is
## buffered, and a later press replaces the earlier one. A press on the
## tick a dodge started is dropped, whichever was called first.
func press(aim: Vector3) -> void:
	if _dodged_this_tick:
		return
	var free := phase == Phase.IDLE and not is_dodging() and not is_waiting()
	if free and not _has_pending_start:
		_has_pending_start = true
		_pending_aim = aim
	else:
		if not _buffered_this_tick:
			_buffered_this_tick = true
			_prev_had_buffer = _has_buffered_press
			_prev_buffered_aim = _buffered_aim
			_prev_buffer_age = _buffer_age
		_has_buffered_press = true
		_buffered_aim = aim
		_buffer_age = 0.0


func has_buffered_press() -> bool:
	return _has_buffered_press


## Forgets every press that has not started a swing yet.
func drop_presses() -> void:
	_has_pending_start = false
	_has_buffered_press = false
	_buffered_this_tick = false
	_prev_had_buffer = false


## Back to standing with nothing asked for (death, a respawn).
func reset() -> void:
	drop_presses()
	_dodge_left = 0.0
	_dodged_this_tick = false
	_since_start = INF
	if phase != Phase.IDLE:
		_end()


func is_dodging() -> bool:
	return _dodge_left > EPSILON


## Advances one physics frame. held is whether the attack action is down;
## hold_aim is the current aim, used when holding repeats the attack.
## An attack that follows another starts on the old one's last tick and counts
## from the next, moved or not, so the cadence stays exactly total_time().
func step(delta: float, held: bool = false, hold_aim: Vector3 = Vector3.ZERO) -> void:
	_buffered_this_tick = false
	_dodged_this_tick = false
	_last_delta = delta
	_age_buffer(delta)
	var waited := is_waiting()
	_since_start += delta
	if is_dodging():
		_dodge_left = maxf(_dodge_left - delta, 0.0)
		return
	if waited:
		if not is_waiting():
			_start_next(held, hold_aim)
		return
	if phase == Phase.IDLE:
		# Whether fresh or buffered, an attack that starts from idle counts
		# this tick as its first windup tick, so contact lands on the same
		# frame after the start either way (QA, #35).
		if _has_pending_start:
			_has_pending_start = false
			_start(_pending_aim)
		elif _has_buffered_press:
			_has_buffered_press = false
			_start(_buffered_aim)
		else:
			return
		_since_start += delta
	if phase == Phase.WINDUP and elapsed + EPSILON >= windup_time():
		phase = Phase.RECOVERY
		contact.emit(_aim)
	if phase == Phase.RECOVERY and elapsed + EPSILON >= total_time():
		_end()
		_start_next(held, hold_aim)


## Whether the hero may walk this frame. Movement during recovery cancels
## it; during windup the hero is rooted. new_input is true when a movement
## key went down or the floor was clicked this frame: that is a later intent
## than a press buffered on an earlier tick, so it clears it (spec 0003, one
## slot, last press wins). A key that was already held does not, so attacking
## while strafing still works. A press made on this same tick is kept.
## Returns may_move() as it stands after this call. That is advisory: a
## press read later on the same tick can still turn it false, so the player
## controller must decide on may_move() after all input, not on this value.
func request_move(new_input: bool = false) -> bool:
	if new_input:
		if _buffered_this_tick:
			# This tick's press stays, but the earlier one it replaced is
			# older than the move, so a same-tick dodge must not restore it.
			_prev_had_buffer = false
		else:
			_has_buffered_press = false
	if phase == Phase.WINDUP:
		return false
	cancel_recovery()
	return may_move()


## Whether the hero may walk on this frame, asked after all of this tick's
## input is read and before step(). It answers for a frame with movement
## input, so it treats recovery as cancelled, as request_move() does. False
## while rooted in windup, and false when an attack starts on this tick's
## step(): attack beats move on the same tick (spec 0003), so the hero never
## takes one step and then roots into the windup (QA, #35). delta is the
## coming step's delta; left out, the last step's delta is used.
func may_move(delta: float = -1.0) -> bool:
	if phase == Phase.WINDUP:
		return false
	return not _starts_this_step(_last_delta if delta < 0.0 else delta)


## A dodge was pressed. It always fires now (Spec 0003 cancel matrix, M
## 2026-12-19): a windup is thrown away with no contact, and recovery ends,
## with nothing left to wait for (spec 0002).
## An attack pressed on the same tick loses to the dodge and is dropped;
## a press buffered on an earlier tick is kept. For dodge_time seconds no
## attack starts (an attack never cancels a dodge); presses made then are
## buffered and fire on the first step after the dodge ends, if they are
## still within data.input_buffer_time by then.
func request_dodge(dodge_time: float = 0.0) -> bool:
	if _buffered_this_tick:
		# Drop this tick's press but restore what an earlier tick buffered.
		_buffered_this_tick = false
		_has_buffered_press = _prev_had_buffer
		_buffered_aim = _prev_buffered_aim
		_buffer_age = _prev_buffer_age
	_dodged_this_tick = true
	if _has_pending_start:
		_has_pending_start = false
	_dodge_left = maxf(dodge_time, 0.0)
	_since_start = INF
	if phase != Phase.IDLE:
		_end()
	return true


## Ends recovery early (dodge, movement or a skill). Does nothing in windup.
## The next attack still waits for the old one's time to be up; a press
## buffered inside its window fires then. A skill never asks, so never waits.
func cancel_recovery() -> void:
	if phase == Phase.RECOVERY:
		_end()


## Ages the buffered press by one tick and drops it once it is older than
## the buffer window. Runs first in step(), so on the tick an attack could
## start the age equals how early the press was made, measured on the
## attack clock like spec 0003's worked example: a press read when elapsed
## is 0.60 s is 0.25 s early for a recovery that ends at 0.85 s.
func _age_buffer(delta: float) -> void:
	if not _has_buffered_press:
		return
	_buffer_age += delta
	if _buffer_age > data.input_buffer_time + EPSILON:
		_has_buffered_press = false


## Whether an attack starts on the next step() once movement has cancelled
## any recovery: no dodge is running, the last attack's time is up by then, and
## a press is pending or a buffered press is still inside its window.
func _starts_this_step(delta: float) -> bool:
	if not can_start(delta):
		return false
	if _has_pending_start:
		return true
	if not _has_buffered_press:
		return false
	return _buffer_age + delta <= data.input_buffer_time + EPSILON


## Seconds until one total time has passed since the last attack started.
func _time_left() -> float:
	return maxf(total_time() - _since_start, 0.0)


func _start_next(held: bool, hold_aim: Vector3) -> void:
	if _has_buffered_press:
		_has_buffered_press = false
		_start(_buffered_aim)
	elif held:
		_start(hold_aim)


func _start(aim: Vector3) -> void:
	phase = Phase.WINDUP
	_since_start = 0.0
	_aim = aim
	started.emit(aim)


func _end() -> void:
	phase = Phase.IDLE
	finished.emit()
