extends "res://tests/test_case.gd"
## What the HitReactions tests share: the shipped clips on their skeleton, stepped by hand.

const FRAME := 1.0 / 60.0

var hero: Node3D
var skeleton: Skeleton3D
var reactions: HitReactions
## Bone poses as drawn: Skeleton3D puts the unmodified pose back after the modifiers ran.
var drawn: Dictionary = {}
var markers: Array[StringName] = []


func before_each() -> void:
	hero = load("res://assets/animation/hero_hits.glb").instantiate()
	tree.root.add_child(hero)
	skeleton = hero.find_children("*", "Skeleton3D", true, false)[0]
	reactions = HitReactions.new()
	skeleton.add_child(reactions)
	reactions.modification_processed.connect(_record)
	reactions.marker_reached.connect(func(marker: StringName) -> void: markers.append(marker))


func after_each() -> void:
	hero.free()


func _record() -> void:
	for bone in skeleton.get_bone_count():
		drawn[skeleton.get_bone_name(bone)] = skeleton.get_bone_global_pose(bone)


## Runs the modifier for some time without waiting for real frames.
func _advance(frames: int) -> void:
	for i in frames:
		skeleton.advance(FRAME)
		skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)  # else at the frame's end


func _hit(side: Vector3, weight: HitReactions.Weight) -> StringName:
	return reactions.react(Transform3D.IDENTITY, side, weight)


func _head() -> Vector3:
	return (drawn["Head"] as Transform3D).origin


func _setup_manual() -> void:
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL


func _pose_from(clip: StringName) -> void:
	var player: AnimationPlayer = hero.find_children("*", "AnimationPlayer", true, false)[0]
	var animation := player.get_animation(clip)
	for i in animation.get_track_count():
		var bone := skeleton.find_bone(animation.track_get_path(i).get_concatenated_subnames())
		if animation.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(i, 0.0))
		elif animation.track_get_type(i) == Animation.TYPE_POSITION_3D:
			skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(i, 0.0))


## How far any of these joints is from where it was, in metres.
func _off(before: Dictionary) -> float:
	var most := 0.0
	for bone: String in before:
		most = maxf(most, (drawn[bone] as Transform3D).origin.distance_to(before[bone]))
	return most


func _joints() -> Dictionary:
	var at := {}
	for bone: String in ["Head", "Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
		at[bone] = skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	return at
