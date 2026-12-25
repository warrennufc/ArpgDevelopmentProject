class_name HitReactions
extends SkeletonModifier3D
## Plays the hero's flinches, staggers and deaths on top of whatever animates the skeleton.
##
## Add it as a child of the hero's Skeleton3D, before any cloth simulator, and call
## [method react] on the tick a hit lands. The pose has moved in the very next drawn frame:
## there is no hit-stop and no blend-in to wait for. It runs after the AnimationPlayer or
## AnimationTree each frame, so neither needs to know about it. Clips, numbers and how to attach
## it: docs/animation/hero-hits-and-deaths.md.
##
## - LIGHT: a flinch. Additive on trunk and arms, so walking, running and attacking carry on.
## - HEAVY: a stagger. The whole body; move the hero by [method take_travel] so the feet plant.
## - KILL: a death. The whole body, held on its last frame until [method revive].
##
## A new hit restarts at once. A flinch never interrupts a stagger; nothing interrupts a death.

## A reaction began, on the frame of the hit.
signal reaction_started(clip: StringName, kind: StringName)
## A flinch or stagger ran out, or a death came to rest.
signal reaction_finished(clip: StringName)
## The clip passed one of its sound_events: effort, foot:l, foot:r, land or body:fall.
signal marker_reached(marker: StringName)

enum Weight { LIGHT, HEAVY, KILL }

const KINDS: Dictionary = {Weight.LIGHT: &"flinch", Weight.HEAVY: &"stagger", Weight.KILL: &"death"}
const VARIANTS: Array[String] = ["a", "b"]
const ARM_PARTS: Array[String] = ["Shoulder", "Arm", "Elbow", "Hand", "Wrist"]

## The skeleton-only scene with the clips.
@export var clip_scene: PackedScene = preload("res://assets/animation/hero_hits.glb")
## Their metadata. Godot's glTF import drops animation extras, so it is a file of its own.
@export var clip_data: JSON = preload("res://assets/animation/hero_hits.clips.json")
## Leaves both arms to the animation below: set it while two hands are on one weapon,
## or the two arms' own reactions would pull them off the haft.
@export var hold_arms := false
## Seconds over which the pose the hero was in (mid-run, mid-flinch) melts into the reaction.
## The reaction itself is at full strength from its first frame.
@export var melt_time: float = 0.12
## Seconds a stagger takes to hand the body back to the animation below at its end.
@export var release_time: float = 0.15

var _meta: Dictionary = {}
var _clips: Dictionary = {}
var _clip: StringName = &""
var _kind: StringName = &""
var _time := 0.0
var _fresh := false
var _finished := true
var _cancelled_at := -1.0
var _basis := Basis.IDENTITY
var _travel_taken := 0.0
var _next_marker := 0
var _flinches := 0
## Rotation (and hips position) carried over from the pose before the hit, per bone index.
var _carry: Dictionary = {}
var _carry_hips := Vector3.ZERO
## What the last pass put on each bone: full poses for full-body clips, turns for a flinch.
var _shown: Dictionary = {}
var _shown_hips := Vector3.ZERO
var _shown_flinch: Dictionary = {}


func _ready() -> void:
	_meta = clip_data.data
	_load_clips()


## Starts the reaction to one hit and returns its clip name, or &"" when the hit shows nothing
## because a stagger or death has the body. [param hero] is the hero's global transform
## (facing -Z, like Player); only its position and heading are used.
func react(hero: Transform3D, attacker_position: Vector3, weight: Weight) -> StringName:
	var kind: StringName = KINDS[weight]
	if not can_interrupt(current_kind(), kind):
		return &""
	var clip := clip_name(side_of(hero, attacker_position), weight, _flinches)
	if weight == Weight.LIGHT:
		_flinches += 1
	_start(clip, kind, hero.basis)
	return clip


## The kind playing now: &"flinch", &"stagger", &"death", or &"" when the body is free.
## A death stays until revive().
func current_kind() -> StringName:
	return &"" if _finished and _kind != &"death" else _kind


## True while a stagger or death drives the legs. A flinch never does.
func is_full_body() -> bool:
	return current_kind() in [&"stagger", &"death"]


## Lets the player break out of a stagger (a dodge, for example): the body goes back to the
## animation below over release_time. Does nothing to a flinch or a death.
func cancel_stagger() -> void:
	if current_kind() == &"stagger" and _cancelled_at < 0.0:
		_cancelled_at = _time


