class_name HeroVoice
extends Node
## The hero's one mouth: efforts and pain, never words (M, 2026-12-18).
##
## Swings and dodges come from the bridge's markers, pain from the hit clips'
## "effort" marker through [method cry]. A mouth makes one sound at a time, so a
## stronger cry cuts a weaker one and a weaker one never starts over it. Each
## cry also rests before it is heard again: a man swinging an axe for a minute
## does not shout at every stroke. Takes are "hero_<voice>_<what>" in
## data/audio/combat_sfx.json.

signal cried(what: StringName)

## Weakest first.
const RANK: Array[StringName] = [&"strike", &"dodge", &"flinch", &"stagger", &"death"]
## Least seconds between two cries of one kind (PROPOSED). With the axe, about
## every third swing is heard. Two staggers close together share one cry, which
## would stutter if it began again. A death is never left out.
const REST := {&"strike": 2.2, &"dodge": 1.2, &"flinch": 1.6, &"stagger": 0.7}
## The Leap is a heave, so it has a voice. A Dash slips away with a swish of cloth
## (Design, #17): it only cuts the effort of the swing it cancels. A Blink cuts
## every cry: the hero is not there to be heard, and its crack must stay clean.
const VOICED_DODGE := &"leap"
## Height of the mouth over the feet.
const MOUTH := Vector3(0.0, 1.6, 0.0)

## Whose voice: the takes' second name part, "man" for the soldier and "woman" for the
## shieldmaiden. [HeroBreath] breathes with the same one.
@export var voice: StringName = &"man"

## Set before this enters the tree. Its Combat voices play the takes.
var bridge: AnimationSoundBridge

var _clock := 0.0
## What was cried to when it last started.
var _last: Dictionary = {}
var _now: StringName = &""
## The voice now sounding, and the playback that proves it is still ours.
var _player: AudioStreamPlayer3D
var _playback: AudioStreamPlayback


func _ready() -> void:
	bridge.event_fired.connect(_on_event)


func _physics_process(delta: float) -> void:
	_clock += delta


func key_for(what: StringName) -> StringName:
	return StringName("hero_%s_%s" % [voice, what])


## Lets out a cry unless a stronger one has the mouth or this one still rests.
## Returns true when it is heard.
func cry(what: StringName) -> bool:
	var rank := RANK.find(what)
	if rank < 0 or _clock - float(_last.get(what, -INF)) < float(REST.get(what, 0.0)):
		return false
	if is_sounding():
		if RANK.find(_now) > rank:
			return false
		_close()
	_player = bridge.combat_audio.play(key_for(what), bridge.global_position + MOUTH)
	if _player == null:
		return false
	_playback = _player.get_stream_playback()
	_now = what
	_last[what] = _clock
	cried.emit(what)
	return true


func is_sounding() -> bool:
	if not is_instance_valid(_player) or not _player.playing:
		return false
	return _player.get_stream_playback() == _playback


## Silent and rested at once, for a hero who stands up again.
func hush() -> void:
	_close()
	_last.clear()


func _close() -> void:
	if is_sounding():
		bridge.combat_audio.fade_out(_player)
	_player = null


func _on_event(event: StringName, clip: StringName, _time: float, _late: float) -> void:
	var dodge := AnimationSoundBridge.dodge_of(clip)
	if dodge != &"":
		if event != &"dodge":
			return
		if dodge == VOICED_DODGE:
			cry(&"dodge")
		elif dodge == &"blink" or _now == &"strike":
			_close()
	elif event == &"effort":
		cry(&"strike")
