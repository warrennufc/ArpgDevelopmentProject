class_name MobSounds
extends Node3D
## What every enemy's sounds have in common: a voice name, takes named
## "mob_<voice>_<event>" in data/audio/combat_sfx.json, and one warning that fades
## out when its attack is broken off. An event without a recording stays silent.

## Every sound started, for tests and tools.
signal sound_started(key: StringName)

@export var voice: StringName

var _voices: MobVoices
## The wind-up now sounding, and the playback that proves it is still ours.
var _tell: AudioStreamPlayer3D
var _tell_playback: AudioStreamPlayback


func _ready() -> void:
	_voices = MobVoices.shared(get_tree())


func _exit_tree() -> void:
	_cut_tell()


func key_for(event: StringName) -> StringName:
	return StringName("mob_%s_%s" % [voice, event])


func _play(event: StringName, at: Vector3, gap := 0.0) -> AudioStreamPlayer3D:
	var key := key_for(event)
	var player := _voices.play(key, at, gap)
	if player != null:
		sound_started.emit(key)
	return player


func _start_tell(event: StringName, at: Vector3) -> void:
	_tell = _play(event, at)
	_tell_playback = _tell.get_stream_playback() if _tell != null else null


func _cut_tell() -> void:
	# A voice that was handed to a newer sound is no longer ours to stop.
	var ours := is_instance_valid(_tell) and _tell.playing
	if ours and _tell.get_stream_playback() == _tell_playback:
		_voices.fade_out(_tell)
	_tell = null
