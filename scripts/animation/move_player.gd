class_name MovePlayer
extends RefCounted
## Plays one KeyedMove at a time and hands out its channel offsets. A new move
## starts on the frame it is asked for; what the old one left fades underneath,
## so an interrupt never pops.

signal contact(move: KeyedMove)
signal finished(move: KeyedMove)

## Seconds in which a cut-off move's pose fades.
const FADE_TIME := 0.12

var values := PackedVector3Array()
var move: KeyedMove
var time: float = 0.0
## Yaw of the blow in the creature's frame, 0 = from the front.
var heading: float = 0.0
var pivot := Vector3.ZERO
var _left := PackedVector3Array()
var _left_time: float = FADE_TIME


func _init() -> void:
	values.resize(MoveTrack.CHANNEL_COUNT)
	_left.resize(MoveTrack.CHANNEL_COUNT)


func play(next: KeyedMove, blow_heading: float = 0.0) -> void:
	for i in values.size():
		_left[i] = values[i]
	_left_time = 0.0
	move = next
	time = 0.0
	heading = blow_heading
	if next:
		pivot = next.pivot


func is_playing() -> bool:
	return move != null


func is_idle() -> bool:
	return move == null and _left_time >= FADE_TIME


func advance(delta: float) -> void:
	if is_idle():
		return
	_left_time += delta
	var fade := 1.0 - smoothstep(0.0, FADE_TIME, _left_time)
	for i in values.size():
		values[i] = _left[i] * fade
	if move == null:
		return
	var before := time
	time += delta
	for track in move.tracks:
		var offset := track.sample(time)
		if move.directional:
			offset = _turn(track.channel, offset)
		values[track.channel] += offset
	var current := move
	if current.contact_time >= 0.0 and before < current.contact_time - 0.00001:
		if time >= current.contact_time - 0.00001:
			contact.emit(current)
	if time >= current.duration and before < current.duration:
		if not current.hold and move == current:
			play(null)
		finished.emit(current)


## Metres and tilts keyed for a blow from the front, turned to where it came from.
func _turn(channel: MoveTrack.Channel, offset: Vector3) -> Vector3:
	match channel:
		MoveTrack.Channel.BODY_POS, MoveTrack.Channel.SHELL_POS:
			return offset.rotated(Vector3.UP, heading)
		MoveTrack.Channel.BODY_ROT, MoveTrack.Channel.SHELL_ROT:
			return offset.rotated(Vector3.UP, heading)
	return offset
