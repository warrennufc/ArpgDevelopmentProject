class_name HeroDodge
extends RefCounted
## One dodge being played: which clip is on, where along its path the capsule
## should be, and when each named moment comes.
##
## Rules (travel, invulnerability, hits, cancelling) belong on physics ticks: read
## travel(), events() and cancel_from() with a tick count of your own. seconds,
## can_cancel() and reached follow the animator, which may run on drawn frames.

## A named moment of the clip was reached.
signal reached(event: StringName)

## The clips each dodge plays, one after the other.
const CLIPS := {
	&"leap": [&"leap"],
	&"dash": [&"dash"],
	&"blink": [&"blink_out", &"blink_in"],
}

var kind: StringName
## Ground direction of the dodge.
var direction := Vector3.BACK
var distance := 0.0
var seconds := 0.0
var clip: ClipLibrary.Clip

var _parts: Array[ClipLibrary.Clip] = []
var _clip_start := 0.0
## Every named moment as {name: seconds from the start}.
var _events := {}
var _teleports := false


static func create(
	library: ClipLibrary, dodge_kind: StringName, toward: Vector3, metres: float
) -> HeroDodge:
	var made := HeroDodge.new()
	made.kind = dodge_kind
	made.direction = LocomotionMath.flat(toward).normalized()
	made.distance = metres
	for part: StringName in CLIPS.get(dodge_kind, []):
		if not library.has(part):
			return null
		made._parts.append(library.clip(part))
	if made._parts.is_empty():
		return null
	made.clip = made._parts[0]
	made._gather_events()
	return made


func duration() -> float:
	var total := 0.0
	for part in _parts:
		total += part.length
	return total


## Seconds from the start after which moving again ends the dodge.
func cancel_from() -> float:
	return duration() - _parts[-1].length + _parts[-1].cancel_from


func can_cancel() -> bool:
	return seconds >= cancel_from()


func is_over() -> bool:
	return seconds >= duration() - 0.0001


## Metres covered along the direction this many seconds into the dodge. Move the
## capsule by travel(now) - travel(before) each tick.
func travel(at: float) -> float:
	if _teleports:
		return distance if at >= float(_events.get(&"vanish", 0.0)) else 0.0
	var covered := 0.0
	var whole := 0.0
	var start := 0.0
	for part in _parts:
		if not part.travel.is_empty():
			covered += LocomotionMath.curve_at(part.travel, at - start)
			whole += float(part.travel[-1][1])
		start += part.length
	return distance * covered / whole if whole > 0.0 else 0.0


## Every named moment as {name: seconds from the start}.
func events() -> Dictionary:
	return _events.duplicate()


## True for a dodge that vanishes and appears somewhere else.
func teleports() -> bool:
	return _teleports


func _gather_events() -> void:
	var start := 0.0
	for part in _parts:
		_teleports = _teleports or part.teleport > 0.0
		for event: String in part.events:
			_events[StringName(event)] = start + float(part.events[event])
		start += part.length


## True between vanishing and appearing, when the body should not be drawn.
func is_hidden() -> bool:
	if not _teleports:
		return false
	return seconds >= float(_events[&"vanish"]) and seconds < float(_events[&"appear"])


func phase() -> float:
	return clampf((seconds - _clip_start) / clip.length, 0.0, 0.9999)


func advance(delta: float) -> void:
	var before := seconds
	seconds += delta
	var start := 0.0
	for part in _parts:
		if seconds >= start:
			clip = part
			_clip_start = start
		start += part.length
	for event: StringName in _events:
		var at: float = _events[event]
		if at < seconds and (at >= before or (before == 0.0 and at <= 0.0)):
			reached.emit(event)
