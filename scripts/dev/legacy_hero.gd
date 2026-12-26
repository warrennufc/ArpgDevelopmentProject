class_name LegacyHero
extends RefCounted
## The old way of moving the hero, kept only for side-by-side films: whole clips
## cross-faded, played at velocity / native speed, with no foot planting.

const FADE := 0.15
const RUN_FROM := 1.6

var player := AnimationPlayer.new()
var library: ClipLibrary


func _init(skeleton: Skeleton3D, clips: ClipLibrary) -> void:
	library = clips
	skeleton.get_parent().add_child(player)
	player.root_node = player.get_path_to(skeleton.get_parent())
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var fades := AnimationLibrary.new()
	for clip: StringName in [&"idle_sway", &"walk", &"run_jog_100style", &"run_heavy"]:
		if not library.has(clip):
			continue
		var animation := library.clip(clip).animation
		for track in animation.get_track_count():
			var bone := animation.track_get_path(track).get_concatenated_subnames()
			animation.track_set_path(track, NodePath("%s:%s" % [skeleton.name, bone]))
		fades.add_animation(clip, animation)
	player.add_animation_library(&"", fades)


func advance(delta: float, velocity: Vector3) -> void:
	var speed := velocity.length()
	var clip := &"idle_sway"
	if speed > RUN_FROM:
		clip = &"run_jog_100style"
	elif speed > 0.1:
		clip = &"walk"
	var rate := 1.0
	if clip != &"idle_sway":
		rate = speed / library.clip(clip).native_speed
	player.play(clip, FADE, rate)
	player.advance(delta)
