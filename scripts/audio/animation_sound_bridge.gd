class_name AnimationSoundBridge
extends Node3D
## Plays a character's sounds from the markers inside its animation clips.
##
## Put it under the character and point animation_player at its player (or give
## it another ClipSource). Every physics tick, after the animation has moved,
## it fires each marker the heaviest clip crossed since the last tick, once.
## Marker names: docs/audio/combat-sound-events.md. SoundEventTable puts them
## on imported clips.
##
## - Loops, any speed and backwards playback are followed; a loop shorter than
##   a tick fires each marker once per tick.
## - A seek does not fire what it skipped, only a marker it lands on exactly. A
##   jump to within a tick of the start counts as the clip starting again.
## - A clip that runs out inside a tick still fires its last markers.
## - Lighter clips of a blend are followed in silence, so a walk-to-run blend
##   never doubles steps and never replays markers when the weights swap.
##
## Not followed: ping-pong loops and AnimationPlayer sections.

## Every marker the bridge fires, also the ones without a sound (contact).
## late is how long ago, in game seconds, the clip passed the marker.
signal event_fired(event: StringName, clip: StringName, marker_time: float, late: float)
## Every sound started, with the marker it came from.
signal sound_started(key: StringName, event: StringName)

## Runs after the animation (priority 0) and before the voices.
const PRIORITY := 100
## Events whose sound depends on the ground.
const GROUND_EVENTS: Array[StringName] = [&"foot:l", &"foot:r", &"scuff:l", &"scuff:r", &"land"]
## A marker counts as reached this many seconds early. Marker times are rounded
## and positions add up in floats, so one that falls on a tick would otherwise
## be missed by microseconds and heard a whole tick late.
const EARLY := 0.0005
const HEAVY_PITCH := 0.92
## Seconds after a walk or run becomes the heard clip in which its steps stay
## silent: the hero is still blending out of the last pose, and tapping move
## would click the marker at the clip's start over and over.
const STEP_SETTLE := 0.1
## The same foot is not heard again within this many seconds, or within this
## share of the loop when it plays faster.
const FOOT_REPEAT := 0.25
const FOOT_REPEAT_SHARE := 0.4
## A swing's sound follows the speed of its clip, inside these pitches.
const SWING_PITCH := Vector2(0.85, 1.3)
## Bone an event happens at; every other event is at the hips.
const EVENT_BONE := {
	&"foot:l": &"LeftFoot",
	&"scuff:l": &"LeftFoot",
	&"foot:r": &"RightFoot",
	&"scuff:r": &"RightFoot",
}
const BODY_BONE := &"Hips"
## Weapon a clip is about, by the start of its name, when it is not the main
## weapon in the hero's hand.
## The sparth jab is a blunt thrust with the butt, so it sounds like the shield.
const CLIP_WEAPON := {"shield_": &"targe", "twohand_jab": &"targe"}
## Dodge a clip belongs to, by the start of its name.
const CLIP_DODGE := {"leap_": &"leap", "dash_": &"dash", "blink_": &"blink"}
## Second sound when a dodge ends.
const LAND_LAYER := {&"leap": &"dodge_leap_land", &"dash": &"dodge_dash_settle"}
## Events with one sound whatever the clip, weapon or ground.
## Not listed because they play nothing here: contact, whose hit comes from
## HitAudio.on_hit_landed on the same tick, and effort, breath, grip and vocal,
## which have no recordings in the manifest yet.
const FIXED_KEYS := {
	&"body:fall": &"body_fall",
	&"bow:draw": &"bow_draw",
	&"bow:release": &"bow_release",
	&"cast": &"cast_wand",
}


## The sound markers of one animation, in time order; times are EARLY.
class Track:
	var times := PackedFloat64Array()
	var marked := PackedFloat64Array()
	var events: Array[StringName] = []
	var last := 0.0
	var speed := 0.0
	var tick := -10
	## Loop length in clip seconds, 0 for a clip that plays once.
	var cycle := 0.0


