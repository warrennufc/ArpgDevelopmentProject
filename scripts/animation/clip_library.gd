class_name ClipLibrary
extends RefCounted
## A clip .glb plus the .clips.json beside it. Godot drops the loop flags and
## speeds stored in a .glb, so everything about a clip is read from the json.

const LEFT := 0
const RIGHT := 1


## One clip and what the json says about it.
class Clip:
	var name: StringName
	var animation: Animation
	var length := 0.0
	var loop := false
	var native_speed := 0.0
	## Degrees clockwise from forward that the clip travels; NAN if it doesn't.
	var direction := NAN
	## Empty for the normal gait; styled loops are only played on request.
	var style := &""
	## Planted windows per foot as phases: [[start, end], ...], left then right.
	var contacts: Array = [[], []]
	var travel: Array = []
	## Metres the capsule jumps at the "vanish" event (0 for clips that travel).
	var teleport := 0.0
	var events: Dictionary = {}
	var cancel_from := 0.0
	## Seconds to the blow of an attack, and where along the haft the right fist is
	## in every frame (60 a second). Empty when it never slides.
	var contact := 0.0
	var grip := PackedFloat32Array()
	var tracks: Dictionary = {}
	## For arms laid over other clips: the bones it moves. Godot's import gives every other
	## bone a track too, which holds its rest pose.
	var bones := PackedStringArray()
	## For a breath laid on other poses: the bones it moves, and how much later than
	## the lungs each of them is full, in phase.
	var lags: Dictionary = {}

	## Planted window of one foot as (start, length); length 0 if there is none.
	func window(foot: int) -> Vector2:
		var windows: Array = contacts[foot]
		if windows.is_empty():
			return Vector2.ZERO
		return Vector2(windows[0][0], float(windows[0][1]) - float(windows[0][0]))

	## Share of the clip from phase until this foot lands next; INF if never.
	func until_landing(foot: int, phase: float) -> float:
		for w: Array in contacts[foot]:
			if float(w[0]) > phase:
				return float(w[0]) - phase
		return INF

	func is_planted(foot: int, phase: float) -> bool:
		for w: Array in contacts[foot]:
			if LocomotionMath.in_window(phase, w[0], float(w[1]) - float(w[0])):
				return true
		return false


var clips: Dictionary = {}


## Loads a library from the project (res://) or from any file on disk.
static func open(path: String) -> ClipLibrary:
	var library := ClipLibrary.new()
	library.add(path)
	return library


## Adds the clips of another .glb, replacing clips with the same name.
func add(path: String) -> bool:
	var scene := load_scene(path)
	if scene == null:
		return false
	var info := read_json(path.get_basename() + ".clips.json")
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		for clip_name in player.get_animation_list():
			var clip := _clip(clip_name, player.get_animation(clip_name), info.get(clip_name, {}))
			clips[clip.name] = clip
	scene.free()
	return true


func has(clip: StringName) -> bool:
	return clips.has(clip)


func clip(clip_name: StringName) -> Clip:
	return clips.get(clip_name)


## The travelling loops of one style, slowest first. The normal gait has no style:
## styled loops (heavy and the like) would sit between its walk and its run.
func loops(style := &"") -> Array[Clip]:
	var found: Array[Clip] = []
	for c: Clip in clips.values():
		if c.loop and c.native_speed > 0.3 and not is_nan(c.direction) and c.style == style:
			found.append(c)
	found.sort_custom(func(a: Clip, b: Clip) -> bool: return a.native_speed < b.native_speed)
	return found


## Lays the arms of one clip over another, in step: phase for phase. The bones the
## arms clip names are replaced, the rest stays as it was.
func lay_over(clip_name: StringName, arms_name: StringName) -> void:
	var under: Clip = clips[clip_name]
	var arms: Clip = clips[arms_name]
	# Imported animations are shared, so the change goes into a copy.
	under.animation = under.animation.duplicate(true)
	var frames := maxi(roundi(under.length * 60.0), 1)
	for bone in arms.bones:
		var track: int = under.tracks.get(bone, -1)
		if track < 0:
			track = under.animation.add_track(Animation.TYPE_ROTATION_3D)
			var path := arms.animation.track_get_path(arms.tracks[bone])
			under.animation.track_set_path(track, path)
			under.tracks[bone] = track
		for key in range(under.animation.track_get_key_count(track) - 1, -1, -1):
			under.animation.track_remove_key(track, key)
		for i in frames + 1:
			var share := float(i) / frames
			var turn := arms.animation.rotation_track_interpolate(
				arms.tracks[bone], share * arms.length
			)
			under.animation.rotation_track_insert_key(track, share * under.length, turn)


static func load_scene(path: String) -> Node:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return (load(path) as PackedScene).instantiate()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("Cannot load %s" % path)
		return null
	return document.generate_scene(state, 60.0)


static func read_json(path: String) -> Dictionary:
	if path.begins_with("res://") and ResourceLoader.exists(path):
		return (load(path) as JSON).data
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func _clip(clip_name: String, animation: Animation, info: Dictionary) -> Clip:
	var c := Clip.new()
	c.name = clip_name
	c.animation = animation
	c.length = maxf(animation.length, 0.001)
	c.loop = info.get("loop", false)
	animation.loop_mode = Animation.LOOP_LINEAR if c.loop else Animation.LOOP_NONE
	c.native_speed = _number(info.get("native_speed"), 0.0)
	c.direction = _number(info.get("direction"), NAN)
	c.bones = PackedStringArray(info.get("bones", []))
	c.lags = info.get("lags", {})
	c.style = StringName(str(info.get("style", "")))
	var contacts: Dictionary = info.get("contacts", {})
	c.contacts = [contacts.get("left", []), contacts.get("right", [])]
	var plants: Dictionary = info.get("plants", {})
	if not plants.is_empty():
		# One-shot clips give their planted times in seconds.
		c.contacts = [_phases(plants, "left", c.length), _phases(plants, "right", c.length)]
	c.travel = info.get("travel", [])
	c.teleport = _number(info.get("teleport"), 0.0)
	c.events = info.get("events", {})
	c.cancel_from = _number(info.get("cancel_from"), c.length)
	c.contact = _number(info.get("contact"), 0.0)
	c.grip = PackedFloat32Array(info.get("grip_right", []))
	for track in animation.get_track_count():
		var type := animation.track_get_type(track)
		var bone := animation.track_get_path(track).get_concatenated_subnames()
		if type == Animation.TYPE_ROTATION_3D:
			c.tracks[bone] = track
		elif type == Animation.TYPE_POSITION_3D and bone == "Hips":
			c.tracks["Hips:position"] = track
	return c


static func _phases(plants: Dictionary, foot: String, length: float) -> Array:
	var windows := []
	for plant: Array in plants.get(foot, []):
		windows.append([float(plant[0]) / length, float(plant[1]) / length])
	return windows


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if value is float or value is int else fallback
