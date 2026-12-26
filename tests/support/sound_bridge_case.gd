extends "res://tests/test_case.gd"
## Shared set-up of the AnimationSoundBridge tests: a player stepped by hand, a
## bridge with silent generated sounds, and records of what fired.

const TICK := 1.0 / 60.0

var root: Node3D
var player: AnimationPlayer
var bridge: AnimationSoundBridge
## [event, clip, marker time, late, physics frame]
var fired: Array[Array] = []
var heard: Array[StringName] = []


## Clips with a position the test sets by hand, for blends and odd steps.
class FakeSource:
	extends ClipSource
	var names: Array[StringName] = []
	var clips: Array[Animation] = []
	var positions: Array[float] = []
	var speeds: Array[float] = []
	var weights: Array[float] = []

	func add(clip: StringName, new_clip: Animation, blend: float, at: float = 0.0) -> void:
		names.append(clip)
		clips.append(new_clip)
		positions.append(at)
		speeds.append(1.0)
		weights.append(blend)

	func move(delta: float) -> void:
		for i in clips.size():
			positions[i] = fposmod(positions[i] + delta * speeds[i], clips[i].length)

	func count() -> int:
		return clips.size()

	func clip_name(i: int) -> StringName:
		return names[i]

	func animation(i: int) -> Animation:
		return clips[i]

	func position(i: int) -> float:
		return positions[i]

	func speed(i: int) -> float:
		return speeds[i]

	func weight(i: int) -> float:
		return weights[i]


## Does something in the physics tick, before the bridge and the voices.
class TickProbe:
	extends Node
	var action: Callable

	func _physics_process(_delta: float) -> void:
		action.call()


func before_each() -> void:
	fired = []
	heard = []
	root = Node3D.new()
	player = AnimationPlayer.new()
	player.add_animation_library(&"", AnimationLibrary.new())
	root.add_child(player)
	bridge = AnimationSoundBridge.new()
	bridge.sfx = _tone_sfx()
	bridge.animation_player = player
	bridge.event_fired.connect(
		func(event: StringName, clip: StringName, time: float, late: float) -> void:
			fired.append([event, clip, time, late, Engine.get_physics_frames()])
	)
	bridge.sound_started.connect(func(key: StringName, _e: StringName) -> void: heard.append(key))
	root.add_child(bridge)
	tree.root.add_child(root)
	# Tests step by hand unless they switch this back on.
	bridge.set_physics_process(false)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func after_each() -> void:
	root.free()


## Every manifest key with a silent generated stream, so no takes are needed.
func _tone_sfx() -> CombatSfx:
	var sfx := CombatSfx.new()
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	# wav.data hands out a copy, so it cannot be resized in place.
	var silence := PackedByteArray()
	silence.resize(2 * wav.mix_rate)
	wav.data = silence
	for key in sfx.keys():
		sfx._streams[key] = AudioMix.make_randomizer([wav] as Array[AudioStream])
	return sfx


## A clip from {marker: time}.
func _clip(length: float, markers: Dictionary, loops := true) -> Animation:
	var animation := Animation.new()
	animation.length = length
	animation.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	for marker: String in markers:
		animation.add_marker(marker, markers[marker])
	return animation


func _add_clip(clip: StringName, animation: Animation) -> void:
	player.get_animation_library(&"").add_animation(clip, animation)


func _step(ticks: int = 1, delta: float = TICK) -> void:
	for i in ticks:
		player.advance(delta)
		bridge.tick(delta)


func _events() -> Array:
	return fired.map(func(row: Array) -> StringName: return row[0])


func _count(event: StringName) -> int:
	return _events().count(event)
