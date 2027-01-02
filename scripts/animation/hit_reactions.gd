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
## The reaction was cut short: by a new hit, cancel_stagger() or revive(). Every
## reaction_started is answered by exactly one reaction_finished or reaction_interrupted.
signal reaction_interrupted(clip: StringName)
## The clip passed one of its sound_events: effort, foot:l, foot:r, land or body:fall.
signal marker_reached(marker: StringName)

enum Weight { LIGHT, HEAVY, KILL }

const KINDS: Dictionary = {Weight.LIGHT: &"flinch", Weight.HEAVY: &"stagger", Weight.KILL: &"death"}
const VARIANTS: Array[String] = ["a", "b"]
## How far past a single flinch from the same side the body may be bent when hits pile up.
const FLINCH_HEADROOM := 1.15
## Seconds for a playing flinch to leave the body when flinch_head_only comes on.
const BODY_FADE := 0.05
## Seconds the neck and head start further into the clip while the body is left out. They trail
## the chest there; with no chest to lead them they would answer the hit late.
const HEAD_LEAD := 1.0 / 60.0
## Metres the drawn body may be ahead of or behind the hero's own position (see _travel_ahead).
const MAX_AHEAD := 0.12
const TRUNK: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "Head"]
## The only bones a flinch keeps while flinch_head_only is on.
const HEAD: Array[String] = ["Neck", "Head"]
## The bones that decide where a foot is.
const LEGS: Array[String] = ["Hips", "Leg", "Foot", "Toes"]
const ARM_PARTS: Array[String] = ["Shoulder", "Arm", "Elbow", "Hand", "Wrist"]

## The skeleton-only scene with the clips.
@export var clip_scene: PackedScene = preload("res://assets/animation/hero_hits.glb")
## Their metadata. Godot's glTF import drops animation extras, so it is a file of its own.
@export var clip_data: JSON = preload("res://assets/animation/hero_hits.clips.json")
## Leaves both arms to the animation below: set it while two hands are on one weapon,
## or the two arms' own reactions would pull them off the haft.
@export var hold_arms := false
## Keeps a flinch to the neck and head: set it from the start of an attack's wind-up to its
## contact, or a light hit turns the chest and throws the weapon off the arc that deals the damage.
## Read every frame, so a flinch already playing obeys it too, over [constant BODY_FADE]. It
## stays on the head to its end: a chest that bends after the blow would be answering an old hit.
## A HEAVY hit still staggers the whole body, so only ask for one when no attack is running.
@export var flinch_head_only := false
## Seconds over which the pose the hero was in (mid-run, mid-flinch) melts into the reaction.
## The reaction itself is at full strength from its first frame.
@export var melt_time: float = 0.12
## Seconds a stagger takes to hand the body back to the animation below at its end.
@export var release_time: float = 0.15
## As a run melts into a stagger, a foot that has further to go over the ground than step_from steps
## into the stance instead of being dragged there: it is lifted by this share of the rest of its
## way. A hero who stood still moves his feet less than step_from, so he keeps the floor.
@export var step_lift: float = 0.2
@export var step_from: float = 0.25
## Metres such a foot is lifted at most.
@export var step_lift_most: float = 0.02

var _meta: Dictionary = {}
var _clips: Dictionary = {}
var _clip: StringName = &""
var _kind: StringName = &""
var _time := 0.0
var _fresh := false
var _finished := true
var _basis := Basis.IDENTITY
var _travel_taken := 0.0
## Seconds into the clip by the physics ticks. The hero's place follows this clock, the pose _time.
var _tick_time := 0.0
var _next_marker := 0
var _flinches := 0
## Rotation (and hips position) carried over from the pose before the hit, per bone index.
var _carry: Dictionary = {}
var _carry_hips := Vector3.ZERO
## What the last pass drew on each bone, and the turns its flinch drew there: none on a bone that
## flinch_head_only or hold_arms kept out of it. Empty when the last pass drew no reaction, so a
## new hit can never start from an old pose.
var _shown: Dictionary = {}
var _shown_hips := Vector3.ZERO
var _shown_flinch: Dictionary = {}
## How much of this flinch, and of what it carried over, the bones below the neck still show: 1,
## fading to 0 once it is on the head.
var _body_share := 1.0
## Whether the clip itself reaches below the neck: not when the flinch began on the head.
var _clip_on_body := true
## This flinch has met flinch_head_only and stays on the head.
var _on_head := false
## The pose a cancelled stagger was in, while it melts back into the animation below.
var _left: Dictionary = {}
var _left_hips := Vector3.ZERO
var _left_time := 0.0
## Heading of the drawn body (radians) when that pose was last seen.
var _left_yaw := 0.0
## Per side: the largest turn (radians) either flinch gives each bone index, and under -1 the
## largest sum over the trunk, which is how far the head can tip.
var _flinch_peak: Dictionary = {}
## Keeps the boots out of the floor while a stagger melts in or out.
var _feet: StaggerFeet


