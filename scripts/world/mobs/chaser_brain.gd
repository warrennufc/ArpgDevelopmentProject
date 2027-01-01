class_name ChaserBrain
extends RefCounted
## Decision logic for the melee chaser test mob, with no scene attached.
##
## Idle until the target comes within aggro range, then chase, stop in reach,
## telegraph a wind-up, strike once on the contact moment, recover and repeat.
## Once awake it stays after its target until he has been far away for a while.
## A wind-up holds its ground: a hit only makes it flinch outside one, and only a
## stagger breaks it off (spec 0002).
## The node that owns the brain moves the body and applies damage; the brain
## only says what to do.

## Emitted on the wind-up's last frame: the owner checks reach and deals damage.
signal strike
signal state_changed(state: State)
## It noticed the target by itself or was hit, and may call the others. Not
## emitted when a call woke it.
signal woke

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
## Seconds it stands and looks at a target it has just noticed, or was called to,
## before it walks or strikes.
var notice_time: float = 0.0
## Metres nearer its body still glides before it stands. It stops and winds up that much
## earlier. The owner sets it before each step.
var glide: float = 0.0
## Seconds a hit stuns it for.
var flinch_time: float = 0.25
## It gives up once the target has been farther away than this, in metres, for
## forget_time seconds. 0: it never gives up a chase, but looks after each
## recovery whether the target is still within aggro_range.
var forget_range: float = 0.0
var forget_time: float = 0.0

## Asked on every tick it is ready to wind up; it waits while this returns false.
## Left empty, it never waits.
var take_turn: Callable

var state: State = State.IDLE
var _timer: float = 0.0
var _rest_left: float = 0.0
var _notice_left: float = 0.0
var _in_reach := false
var _away_for: float = 0.0
## Seconds until it answers a call, INF when nobody called.
var _joins_in: float = INF


## Advances the brain by delta seconds given the target's distance (INF for
## no target). An idle one doesn't notice a target it can't see. Returns the
## state after the step.
func step(delta: float, distance: float, sees_target := true) -> State:
	_rest_left = maxf(_rest_left - delta, 0.0)
	_notice_left = maxf(_notice_left - delta, 0.0)
	_in_reach = distance - glide <= attack_range + EPSILON
	_away_for = _away_for + delta if distance > forget_range else 0.0
	match state:
		State.IDLE:
			_joins_in -= delta
			if distance <= aggro_range and sees_target:
				_wake(State.CHASE)
			elif _joins_in <= EPSILON:
				_away_for = 0.0
				_enter(State.CHASE)
		State.CHASE:
			if distance == INF or _has_forgotten():
				# Nobody left to chase: the target died, is gone or got away.
				_enter(State.IDLE)
			elif _in_reach and not is_noticing() and _rest_left <= EPSILON:
				if not take_turn.is_valid() or take_turn.call():
					_enter(State.WINDUP)
		State.WINDUP:
			_timer -= delta
			if _timer <= EPSILON:
				_rest_left = rest_time
				strike.emit()
				_enter(State.RECOVER)
		State.RECOVER, State.FLINCH:
			_timer -= delta
			if _timer <= EPSILON:
				# What hit it is never too far away to go after.
				var stays := distance <= aggro_range or state == State.FLINCH
				if forget_range > 0.0:
					stays = not _has_forgotten()
				stays = stays and distance != INF
				_enter(State.CHASE if stays else State.IDLE)
	return state


## True while the owner should walk toward the target.
func wants_to_move() -> bool:
	return state == State.CHASE and not _in_reach and not is_noticing()


## True while it stands and looks at a target it has just noticed.
func is_noticing() -> bool:
	return state == State.CHASE and _notice_left > EPSILON


## How much of the wind-up has gone by, 0 to 1; 0 outside a wind-up.
func windup_share() -> float:
	if state != State.WINDUP or windup_time <= 0.0:
		return 0.0
	return clampf(1.0 - _timer / windup_time, 0.0, 1.0)


## True while a plain hit or shove can stop it and move it.
func gives_way() -> bool:
	return state != State.WINDUP and state != State.DEAD


## Another one called: an idle one joins the chase after delay seconds.
func hear_call(delay: float) -> void:
	if state == State.IDLE:
		_joins_in = minf(_joins_in, delay)


## Reacts to a plain hit: restarts the stun, but never breaks off a wind-up. It
## also wakes it, from any distance.
func flinch() -> void:
	if gives_way():
		_stun()


## A hit that stops nothing still wakes an idle one, from any distance.
func wake() -> void:
	if state == State.IDLE:
		_wake(State.CHASE)


## Breaks off whatever it does, a wind-up too. For Stagger, Stun and Freeze.
func stagger() -> void:
	if state != State.DEAD:
		_stun()


## Drops everything: whoever it was after is dead.
func calm_down() -> void:
	_joins_in = INF
	if state != State.DEAD and state != State.IDLE:
		_enter(State.IDLE)


func die() -> void:
	_enter(State.DEAD)


func _has_forgotten() -> bool:
	return forget_range > 0.0 and _away_for >= forget_time - EPSILON


func _stun() -> void:
	if state == State.IDLE:
		_wake(State.FLINCH)
	else:
		_enter(State.FLINCH)


func _wake(into: State) -> void:
	_away_for = 0.0
	_enter(into)
	woke.emit()


func _enter(next: State) -> void:
	_notice_left = notice_time if state == State.IDLE and next == State.CHASE else 0.0
	state = next
	_joins_in = INF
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
