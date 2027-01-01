class_name PlayerDodge
extends RefCounted
## The rules of a dodge in progress, counted in physics ticks: how far the hero
## has gone, when nothing can hurt them, and when control comes back. The tick
## that reads the press is tick 1. Drawn frames never decide anything here.

## A press came too early to keep: show and sound that it was heard.
signal refused

## Small allowance so adding up ticks never makes the dodge ready one late.
const EPSILON := 0.0001

var data: DodgeData
var tick := 0
## Metres the dodge goes in all. Change it only before the first step.
var distance: float:
	get:
		return _path.distance
	set(metres):
		_path.distance = metres
## True when he goes the way his back is, and keeps facing his aim.
var backward: bool:
	get:
		return _path.backward
## The clips it plays, one after the other.
var clips: Array[ClipLibrary.Clip]:
	get:
		return _path.parts()

var _path: HeroDodge
var _hz := 120.0
var _running := false
var _end := 0
var _cooldown_left := 0.0
var _cooldown_full := 1.0
## Space was pressed and has not brought its dodge yet.
var _kept_press := false
## Something too big to pass stopped the hero: no further this dodge.
var _halted := false


## Tick on which a moment this many seconds after the press falls. The small
## allowance keeps times that are sixths of a second from coming a tick late.
static func tick_of(seconds: float, hz: float) -> int:
	return ceili(seconds * hz - 0.001)


func is_ready() -> bool:
	return not _running and _cooldown_left <= EPSILON


## Space went down. Kept when the next dodge is at most this many seconds away
## (spec 0006, rule 9), refused before that.
func press(buffer: float) -> void:
	_kept_press = is_ready() or (not _running and _cooldown_left <= buffer + EPSILON)
	if not _kept_press:
		refused.emit()


## True on the tick a press, fresh or kept, should start its dodge.
func wants_start() -> bool:
	return _kept_press and is_ready()


func forget_press() -> void:
	_kept_press = false


func is_running() -> bool:
	return _running


## 1 just after a dodge, 0 when the next one is ready.
func cooldown_share() -> float:
	return 0.0 if is_ready() else clampf(_cooldown_left / _cooldown_full, 0.0, 1.0)


## Seconds of the dodge until control returns.
func control_returns() -> float:
	return _path.cancel_from()


func start(dodge_data: DodgeData, path: HeroDodge, delta: float) -> void:
	data = dodge_data
	_path = path
	_hz = 1.0 / delta
	_end = tick_of(path.cancel_from(), _hz)
	_running = true
	_kept_press = false
	_halted = false
	_cooldown_full = maxf(data.cooldown, 0.001)
	# Counted from the press, which is tick 1, and that tick is advanced too.
	_cooldown_left = data.cooldown + delta
	tick = 0


## Call first in every physics tick, whether or not a dodge runs.
func advance(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _running:
		tick += 1
		_running = tick < _end


func stop() -> void:
	_running = false
	_kept_press = false


## Ends the cooldown too, for a respawn.
func reset() -> void:
	stop()
	_cooldown_left = 0.0


func direction() -> Vector3:
	return _path.direction


## Metres to move on this tick.
func step() -> float:
	return 0.0 if _halted else _travel(tick) - _travel(tick - 1)


## Goes no further, but plays on: the time never changes.
func halt() -> void:
	_halted = true


func teleports() -> bool:
	return _path.teleports()


## Dash and Blink pass through enemies from start to end; so does a Leap.
func is_invulnerable() -> bool:
	return _running and _is_between(&"invulnerable_start", &"invulnerable_end")


## Share of a hit's damage that gets through on this tick.
func damage_share() -> float:
	return data.airborne_damage if _running and _is_between(&"takeoff", &"land") else 1.0


## True on the one tick of a named moment of the clip, such as land or vanish.
func happens_now(moment: StringName) -> bool:
	return _running and tick == _tick_of_event(moment)


## Seconds into the dodge that match the hero's interpolated place, for drawing.
## fraction is how far the frame is between the last two ticks.
func drawn_seconds(fraction: float) -> float:
	var seconds := (tick - 1 + fraction) / _hz
	if teleports() and tick >= _tick_of_event(&"vanish"):
		# The body has already jumped: never draw the gather at the far end.
		seconds = maxf(seconds, _path.events()[&"vanish"])
	return seconds


func _travel(at: int) -> float:
	# The clip's last centimetres are covered by the tick before control returns.
	return _path.distance if at >= _end - 1 else _path.travel(at / _hz)


func _is_between(from: StringName, to: StringName) -> bool:
	return tick >= _tick_of_event(from) and tick < _tick_of_event(to)


## Tick of a named moment, or one that never comes when the clip has none.
func _tick_of_event(event: StringName) -> int:
	var events := _path.events()
	return tick_of(events[event], _hz) if events.has(event) else 1 << 30