@export var animation_player: AnimationPlayer
## Places each sound at the foot or body that makes it, and reads the ground
## there. A clip can carry the body metres from its node. Optional.
@export var skeleton: Skeleton3D
## Weapon in the hero's hand: axe, axe_2h, sparth, skean, targe, bow, wand.
@export var weapon: StringName = &"axe"
## Dodge used by clips that do not name one, such as roll: leap, dash, blink.
@export var dodge_type: StringName = &"dash"
## Gait per clip name: walk, run, heavy_walk or heavy_run. A clip that is not
## listed is read from its name; an attack or dodge steps like a run.
@export var gait_by_clip: Dictionary = {}
## 0 is dry, 1 soaked. Rain from the climate layer goes here.
@export_range(0.0, 1.0) var wetness: float = 0.0
## The same event again within this many seconds is not heard twice.
@export var min_repeat: float = 0.06
## Makes the player advance on physics ticks. Turning this off lets a sound be
## up to a render frame late.
@export var animate_on_physics_ticks: bool = true

## Pools for the Combat and World buses. Set them before the bridge enters the
## tree to share them; otherwise it makes its own.
var combat_audio: HitAudio
var world_audio: HitAudio
var probe: SurfaceProbe
var source: ClipSource
var sfx: CombatSfx

var _tracks: Dictionary = {}
var _tick := 0
var _clock := 0.0
var _dominant: Animation
var _dominant_name: StringName = &""
var _dominant_since := 0.0
var _last_heard: Dictionary = {}


func _ready() -> void:
	process_physics_priority = PRIORITY
	if sfx == null:
		sfx = CombatSfx.new()
	if combat_audio == null:
		combat_audio = _make_pool(AudioMix.COMBAT)
	if world_audio == null:
		world_audio = _make_pool(AudioMix.WORLD)
	if probe == null:
		probe = SurfaceProbe.new()
		add_child(probe)
	if source == null and animation_player != null:
		if animate_on_physics_ticks:
			animation_player.callback_mode_process = (
				AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
			)
		source = AnimationPlayerClipSource.new(animation_player)


func _physics_process(delta: float) -> void:
	tick(delta)


## One step. The game calls it through _physics_process; tests call it directly.
func tick(delta: float) -> void:
	_clock += delta
	if source == null:
		return
	_tick += 1
	source.update()
	var heaviest := _heaviest()
	var next: Animation = null if heaviest < 0 else source.animation(heaviest)
	if _dominant != null and _dominant != next:
		_finish_dominant(delta)
	if next != _dominant:
		_dominant_since = _clock
	for i in source.count():
		_follow(i, delta, i == heaviest)
	_dominant = next
	_dominant_name = &"" if heaviest < 0 else source.clip_name(heaviest)


## Drops the cached markers. Call it after changing a clip's markers.
func clear_marker_cache() -> void:
	_tracks.clear()


## Sound keys for an event, in play order. Empty when it has no sound.
func keys_for(event: StringName, clip: StringName, surface: StringName) -> Array[StringName]:
	var dodge := _by_prefix(CLIP_DODGE, clip, &"")
	var keys: Array[StringName] = []
	if FIXED_KEYS.has(event):
		keys.append(FIXED_KEYS[event])
	match event:
		&"foot:l", &"foot:r":
			var gait := "run" if String(gait_for(clip)).ends_with("run") else "walk"
			keys.append(StringName("foot_%s_%s" % [surface, gait]))
		&"scuff:l", &"scuff:r":
			keys.append(StringName("scuff_%s" % surface))
		&"land":
			# A dash brakes on its feet; everything else comes down on them.
			keys.append(StringName(("scuff_%s" if dodge == &"dash" else "land_%s") % surface))
			if LAND_LAYER.has(dodge):
				keys.append(LAND_LAYER[dodge])
		&"cloth":
			keys.append(_cloth_key(clip))
		&"whoosh":
			keys.append(StringName("whoosh_%s" % _by_prefix(CLIP_WEAPON, clip, weapon)))
		&"dodge":
			keys.append(_dodge_key(dodge if dodge != &"" else dodge_type, clip))
	return keys


