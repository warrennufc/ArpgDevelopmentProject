class_name HitAudio
extends Node3D
## Plays combat sounds on the frame a hit lands.
##
## Feed it from Gameplay's hit signal through on_hit_landed(). Each hit is
## built from layers: the weight layer ("hit_light", "hit_medium",
## "hit_heavy") plus "hit_crit" and "hit_kill" when they apply. A hit that
## names its weapon plays "impact_<weapon>" instead of the weight layer, when
## that sound exists. The combat set has no "hit_kill": the enemy's own death is
## the kill's sound (spec 0008). AnimationSoundBridge plays through the same pools. Each sound
## key has a small pool of 3D players capped at voice_limit(); when
## the pool is full the voice that started longest ago is reused, so a crowd
## never piles up and the newest impact is never the one cut.
##
## One swing through a crowd lands on every enemy in the same tick. Four axe hits
## at once measured 7 dB louder than one and peaked over full scale, so sounds a
## swing multiplies go through play_in_crowd(): each further start of a key in a
## tick is softer, and none of them takes the voice of one that started in that
## same tick.

## Gameplay's AttackData.weight enum order (LIGHT, MEDIUM, HEAVY).
const WEIGHTS: Array[StringName] = [&"light", &"medium", &"heavy"]

## Voices run after everything that may play a sound in a tick, so the sound
## starts in that same tick instead of the next one.
const VOICE_PRIORITY := 1000

## Seconds in which a sound that is cut short fades out: too short to hear as
## a tail, long enough not to click. PROPOSED (Design, PR 154).
const CUT_FADE := 0.05

## Sound key to stream, usually an AudioStreamRandomizer from AudioMix.
@export var sounds: Dictionary = {}
## Most voices one sound key may play at once.
@export var max_voices_per_sound: int = 4
## Sound key to its own cap, for a sound that must not be cut by its like.
@export var voice_limits: Dictionary = {}
## Bus the players send to.
@export var bus: StringName = AudioMix.COMBAT
## Distance in metres at which a voice plays at full volume. The orthographic
## game camera sits 40 m back at any zoom, so depth on screen must not turn a
## sound down: this keeps 34 to 46 m within about 3 dB.
@export var unit_size: float = 40.0
## Beyond this distance a voice is silent. Godot also fades linearly towards
## it, so it stays far beyond the camera (60 m cost 12 dB at 40 m).
@export var max_distance: float = 400.0
## Distance low-pass cutoff. Godot's 5 kHz default strips the transient that
## carries a hit with 0 ms hit-stop, so it stays fully open.
@export var attenuation_cutoff_hz: float = 20500.0

## In play_in_crowd(), each further start of one key in the same tick is this
## much softer than the one before it: four hits are then about 2 dB louder than
## one. PROPOSED, to set by ear (#103).
@export var crowd_step_db: float = 4.0
## Seconds from a key's first start in which further ones count as the same crowd.
## 0 means the same tick, for a swing. A skill's blast or volley takes longer to
## cross a pack (SfxBank).
@export var crowd_seconds: float = 0.0

## Sound key to its players, kept in start order: the front started
## longest ago, the back most recently.
var _pools: Dictionary = {}
## Voice to the tween that is fading it out.
var _fades: Dictionary = {}
## Sound key to its crowd now: the tick it began in, and how often play_in_crowd() has
## started the key since.
var _crowds: Dictionary[StringName, Vector2i] = {}


## Weight name for an event weight given as Gameplay's int enum or as a
## name. Unknown values fall back to light so a hit is never silent.
static func weight_name(weight: Variant) -> StringName:
	if weight is int:
		return WEIGHTS[clampi(weight, 0, WEIGHTS.size() - 1)]
	var named := StringName(str(weight).to_lower())
	return named if named in WEIGHTS else WEIGHTS[0]


## Sound keys for one hit, in play order.
static func hit_layers(weight: StringName, is_crit: bool, is_kill: bool) -> Array[StringName]:
	var layers: Array[StringName] = [StringName("hit_%s" % weight)]
	if is_crit:
		layers.append(&"hit_crit")
	if is_kill:
		layers.append(&"hit_kill")
	return layers


## Entry point for the hit signal. Reads "weight", "position", "crit", "kill"
## and the optional "weapon" from the event. Returns how many layers started.
func on_hit_landed(event: Dictionary) -> int:
	var weight := weight_name(event.get("weight", &"light"))
	var at: Vector3 = event.get("position", global_position if is_inside_tree() else Vector3.ZERO)
	var started := 0
	var layers := hit_layers(weight, bool(event.get("crit", false)), bool(event.get("kill", false)))
	var impact := StringName("impact_%s" % event.get("weapon", ""))
	if sounds.get(impact) != null:
		layers[0] = impact
	for key in layers:
		if play_in_crowd(key, at) != null:
			started += 1
	return started


