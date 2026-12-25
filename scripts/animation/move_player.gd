class_name MovePlayer
extends RefCounted
## Plays one KeyedMove at a time and hands out its channel offsets. A new move
## starts on the frame it is asked for; what the old one left fades underneath,
## so an interrupt never pops.
##
## BODY_POS comes out with the move's own pivot already worked in. Each move
## turns the body about its own point, so two can overlap and fade freely.

signal contact(move: KeyedMove)
signal finished(move: KeyedMove)

## Seconds in which a cut-off move's pose fades: the shortest, and the longest,
## for a body cut off while tipped far over. It needs time to come down.
const FADE_TIME := 0.12
const LONGEST_FADE := 0.36
const FADE_PER_DEGREE := 0.0075

var values := PackedVector3Array()
var move: KeyedMove
var time: float = 0.0
## Yaw of the blow in the creature's frame, 0 = from the front.
var heading: float = 0.0
var _left := PackedVector3Array()
var _left_time: float = FADE_TIME
var _fade_time: float = FADE_TIME


func _init() -> void:
	values.resize(MoveTrack.CHANNEL_COUNT)
	_left.resize(MoveTrack.CHANNEL_COUNT)


func play(next: KeyedMove, blow_heading: float = 0.0) -> void:
	for i in values.size():
		_left[i] = values[i]
	_left_time = 0.0
	var tipped := values[MoveTrack.Channel.BODY_ROT].length()
	_fade_time = clampf(tipped * FADE_PER_DEGREE, FADE_TIME, LONGEST_FADE)
	move = next
	time = 0.0
	heading = blow_heading


## Drops everything at once, with no fade. For a body put somewhere new.
func stop() -> void:
	move = null
	time = 0.0
	values.fill(Vector3.ZERO)
	_left_time = LONGEST_FADE


func is_playing() -> bool:
	return move != null


func is_idle() -> bool:
	return move == null and _left_time >= _fade_time


func advance(delta: float) -> void:
	if is_idle():
		return
	_left_time += delta
	var fade := 1.0 - smoothstep(0.0, _fade_time, _left_time)
	for i in values.size():
		values[i] = _left[i] * fade
	if move == null:
		return
	var before := time
	time += delta
	var turned := Vector3.ZERO
	for track in move.tracks:
		var offset := track.sample(time)
		if move.directional:
			offset = _turn(track.channel, offset)
		values[track.channel] += offset
		if track.channel == MoveTrack.Channel.BODY_ROT:
			turned = offset * deg_to_rad(1.0)
	var turn := Basis.from_euler(turned, EULER_ORDER_YXZ)
	values[MoveTrack.Channel.BODY_POS] += move.pivot - turn * move.pivot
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