## walk, run, heavy_walk or heavy_run.
func gait_for(clip: StringName) -> StringName:
	if gait_by_clip.has(clip):
		return StringName(str(gait_by_clip[clip]))
	var named := String(clip)
	if named.begins_with("walk"):
		return &"heavy_walk" if named.contains("heavy") else &"walk"
	if named.begins_with("run") or named.begins_with("jog"):
		return &"heavy_run" if named.contains("heavy") else &"run"
	return &"run"


## Where an event happens: under its bone, at the height the character stands.
func position_of(event: StringName) -> Vector3:
	if skeleton == null:
		return global_position
	var bone := skeleton.find_bone(EVENT_BONE.get(event, BODY_BONE))
	if bone < 0:
		return global_position
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	return Vector3(at.x, global_position.y, at.z)


func _heaviest() -> int:
	var best := -1
	var best_weight := 0.0
	for i in source.count():
		var weight := source.weight(i)
		var tie := is_equal_approx(weight, best_weight) and source.animation(i) == _dominant
		if weight > 0.0 and (weight > best_weight or tie):
			best = i
			best_weight = weight
	return best


## The clip that was heard last tick may have run out since then, with another
## clip already playing: its last markers still count.
func _finish_dominant(delta: float) -> void:
	for i in source.count():
		if source.animation(i) == _dominant:
			return
	var track := _track_for(_dominant)
	var reached := track.last + track.speed * delta
	if _dominant.loop_mode != Animation.LOOP_NONE or track.tick != _tick - 1:
		return
	if track.speed > 0.0 and reached >= _dominant.length:
		_fire_span(track, track.last, _dominant.length, false, 0.0, _dominant_name)
	elif track.speed < 0.0 and reached <= 0.0:
		_fire_span(track, track.last, 0.0, false, 0.0, _dominant_name)


func _follow(index: int, delta: float, heard: bool) -> void:
	var animation := source.animation(index)
	var track := _track_for(animation)
	var clip := source.clip_name(index)
	var position := source.position(index)
	var length := animation.length
	var continued := track.tick == _tick - 1 and not source.restarted(index)
	# A clip that stopped inside this tick still moved at its old speed.
	var speed := source.speed(index)
	if speed == 0.0 and continued:
		speed = track.speed
	var direction := -1.0 if speed < 0.0 else 1.0
	var expected := absf(speed) * delta
	var allowed := expected + source.slack(delta) * absf(speed)
	var step := (position - track.last) * direction
	var loops := animation.loop_mode != Animation.LOOP_NONE and length > 0.0
	if loops:
		step = fposmod(step, length)
		if is_equal_approx(step, length):
			step = 0.0

	track.speed = speed
	if not heard:
		pass
	elif loops and expected >= length:
		_fire_span(track, 0.0, length, true, 0.0, clip)
	elif continued and step >= 0.0 and step <= allowed + 0.000001:
		_fire_step(track, position, step, direction, length, clip)
	else:
		var start := 0.0 if direction > 0.0 else length
		var near_start := absf(position - start) <= allowed
		var from := start if near_start else position - EARLY * direction
		_fire_span(track, from, position, true, 0.0, clip)
	track.last = position
	track.speed = source.speed(index)
	track.tick = _tick


## Fires what a normal step crossed: (last, position], through the loop point.
func _fire_step(
	track: Track, position: float, step: float, direction: float, length: float, clip: StringName
) -> void:
	if step <= 0.0:
		return
	var wrapped := (position - track.last) * direction < 0.0
	if not wrapped:
		_fire_span(track, track.last, position, false, 0.0, clip)
	elif direction > 0.0:
		_fire_span(track, track.last, length, false, position, clip)
		_fire_span(track, 0.0, position, true, 0.0, clip)
	else:
		_fire_span(track, track.last, 0.0, false, length - position, clip)
		_fire_span(track, length, position, true, 0.0, clip)


