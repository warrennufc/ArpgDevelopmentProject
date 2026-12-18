class_name HitAudio
extends Node3D
## Plays combat sounds on the frame a hit lands.
##
## Feed it from Gameplay's hit signal through on_hit_landed(). Each hit is
## built from layers: the weight layer ("hit_light", "hit_medium",
## "hit_heavy") plus "hit_crit" and "hit_kill" when they apply. Each sound
## key has a small pool of 3D players capped at max_voices_per_sound; when
## the pool is full the oldest voice is reused, so a crowd never piles up.

## Sound key to stream, usually an AudioStreamRandomizer from AudioMix.
@export var sounds: Dictionary = {}
## Most voices one sound key may play at once.
@export var max_voices_per_sound: int = 4
## Bus the players send to.
@export var bus: StringName = AudioMix.COMBAT

var _pools: Dictionary = {}
var _next_voice: Dictionary = {}


## Sound keys for one hit, in play order.
static func hit_layers(weight: StringName, is_crit: bool, is_kill: bool) -> Array[StringName]:
	var layers: Array[StringName] = [StringName("hit_%s" % weight)]
	if is_crit:
		layers.append(&"hit_crit")
	if is_kill:
		layers.append(&"hit_kill")
	return layers


## Entry point for the hit signal. Reads "weight", "position", "crit" and
## "kill" from the event. Returns how many layers started.
func on_hit_landed(event: Dictionary) -> int:
	var weight: StringName = StringName(event.get("weight", &"light"))
	var at: Vector3 = event.get("position", global_position if is_inside_tree() else Vector3.ZERO)
	var started := 0
	for key in hit_layers(weight, bool(event.get("crit", false)), bool(event.get("kill", false))):
		if play(key, at) != null:
			started += 1
	return started


## Plays one sound key at a world position. Returns the player used, or
## null when the key has no stream.
func play(key: StringName, at: Vector3) -> AudioStreamPlayer3D:
	var stream: AudioStream = sounds.get(key)
	if stream == null:
		return null
	var player := _take_voice(key, stream)
	if player.is_inside_tree():
		player.global_position = at
	else:
		player.position = at
	player.play()
	return player


## Number of players created for a key (never above max_voices_per_sound).
func voice_count(key: StringName) -> int:
	return (_pools.get(key, []) as Array).size()


func _take_voice(key: StringName, stream: AudioStream) -> AudioStreamPlayer3D:
	var pool: Array = _pools.get(key, [])
	_pools[key] = pool
	for player: AudioStreamPlayer3D in pool:
		if not player.playing:
			return player
	if pool.size() < maxi(max_voices_per_sound, 1):
		var player := AudioStreamPlayer3D.new()
		player.name = "%s_%d" % [key, pool.size()]
		player.stream = stream
		player.bus = bus
		add_child(player)
		pool.append(player)
		return player
	var index: int = _next_voice.get(key, 0) % pool.size()
	_next_voice[key] = index + 1
	var oldest: AudioStreamPlayer3D = pool[index]
	oldest.stop()
	return oldest
