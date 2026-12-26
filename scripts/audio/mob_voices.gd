class_name MobVoices
extends Node3D
## The voices every creature on screen shares, so a pack is as loud as a pack
## and not as loud as its members added up.
##
## One pool for each bus, made on the first creature's arrival and kept for the
## whole game, so later creatures cost nothing and a sound outlives the body that
## made it. Each sound key keeps HitAudio's cap on voices, unless its manifest row
## names a higher one: a warning must never be cut short by another warning.

const GROUP_PREFIX := "mob_"

static var _shared: MobVoices

var sfx := CombatSfx.new()
var probe := SurfaceProbe.new()

## Bus to the pool that plays on it.
var _pools: Dictionary = {}
var _clock := 0.0
## Sound key to when it last started, in this node's seconds.
var _last: Dictionary = {}


## The one set of voices. It enters the tree at the end of the frame it is made in.
static func shared(tree: SceneTree) -> MobVoices:
	if not is_instance_valid(_shared):
		_shared = MobVoices.new()
		_shared.name = "MobVoices"
		tree.root.add_child.call_deferred(_shared)
	return _shared


func _init() -> void:
	add_child(probe)
	for bus: StringName in [AudioMix.COMBAT, AudioMix.WORLD]:
		var pool := HitAudio.new()
		pool.bus = bus
		for key: StringName in sfx.rows:
			if key.begins_with(GROUP_PREFIX) and sfx.bus_for(key) == bus:
				pool.sounds[key] = sfx.stream(key)
				if sfx.max_voices(key) > 0:
					pool.voice_limits[key] = sfx.max_voices(key)
		add_child(pool)
		pool.prewarm()
		_pools[bus] = pool


func _process(delta: float) -> void:
	_clock += delta


## Starts a sound. Null when the key has none, or when it last started less than
## gap seconds ago: a rush of feet is thinned out, never cut off in mid-step.
func play(key: StringName, at: Vector3, gap := 0.0) -> AudioStreamPlayer3D:
	if not is_inside_tree() or _clock - float(_last.get(key, -INF)) < gap:
		return null
	var voice := (_pools[sfx.bus_for(key)] as HitAudio).play(key, at)
	if voice != null:
		_last[key] = _clock
	return voice


func fade_out(voice: AudioStreamPlayer3D) -> void:
	(voice.get_parent() as HitAudio).fade_out(voice)