## Fires the markers between two clip times, in playing order. since_end is
## how far the clip has moved on past the span's end.
func _fire_span(
	track: Track, from: float, to: float, include_from: bool, since_end: float, clip: StringName
) -> void:
	var count := track.times.size()
	var backwards := to < from
	var rate := maxf(absf(track.speed), 0.001)
	for n in count:
		var i := count - 1 - n if backwards else n
		var time := track.times[i]
		var inside := (time <= from and time >= to) if backwards else (time >= from and time <= to)
		if inside and (include_from or time != from):
			var late := (absf(to - time) + since_end) / rate - EARLY
			_fire(track, i, clip, maxf(late, 0.0))


func _fire(track: Track, index: int, clip: StringName, late: float) -> void:
	var event := track.events[index]
	event_fired.emit(event, clip, track.marked[index], late)
	var heard_at: float = _last_heard.get(event, -INF)
	if _clock - heard_at < _quiet_time(event, track):
		return
	if event.begins_with("foot:") and track.cycle > 0.0 and _clock - _dominant_since < STEP_SETTLE:
		return
	_last_heard[event] = _clock
	if combat_audio == null:
		return
	var at := position_of(event)
	var surface := SurfaceProbe.DEFAULT
	if event in GROUND_EVENTS and probe != null:
		surface = SurfaceProbe.sound_surface(probe.surface_at(at), wetness >= 0.5)
	var pitch := 1.0
	if event.begins_with("foot:") and String(gait_for(clip)).begins_with("heavy"):
		pitch = HEAVY_PITCH
	elif event == &"whoosh":
		pitch = clampf(absf(track.speed), SWING_PITCH.x, SWING_PITCH.y)
	for key in keys_for(event, clip, surface):
		var pool := world_audio if sfx.bus_for(key) == AudioMix.WORLD else combat_audio
		if pool.play(key, at, pitch) != null:
			sound_started.emit(key, event)


## Seconds in which the same event is not heard twice.
func _quiet_time(event: StringName, track: Track) -> float:
	if track.cycle <= 0.0 or not event.begins_with("foot:"):
		return min_repeat
	var share := FOOT_REPEAT_SHARE * track.cycle / maxf(absf(track.speed), 0.001)
	return maxf(minf(FOOT_REPEAT, share), min_repeat)


func _track_for(animation: Animation) -> Track:
	var track: Track = _tracks.get(animation)
	if track == null:
		track = Track.new()
		if animation.loop_mode != Animation.LOOP_NONE:
			track.cycle = animation.length
		for marker in animation.get_marker_names():
			var event := SoundEventTable.event_name(marker)
			if event in SoundEventTable.EVENTS:
				var time := animation.get_marker_time(marker)
				track.marked.append(time)
				track.times.append(maxf(time - EARLY, 0.0))
				track.events.append(event)
		_tracks[animation] = track
	return track


func _make_pool(bus: StringName) -> HitAudio:
	var pool := HitAudio.new()
	pool.name = "%sVoices" % bus
	pool.bus = bus
	pool.sounds = sfx.sounds_for_bus(bus)
	add_child(pool)
	pool.prewarm()
	return pool


func _cloth_key(clip: StringName) -> StringName:
	var named := String(clip)
	if named.begins_with("walk") or named.begins_with("idle"):
		return &"cloth_rags_walk"
	if named.begins_with("run") or named.begins_with("jog"):
		return &"cloth_rags_run"
	return &"cloth_rags_burst"


func _dodge_key(dodge: StringName, clip: StringName) -> StringName:
	match dodge:
		&"leap":
			return &"dodge_leap_push"
		&"blink":
			return &"dodge_blink_in" if clip == &"blink_in" else &"dodge_blink_out"
	return &"dodge_dash_rush"


static func _by_prefix(table: Dictionary, clip: StringName, fallback: StringName) -> StringName:
	for prefix: String in table:
		if clip.begins_with(prefix):
			return table[prefix]
	return fallback