func _ready() -> void:
	_meta = clip_data.data
	_load_clips()
	if get_skeleton() != null:
		_feet = StaggerFeet.new(get_skeleton())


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


## Lets the player break out of a stagger (a dodge, for example). The hero is free at once: from
## this call on nothing drives his legs, moves him or fires markers. Only the look of the pose
## melts into the animation below, over release_time. Does nothing to a flinch or a death.
func cancel_stagger() -> void:
	if current_kind() != &"stagger":
		return
	_left = _shown.duplicate()
	_left_hips = _shown_hips
	_left_time = 0.0
	# Nothing has turned the body since it was last drawn.
	_left_yaw = _heading()
	_stop()


## Clears any reaction at once, a death included.
func revive() -> void:
	_left.clear()
	_shown.clear()
	_shown_flinch.clear()
	_stop()


## Ground the stagger covers in one physics tick of [param delta] seconds, in world space. Move
## the hero by it every tick (move_and_collide). It follows the ticks alone and never the drawn
## frames, so a fight plays the same on every machine and at any frame rate; the drawn body makes
## up the difference (see _travel_ahead) and the stepping feet stay where they land.
func take_travel(delta: float) -> Vector3:
	if _kind != &"stagger":
		return Vector3.ZERO
	var info: Dictionary = _meta[String(_clip)]
	var root: Dictionary = info["root_travel"]
	_tick_time = minf(_tick_time + delta, info["duration"])
	var now := travel_at(root["by_frame"], _tick_time)
	var step := now - _travel_taken
	_travel_taken = now
	var d: Array = root["direction"]
	return _basis * Vector3(d[0], d[1], d[2]) * step


## True while a stagger has the hero's feet: whoever turns him must leave his heading as it was
## at the blow. The clip's feet stand on the ground he faces, so a turn would swing them over the
## floor. Like take_travel it follows the physics ticks, never the drawn frames, and it is false
## from the very call of cancel_stagger() on, so no input is answered late. A flinch leaves the
## legs to him and holds nothing.
func holds_facing() -> bool:
	if _kind != &"stagger":
		return false
	return _tick_time < float(_meta[String(_clip)]["duration"])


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
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if not _left.is_empty():
		_apply_left(skeleton, delta)
	if _kind == &"" or (_finished and _kind != &"death"):
		return
	var info: Dictionary = _meta[String(_clip)]
	var duration: float = info["duration"]
	if _kind == &"flinch":
		_share_flinch(delta)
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
	if not _finished and _time >= duration:
		_finished = true
		_shown.clear()
		_shown_flinch.clear()
		reaction_finished.emit.call_deferred(_clip)


func _start(clip: StringName, kind: StringName, basis: Basis) -> void:
	if not _finished:
		reaction_interrupted.emit(_clip)
	# start from what is on screen, which is not always the reaction that is cut off: with two
	# hits on one tick the first was never drawn
	if kind == &"flinch":
		_carry = _shown_flinch.duplicate()
		_on_head = false
	else:
		_carry = _shown.duplicate()
		_carry_hips = _shown_hips
		_left.clear()
	_clip = clip
	_kind = kind
	_basis = basis.orthonormalized()
	_time = 0.0
	_fresh = true
	_finished = false
	_travel_taken = 0.0
	var info: Dictionary = _meta[String(clip)]
	_tick_time = float(info["start_frame"]) / float(info["fps"])
	_next_marker = 0
	reaction_started.emit(clip, kind)


func _stop() -> void:
	var cut := &"" if _finished else _clip
	_kind = &""
	_clip = &""
	_finished = true
	_carry.clear()
	if cut != &"":
		reaction_interrupted.emit(cut)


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
	_feet.forget()
	if _kind == &"stagger":
		_plan_steps(skeleton, hips, was)


