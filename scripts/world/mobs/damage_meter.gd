class_name DamageMeter
extends RefCounted
## Rolling damage-per-second counter for the training dummy.
##
## Keeps the hits from the last [member window] seconds so a player (or QA's
## harness) can read sustained DPS while hitting the dummy.

## Length of the rolling window in seconds.
var window: float = 5.0
## Total damage recorded since the last reset.
var total: float = 0.0

var _hits: Array[Vector2] = []  # x = time, y = amount


## Records a hit of amount at time now (seconds).
func record(amount: float, now: float) -> void:
	if amount <= 0.0:
		return
	total += amount
	_hits.append(Vector2(now, amount))
	_trim(now)


## Damage per second over the window ending at now. With hits spanning less
## than the window, divides by the time since the first hit so a fresh burst
## reads fairly (at least 1 s, so one hit isn't infinite).
func dps(now: float) -> float:
	_trim(now)
	if _hits.is_empty():
		return 0.0
	var sum := 0.0
	for hit in _hits:
		sum += hit.y
	var span := clampf(now - _hits[0].x, 1.0, window)
	return sum / span


## Seconds since the last hit, or INF if there is none in the window.
func idle_time(now: float) -> float:
	return INF if _hits.is_empty() else now - _hits[-1].x


func reset() -> void:
	total = 0.0
	_hits.clear()


func _trim(now: float) -> void:
	while not _hits.is_empty() and now - _hits[0].x > window:
		_hits.pop_front()
