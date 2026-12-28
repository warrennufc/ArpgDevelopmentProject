class_name HeroBreath
extends Node
## The breath you hear, on the same clock as the breath you see.
##
## Every in- and out-breath of the [BreathCycle] starts one take, through the nose
## or the mouth as the clock says. A rested hero is silent; he is heard from
## [constant HEARD_FROM] on, louder the more spent he is, and fades back to silence
## as he recovers. He has one mouth, so a cry of [HeroVoice] is the out-breath: it
## cuts the breath sounding, and the clock and its cloud go on from there. Takes
## are "hero_<voice>_breath_<way>" in data/audio/combat_sfx.json.

signal breathed(key: StringName)

## Exertion (0 to 1) below which he is not heard (PROPOSED).
const HEARD_FROM := 0.12
## Exertion from which he is as loud as he gets: dodging, running and swinging in one
## fight (PROPOSED). A plain run, or swinging on the spot, settles at about 0.5.
const LOUDEST_FROM := 0.7
## dB under the takes' own level when only just heard, rising evenly to 0 (PROPOSED).
const QUIETEST_DB := -12.0

## The breathing clock, from the hero's [BreathEmitter]. Set before this enters the tree.
var cycle: BreathCycle
## The one mouth, and through its bridge the voices to play on. Set before this
## enters the tree.
var mouth: HeroVoice

## The voice now sounding, and the playback that proves it is still ours.
var _player: AudioStreamPlayer3D
var _playback: AudioStreamPlayback


func _ready() -> void:
	cycle.inhale_started.connect(_on_breath.bind(&"in"))
	cycle.exhale_started.connect(_on_breath.bind(&"out"))
	mouth.cried.connect(_on_cried)


func _process(_delta: float) -> void:
	if cycle.held:
		hush()


## dB to turn a take by at this exertion, or -INF when he is not heard at all.
static func level_db(exertion: float) -> float:
	if exertion < HEARD_FROM:
		return -INF
	return lerpf(
		QUIETEST_DB, 0.0, inverse_lerp(HEARD_FROM, LOUDEST_FROM, minf(exertion, LOUDEST_FROM))
	)


func key_for(way: StringName, through_mouth: bool) -> StringName:
	return StringName("hero_%s_breath_%s%s" % [mouth.voice, "" if through_mouth else "nose_", way])


func is_sounding() -> bool:
	if not is_instance_valid(_player) or not _player.playing:
		return false
	return _player.get_stream_playback() == _playback


## Ends the breath now sounding with a short fade.
func hush() -> void:
	if is_sounding():
		mouth.bridge.combat_audio.fade_out(_player)
	_player = null


func _on_cried(_what: StringName) -> void:
	hush()
	cycle.breathe_out()


func _on_breath(through_mouth: bool, _depth: float, way: StringName) -> void:
	var level := level_db(cycle.exertion)
	if level == -INF or mouth.is_sounding():
		return
	hush()
	var key := key_for(way, through_mouth)
	_player = mouth.bridge.combat_audio.play(key, mouth.bridge.global_position + HeroVoice.MOUTH)
	if _player == null:
		return
	_player.volume_db = level
	_playback = _player.get_stream_playback()
	breathed.emit(key)
