class_name MobSounds
extends Node3D
## What every enemy's sounds have in common: a voice name, takes named
## "mob_<voice>_<event>" in data/audio/combat_sfx.json, and one warning that fades
## out when its attack is broken off. An event without a recording stays silent.

## Every sound started, for tests and tools.
signal sound_started(key: StringName)

## Enemies of one voice that notice the hero together speak once.
const SPOT_GAP := 0.4

@export var voice: StringName

var _voices: MobVoices
## The warning or notice now sounding, and the playback that proves it is still ours.
var _tell: AudioStreamPlayer3D
var _tell_playback: AudioStreamPlayback


func _ready() -> void:
	_voices = MobVoices.shared(get_tree())


func _exit_tree() -> void:
	_cut_tell()


func key_for(event: StringName) -> StringName:
	return StringName("mob_%s_%s" % [voice, event])


func _play(event: StringName, at: Vector3, gap := 0.0, in_crowd := false) -> AudioStreamPlayer3D:
	var key := key_for(event)
	var player := _voices.play(key, at, gap, in_crowd)
	if player != null:
		sound_started.emit(key)
	return player


## For what a body does when the hero's swing lands on it. The swing lands on a
## whole pack in one tick, so these share their level between them.
func _play_struck(event: StringName, at: Vector3) -> AudioStreamPlayer3D:
	return _play(event, at, 0.0, true)


## A notice still sounding ends here: nothing of its own may cover a warning.
func _start_tell(event: StringName, at: Vector3, gap := 0.0) -> void:
	_cut_tell()
	_tell = _play(event, at, gap)
	_tell_playback = _tell.get_stream_playback() if _tell != null else null


func _cut_tell() -> void:
	# A voice that was handed to a newer sound is no longer ours to stop.
	var ours := is_instance_valid(_tell) and _tell.playing
	if ours and _tell.get_stream_playback() == _tell_playback:
		_voices.fade_out(_tell)
	_tell = null