## Tells the feet how far this melt will carry each of them over the ground.
func _plan_steps(skeleton: Skeleton3D, hips: int, was: Vector3) -> void:
	var tracks: Dictionary = _clips[_clip]
	var animation: Animation = tracks["animation"]
	# The body is posed in full right after this, so the legs may be borrowed to look.
	var places: Array[PackedVector3Array] = []
	for at: float in [0.0, melt_time]:
		for bone: int in tracks["legs"]:
			var turn := animation.rotation_track_interpolate(tracks["rotation"][bone], at)
			if at == 0.0:
				turn *= _carry[bone]
			skeleton.set_bone_pose_rotation(bone, turn.normalized())
		var place := was
		if at > 0.0:
			place = animation.position_track_interpolate(tracks["position"], at)
		skeleton.set_bone_pose_position(hips, place)
		places.append(_feet.places())
	_feet.plan(places[0], places[1], step_from, step_lift, step_lift_most)


func _apply_full_body(skeleton: Skeleton3D, duration: float) -> void:
	var tracks: Dictionary = _clips[_clip]
	var animation: Animation = tracks["animation"]
	var melt := _remaining(_time, melt_time)
	var hold := _hold(duration)
	_shown.clear()
	_shown_flinch.clear()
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
	place += _carry_hips * melt + _travel_ahead(skeleton, hips)
	_shown_hips = skeleton.get_bone_pose_position(hips).lerp(place, hold)
	skeleton.set_bone_pose_position(hips, _shown_hips)
	if _kind == &"stagger":
		_shown.merge(_feet.keep_up(_time / melt_time), true)


## The hero is moved on the physics tick, by the ground the clip covers on the ticks' own clock.
## This pose is a little further on or behind, so it is drawn that much ahead of him or behind
## him and the planted feet hold.
func _travel_ahead(skeleton: Skeleton3D, hips: int) -> Vector3:
	if _kind != &"stagger":
		return Vector3.ZERO
	var root: Dictionary = _meta[String(_clip)]["root_travel"]
	var ahead := travel_at(root["by_frame"], _time) - _travel_taken
	ahead = clampf(ahead, -MAX_AHEAD, MAX_AHEAD)
	var d: Array = root["direction"]
	# from the hero's space (facing -Z) to the model's (facing +Z), then to the hips' parent bone's
	var step := Vector3(-d[0], d[1], -d[2]) * ahead
	var parent := skeleton.get_bone_parent(hips)
	return step if parent < 0 else skeleton.get_bone_global_pose(parent).basis.inverse() * step


## Which way the drawn body stands over the ground, about the vertical.
func _heading() -> float:
	var skeleton := get_skeleton()
	if skeleton == null or not skeleton.is_inside_tree():
		return 0.0
	return skeleton.global_basis.get_euler().y


## Melts the pose of a cancelled stagger into the animation below. The hero may turn to his aim on
## that very tick, by half a turn at once in a swing. The old pose does not go round with him: it
## fades out facing the way it did over the ground, and only the animation below does the turning.
func _apply_left(skeleton: Skeleton3D, delta: float) -> void:
	_left_time += delta
	var k := _remaining(_left_time, release_time)
	_shown.clear()
	if k <= 0.0:
		_left.clear()
		return
	var hips := skeleton.find_bone("Hips")
	var back := Quaternion(Vector3.UP, _left_yaw - _heading())
	var parent := skeleton.get_bone_parent(hips)
	if parent >= 0:
		var over := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion()
		back = over.inverse() * back * over
	for bone: int in _left:
		var old: Quaternion = _left[bone]
		if bone == hips:
			old = back * old
		var turn := skeleton.get_bone_pose_rotation(bone).slerp(old, k).normalized()
		skeleton.set_bone_pose_rotation(bone, turn)
		_shown[bone] = turn
	_shown_hips = skeleton.get_bone_pose_position(hips).lerp(back * _left_hips, k)
	skeleton.set_bone_pose_position(hips, _shown_hips)
	_shown.merge(_feet.keep_up(1.0), true)