## Clears any reaction at once, a death included.
func revive() -> void:
	_kind = &""
	_clip = &""
	_finished = true
	_carry.clear()
	_shown_flinch.clear()


## Ground the stagger has covered since the last call, in world space. Move the hero by it every
## physics tick (move_and_collide) and the stepping feet stay where they land.
func take_travel() -> Vector3:
	if _kind != &"stagger":
		return Vector3.ZERO
	var root: Dictionary = _meta[String(_clip)]["root_travel"]
	var now := travel_at(root["by_frame"], _time)
	var step := now - _travel_taken
	_travel_taken = now
	var d: Array = root["direction"]
	return _basis * Vector3(d[0], d[1], d[2]) * step


## Metadata of a clip (duration, sound_events, root_travel...), as in hero_hits.clips.json.
func metadata(clip: StringName) -> Dictionary:
	return _meta.get(String(clip), {})


## The side of the hero a point is on: &"front", &"back", &"left" or &"right".
## Each covers 90 degrees. An attacker right on top of the hero counts as in front.
static func side_of(hero: Transform3D, point: Vector3) -> StringName:
	var to := point - hero.origin
	var ahead := -Vector3(hero.basis.z.x, 0.0, hero.basis.z.z).normalized()
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	var forward_part := ahead.dot(to)
	var right_part := right.dot(to)
	if absf(forward_part) >= absf(right_part):
		return &"front" if forward_part >= 0.0 else &"back"
	return &"right" if right_part > 0.0 else &"left"


## The clip for a hit; flinches take turns between their variants.
static func clip_name(side: StringName, weight: Weight, flinch_count: int = 0) -> StringName:
	var stem := "%s_%s" % [KINDS[weight], side]
	if weight == Weight.LIGHT:
		stem += "_" + VARIANTS[flinch_count % VARIANTS.size()]
	return StringName(stem)


## Whether a new reaction may replace the one playing.
static func can_interrupt(playing: StringName, incoming: StringName) -> bool:
	if playing == &"death":
		return false
	return not (playing == &"stagger" and incoming == &"flinch")


## Metres covered after some seconds, from one sample per 60 fps frame.
static func travel_at(by_frame: Array, seconds: float) -> float:
	var f := clampf(seconds * 60.0, 0.0, by_frame.size() - 1.0)
	var i := mini(int(f), by_frame.size() - 2)
	return lerpf(by_frame[i], by_frame[i + 1], f - i)


func _process_modification_with_delta(delta: float) -> void:
	if _kind == &"" or (_finished and _kind != &"death"):
		return
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var info: Dictionary = _meta[String(_clip)]
	var duration: float = info["duration"]
	if _fresh:
		_fresh = false
		_time = float(info["start_frame"]) / float(info["fps"])
		if is_full_body():
			_take_over(skeleton)
	else:
		_time = minf(_time + delta, duration)
	if _kind == &"flinch":
		_apply_flinch(skeleton)
	else:
		_apply_full_body(skeleton, duration)
	_fire_markers(info["sound_events"])
	var released := _cancelled_at >= 0.0 and _time >= _cancelled_at + release_time
	if not _finished and (_time >= duration or released):
		_finished = true
		reaction_finished.emit.call_deferred(_clip)


func _start(clip: StringName, kind: StringName, basis: Basis) -> void:
	_carry.clear()
	if kind == &"flinch":
		if current_kind() == &"flinch":
			_carry = _shown_flinch.duplicate()
	elif current_kind() != &"":
		_carry = _shown.duplicate()
		_carry_hips = _shown_hips
	_clip = clip
	_kind = kind
	_basis = basis.orthonormalized()
	_time = 0.0
	_fresh = true
	_finished = false
	_cancelled_at = -1.0
	_travel_taken = 0.0
	_next_marker = 0
	reaction_started.emit(clip, kind)


## Turns the pose the hero was seen in into offsets from the clip's first frame, so the change
## of pose melts away while the clip's own movement shows in full.
func _take_over(skeleton: Skeleton3D) -> void:
	var seen := _carry
	_carry = {}
	var hips := skeleton.find_bone("Hips")
	var tracks: Dictionary = _clips[_clip]
	var animation: Animation = tracks["animation"]
	for bone: int in tracks["rotation"]:
		var from: Quaternion = seen.get(bone, skeleton.get_bone_pose_rotation(bone))
		var first := animation.rotation_track_interpolate(tracks["rotation"][bone], 0.0)
		_carry[bone] = (first.inverse() * from).normalized()
	var was := _carry_hips if not seen.is_empty() else skeleton.get_bone_pose_position(hips)
	_carry_hips = was - animation.position_track_interpolate(tracks["position"], 0.0)