## Most voices this key may play at once.
func voice_limit(key: StringName) -> int:
	return maxi(voice_limits.get(key, max_voices_per_sound), 1)


## Creates voices ahead of time for every key, so the first hit does not pay
## for adding nodes to the scene.
func prewarm(voices_per_sound: int = 2) -> void:
	for key: StringName in sounds:
		if sounds[key] == null:
			continue
		var pool: Array = _pools.get_or_add(key, [])
		while pool.size() < clampi(voices_per_sound, 0, voice_limit(key)):
			pool.append(_add_voice(key, pool.size()))
			pool[-1].stream = sounds[key]


## Plays one sound key at a world position, volume_db louder or softer than its
## takes. Returns the player used, or null when the key has no stream.
func play(
	key: StringName, at: Vector3, pitch: float = 1.0, volume_db: float = 0.0
) -> AudioStreamPlayer3D:
	var stream: AudioStream = sounds.get(key)
	if stream == null:
		return null
	var player := _take_voice(key, stream)
	if player.is_inside_tree():
		player.global_position = at
	else:
		player.position = at
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()
	return player


## play() for a sound that one swing starts once for every enemy it lands on.
## The first start in a tick (or in crowd_seconds) is at full level, each further one
## crowd_step_db softer. Null as well once the key has started voice_limit() times in
## that time: one more would cut the first, which is the loudest.
func play_in_crowd(
	key: StringName, at: Vector3, pitch: float = 1.0, volume_db: float = 0.0
) -> AudioStreamPlayer3D:
	if sounds.get(key) == null:
		return null
	var tick := Engine.get_physics_frames()
	var crowd: Vector2i = _crowds.get(key, Vector2i(tick, 0))
	if tick - crowd.x >= maxi(roundi(crowd_seconds * Engine.physics_ticks_per_second), 1):
		crowd = Vector2i(tick, 0)
	if crowd.y >= voice_limit(key):
		return null
	_crowds[key] = crowd + Vector2i(0, 1)
	return play(key, at, pitch, volume_db - crowd.y * crowd_step_db)


## Fades a playing voice out and stops it. It is free for reuse at once.
func fade_out(voice: AudioStreamPlayer3D, seconds: float = CUT_FADE) -> void:
	if not voice.is_inside_tree():
		voice.stop()
		return
	_end_fade(voice)
	var fade := voice.create_tween()
	fade.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fade.tween_property(voice, ^"volume_linear", 0.0, seconds)
	fade.tween_callback(voice.stop)
	_fades[voice] = fade


## Number of players created for a key (never above voice_limit()).
func voice_count(key: StringName) -> int:
	return (_pools.get(key, []) as Array).size()


func _take_voice(key: StringName, stream: AudioStream) -> AudioStreamPlayer3D:
	var pool: Array = _pools.get(key, [])
	_pools[key] = pool
	var player: AudioStreamPlayer3D = null
	for candidate: AudioStreamPlayer3D in pool:
		if not candidate.playing:
			player = candidate
			break
	if player == null and pool.size() < voice_limit(key):
		player = _add_voice(key, pool.size())
	elif player == null:
		# Pool full and all busy: steal the voice that started longest ago.
		player = pool[0]
		player.stop()
	_end_fade(player)
	# Set every time so a swapped sounds[key] is heard on pooled voices too.
	player.stream = stream
	# Move the voice to the back so the pool stays in start order.
	pool.erase(player)
	pool.append(player)
	return player


func _end_fade(voice: AudioStreamPlayer3D) -> void:
	if _fades.has(voice):
		(_fades[voice] as Tween).kill()
		_fades.erase(voice)
		voice.volume_db = 0.0


func _add_voice(key: StringName, index: int) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = "%s_%d" % [key, index]
	player.bus = bus
	player.unit_size = unit_size
	player.max_distance = max_distance
	player.attenuation_filter_cutoff_hz = attenuation_cutoff_hz
	AudioMix.start_at_full_level(player)
	# A 3D voice starts in its own physics step. Being in the tick already,
	# and last in it, is what makes that the tick play() was called in.
	player.process_physics_priority = VOICE_PRIORITY
	player.set_physics_process(true)
	add_child(player)
	return player