## Splits a flinch between the body and the head, once a frame. One that begins on the head only
## fades what the last flinch left on the body, and any other bends the body in full at once.
func _share_flinch(delta: float) -> void:
	_on_head = _on_head or flinch_head_only
	if _fresh:
		_clip_on_body = not _on_head
		_body_share = 1.0
	if _on_head:
		_body_share = move_toward(_body_share, 0.0, delta / BODY_FADE)


func _apply_flinch(skeleton: Skeleton3D) -> void:
	var tracks: Dictionary = _clips[_clip]
	var animation: Animation = tracks["animation"]
	var melt := _remaining(_time, melt_time)
	var turns := {}
	var head_time := _time + HEAD_LEAD * (1.0 - _body_share if _clip_on_body else 1.0)
	for bone: int in tracks["rotation"]:
		var on_head: bool = tracks["head"].has(bone)
		var turn := Quaternion.IDENTITY
		if on_head or _clip_on_body:
			var at := head_time if on_head else _time
			var key := animation.rotation_track_interpolate(tracks["rotation"][bone], at)
			turn = tracks["unrest"][bone] * key
		if melt > 0.0 and _carry.has(bone):
			turn *= Quaternion.IDENTITY.slerp(_carry[bone], melt)
		turns[bone] = turn.normalized()
	_limit(turns, tracks)
	_shown.clear()
	_shown_flinch.clear()
	for bone: int in turns:
		var pose := skeleton.get_bone_pose_rotation(bone)
		if not (hold_arms and tracks["arms"].has(bone)):
			var turn: Quaternion = turns[bone]
			if not tracks["head"].has(bone):
				turn = Quaternion.IDENTITY.slerp(turn, _body_share)
			pose = (pose * turn).normalized()
			skeleton.set_bone_pose_rotation(bone, pose)
			_shown_flinch[bone] = turn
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
	return 1.0 - smoothstep(from, from + release_time, _time)


## Keeps hits in quick succession from adding up to more than a neck and a back can bend: no bone
## turns much further than one flinch from this side turns it, and neither does the trunk in all.
func _limit(turns: Dictionary, tracks: Dictionary) -> void:
	var peak: Dictionary = _flinch_peak[tracks["side"]]
	for bone: int in turns:
		var angle := Quaternion.IDENTITY.angle_to(turns[bone])
		var most: float = peak[bone] * FLINCH_HEADROOM
		if angle > most:
			turns[bone] = Quaternion.IDENTITY.slerp(turns[bone], most / angle)
	var bent := 0.0
	for bone: int in tracks["trunk"]:
		bent += Quaternion.IDENTITY.angle_to(turns[bone])
	var share: float = peak[-1] * FLINCH_HEADROOM / maxf(bent, 0.001)
	if share < 1.0:
		for bone: int in tracks["trunk"]:
			turns[bone] = Quaternion.IDENTITY.slerp(turns[bone], share)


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
			"animation": animation,
			"side": _meta[clip]["from"],
			"rotation": {},
			"unrest": {},
			"arms": {},
			"trunk": {},
			"head": {},
			"legs": {},
			"position": -1,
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
				if bone_name in TRUNK:
					tracks["trunk"][bone] = true
				if LEGS.any(func(part: String) -> bool: return bone_name.contains(part)):
					tracks["legs"][bone] = true
				if bone_name in HEAD:
					tracks["head"][bone] = true
				if ARM_PARTS.any(func(part: String) -> bool: return bone_name.contains(part)):
					tracks["arms"][bone] = true
			elif animation.track_get_type(i) == Animation.TYPE_POSITION_3D and bone_name == "Hips":
				tracks["position"] = i
		_clips[StringName(clip)] = tracks
		if _meta[clip]["kind"] == "flinch":
			_measure_flinch(tracks, int(_meta[clip]["frames"]))
	scene.free()


func _measure_flinch(tracks: Dictionary, frames: int) -> void:
	var peak: Dictionary = _flinch_peak.get_or_add(tracks["side"], {-1: 0.0})
	var animation: Animation = tracks["animation"]
	for frame in frames:
		var bent := 0.0
		for bone: int in tracks["rotation"]:
			var key := animation.rotation_track_interpolate(tracks["rotation"][bone], frame / 60.0)
			var angle := Quaternion.IDENTITY.angle_to(tracks["unrest"][bone] * key)
			peak[bone] = maxf(peak.get(bone, 0.0), angle)
			if tracks["trunk"].has(bone):
				bent += angle
		peak[-1] = maxf(peak[-1], bent)
