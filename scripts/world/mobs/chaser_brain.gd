class_name ChaserBrain
extends RefCounted
## Decision logic for the melee chaser test mob, with no scene attached.
##
## Idle until the target comes within aggro range, then chase, stop in reach,
## telegraph a wind-up, strike once on the contact moment, recover and repeat.
## A wind-up holds its ground: a hit only makes it flinch outside one, and only a
## stagger breaks it off (spec 0002).
## The node that owns the brain moves the body and applies damage; the brain
## only says what to do.

## Emitted on the wind-up's last frame: the owner checks reach and deals damage.
signal strike
signal state_changed(state: State)

enum State { IDLE, CHASE, WINDUP, RECOVER, FLINCH, DEAD }

## Keeps rounding from adding a tick to a time that is a whole number of them.
const EPSILON := 0.000001

## Distance at which an idle chaser notices the target, in metres.
var aggro_range: float = 12.0
## Distance at which the chaser stops and starts its wind-up.
var attack_range: float = 1.6
## Seconds of readable telegraph before the strike lands.
var windup_time: float = 0.6
## Seconds after a strike before it can move or attack again.
var recover_time: float = 0.8
## Least seconds from a strike to the next wind-up, also when a hit cuts the
## recovery short. It may walk meanwhile (spec 0007, rule 4). 0 for no such wait.
var rest_time: float = 0.0
## Seconds a hit stuns it for.
var flinch_time: float = 0.25

var state: State = State.IDLE
var _timer: float = 0.0
var _rest_left: float = 0.0
var _in_reach := false


## Advances the brain by delta seconds given the target's distance (INF for
## no target). Returns the state after the step.
func step(delta: float, distance: float) -> State:
	_rest_left = maxf(_rest_left - delta, 0.0)
	_in_reach = distance <= attack_range
	match state:
		State.IDLE:
			if distance <= aggro_range:
				_enter(State.CHASE)
		State.CHASE:
			if _in_reach:
				if _rest_left <= EPSILON:
					_enter(State.WINDUP)
			elif distance == INF:
				# Nobody left to chase: the target died or is gone.
				_enter(State.IDLE)
		State.WINDUP:
			_timer -= delta
			if _timer <= EPSILON:
				_rest_left = rest_time
				strike.emit()
				_enter(State.RECOVER)
		State.RECOVER, State.FLINCH:
			_timer -= delta
			if _timer <= EPSILON:
				_enter(State.CHASE if distance <= aggro_range else State.IDLE)
	return state


## True while the owner should walk toward the target.
func wants_to_move() -> bool:
	return state == State.CHASE and not _in_reach


## How much of the wind-up has gone by, 0 to 1; 0 outside a wind-up.
func windup_share() -> float:
	if state != State.WINDUP or windup_time <= 0.0:
		return 0.0
	return clampf(1.0 - _timer / windup_time, 0.0, 1.0)


## True while a plain hit or shove can stop it and move it.
func gives_way() -> bool:
	return state != State.WINDUP and state != State.DEAD


## Reacts to a plain hit: restarts the stun, but never breaks off a wind-up.
func flinch() -> void:
	if gives_way():
		_enter(State.FLINCH)


## Breaks off whatever it does, a wind-up too. For Stagger, Stun and Freeze.
func stagger() -> void:
	if state != State.DEAD:
		_enter(State.FLINCH)


## Drops everything: whoever it was after is dead.
func calm_down() -> void:
	if state != State.DEAD and state != State.IDLE:
		_enter(State.IDLE)


func die() -> void:
	_enter(State.DEAD)


func _enter(next: State) -> void:
	state = next
	match next:
		State.WINDUP:
			_timer = windup_time
		State.RECOVER:
			_timer = recover_time
		State.FLINCH:
			_timer = flinch_time
		_:
			_timer = 0.0
	state_changed.emit(next)
