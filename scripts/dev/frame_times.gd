class_name FrameTimes
extends RefCounted
## How smoothly a stretch of play ran, from the time each frame took.

## A frame slower than this is a hitch the player can see: under 30 frames a second.
const HITCH_MS := 1000.0 / 30.0

var _ms := PackedFloat64Array()


func add(milliseconds: float) -> void:
	_ms.append(milliseconds)


func clear() -> void:
	_ms.clear()


## Keeps only the newest [param count] frames, for a running readout.
func keep_last(count: int) -> void:
	if _ms.size() > count:
		_ms = _ms.slice(_ms.size() - count)


func count() -> int:
	return _ms.size()


## Frames per second over the whole stretch.
func average_fps() -> float:
	var total := 0.0
	for ms in _ms:
		total += ms
	return _ms.size() * 1000.0 / total if total > 0.0 else 0.0


## Frames per second over the slowest hundredth of the frames (at least one).
func low_fps() -> float:
	if _ms.is_empty():
		return 0.0
	var sorted := _ms.duplicate()
	sorted.sort()
	var slowest := sorted.slice(sorted.size() - maxi(1, sorted.size() / 100))
	var total := 0.0
	for ms in slowest:
		total += ms
	return slowest.size() * 1000.0 / total if total > 0.0 else 0.0


func worst_ms() -> float:
	var worst := 0.0
	for ms in _ms:
		worst = maxf(worst, ms)
	return worst


func hitches() -> int:
	var found := 0
	for ms in _ms:
		if ms > HITCH_MS:
			found += 1
	return found