func _apply_full_body(skeleton: Skeleton3D, duration: float) -> void:
	var tracks: Dictionary = _clips[_clip]
	var animation: Animation = tracks["animation"]
	var melt := _remaining(_time, melt_time)
	var hold := _hold(duration)
	_shown.clear()
	for bone: int in tracks["rotation"]:
		if hold_arms and tracks["arms"].has(bone) and _kind == &"stagger":
			continue
		var turn := animation.rotation_track_interpolate(tracks["rotation"][bone], _time)
		if melt > 0.0:
			turn *= Quaternion.IDENTITY.slerp(_carry[bone], melt)
		if hold < 1.0:
			turn = skeleton.get_bone_pose_rotation(bone).slerp(turn, hold)
		skeleton.set_bone_pose_rotation(bone, turn.normalized())
		_shown[bone] = turn
	var hips := skeleton.find_bone("Hips")
	var place := animation.position_track_interpolate(tracks["position"], _time)
	place += _carry_hips * melt
	_shown_hips = skeleton.get_bone_pose_position(hips).lerp(place, hold)
	skeleton.set_bone_pose_position(hips, _shown_hips)


func _apply_flinch(skeleton: Skeleton3D) -> void:
	var tracks: Dictionary = _clips[_clip]
	var animation: Animation = tracks["animation"]
	var melt := _remaining(_time, melt_time)
	_shown.clear()
	for bone: int in tracks["rotation"]:
		var key := animation.rotation_track_interpolate(tracks["rotation"][bone], _time)
		var turn: Quaternion = tracks["unrest"][bone] * key
		if melt > 0.0 and _carry.has(bone):
			turn *= Quaternion.IDENTITY.slerp(_carry[bone], melt)
		_shown_flinch[bone] = turn.normalized()
		var pose := skeleton.get_bone_pose_rotation(bone)
		if not (hold_arms and tracks["arms"].has(bone)):
			pose = (pose * turn).normalized()
			skeleton.set_bone_pose_rotation(bone, pose)
		_shown[bone] = pose
	# a stagger that cuts in needs the whole body as it was last seen
	for bone in skeleton.get_bone_count():
		if not _shown.has(bone):
			_shown[bone] = skeleton.get_bone_pose_rotation(bone)
	_shown_hips = skeleton.get_bone_pose_position(skeleton.find_bone("Hips"))


## How much of a stagger is left on the body: 1, then easing to 0 as it hands over.
func _hold(duration: float) -> float:
	if _kind == &"death":
		return 1.0
	var from := duration - release_time
	if _cancelled_at >= 0.0:
		from = minf(from, _cancelled_at)
	return 1.0 - smoothstep(from, from + release_time, _time)


static func _remaining(time: float, span: float) -> float:
	return 0.0 if span <= 0.0 else 1.0 - smoothstep(0.0, span, time)


func _fire_markers(events: Array) -> void:
	while _next_marker < events.size() and float(events[_next_marker]["time"]) <= _time + 0.0001:
		marker_reached.emit.call_deferred(StringName(events[_next_marker]["marker"]))
		_next_marker += 1


## Reads every clip's tracks once, so a hit allocates and searches as little as possible.
func _load_clips() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		push_error("HitReactions must be a child of the hero's Skeleton3D")
		return
	var scene := clip_scene.instantiate()
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	for clip: String in _meta:
		var animation := player.get_animation(clip)
		var tracks := {
			"animation": animation, "rotation": {}, "unrest": {}, "arms": {}, "position": -1
		}
		for i in animation.get_track_count():
			var bone_name := animation.track_get_path(i).get_concatenated_subnames()
			var bone := skeleton.find_bone(bone_name)
			# the import adds a track for every bone; only the listed ones belong to the clip
			if bone < 0 or not _meta[clip]["bones"].has(bone_name):
				continue
			if animation.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				tracks["rotation"][bone] = i
				var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				tracks["unrest"][bone] = rest.inverse()
				if ARM_PARTS.any(func(part: String) -> bool: return bone_name.contains(part)):
					tracks["arms"][bone] = true
			elif animation.track_get_type(i) == Animation.TYPE_POSITION_3D and bone_name == "Hips":
				tracks["position"] = i
		_clips[StringName(clip)] = tracks
	scene.free()
