extends "res://tests/test_case.gd"
## Smooth, fluid motion (M, 2026-12-18): no pops between clips, no dead stops
## inside a clip, and the camera follows what is drawn, not physics ticks.

const CHARACTER_DIR := "res://assets/characters/"
const CHARACTERS := ["warrior", "ranger", "mage", "warrior_alt", "ranger_alt", "mage_alt", "sluagh"]
const STEP := 1.0 / 60.0
## Below this every tracked bone counts as stopped (radians per second).
const STILL := 0.02


func _actor(character: String) -> FxActor:
	var actor := FxActor.new()
	actor.model_scene = load(CHARACTER_DIR + character + ".glb")
	tree.root.add_child(actor)
	actor.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return actor


## Replays attack_basic 15 frames in, then returns the largest single-frame
## rotation of the right forearm over the next 12 frames, measured from the
## pose before the replay so a pop on the switch itself counts.
func _replay_jump(actor: FxActor, blend: float) -> float:
	actor.play(&"attack_basic", blend)
	for i in 15:
		actor.anim.advance(STEP)
	var bone := actor.skeleton.find_bone("RightLowerArm")
	var last := actor.skeleton.get_bone_pose_rotation(bone)
	actor.play(&"attack_basic", blend)
	var worst := 0.0
	for i in 12:
		actor.anim.advance(STEP)
		var now := actor.skeleton.get_bone_pose_rotation(bone)
		worst = maxf(worst, last.angle_to(now))
		last = now
	return worst


func test_replaying_a_clip_crossfades_instead_of_popping() -> void:
	var actor := _actor("warrior")
	var blended := _replay_jump(actor, -1.0)
	actor.anim.play(&"idle")
	actor.anim.advance(1.0)
	var hard_cut := _replay_jump(actor, 0.0)
	assert_true(hard_cut > deg_to_rad(40.0), "a hard cut should pop (probe sanity)")
	assert_true(
		blended < deg_to_rad(30.0), "replay jumped %.0f degrees in one frame" % rad_to_deg(blended)
	)
	actor.free()


func test_recoveries_settle_slower_than_hits_snap() -> void:
	assert_true(FxActor.blend_time(&"idle") >= 0.2, "back to idle should ease, not snap")
	assert_true(FxActor.blend_time(&"hit_light") <= 0.06, "hits must still read on contact")
	assert_true(FxActor.blend_time(&"attack_basic") > 0.0)


func test_clips_have_no_dead_stops() -> void:
	for character: String in CHARACTERS:
		var scene: Node = (load(CHARACTER_DIR + character + ".glb") as PackedScene).instantiate()
		var player := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for anim_name in player.get_animation_list():
			if anim_name in [&"idle", &"death", &"RESET"]:
				continue
			var stops := _still_frames(player.get_animation(anim_name))
			assert_eq(stops, 0, "%s %s freezes for %d frames" % [character, anim_name, stops])
		scene.free()


## Frames in the middle 80% of a clip where no rotation track is moving.
func _still_frames(animation: Animation) -> int:
	var tracks: Array[int] = []
	for track in animation.get_track_count():
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			tracks.append(track)
	var length := animation.length
	var count := 0
	var t := length * 0.1
	while t < length * 0.9:
		var fastest := 0.0
		for track in tracks:
			var a := animation.rotation_track_interpolate(track, t)
			var b := animation.rotation_track_interpolate(track, t + STEP)
			fastest = maxf(fastest, a.angle_to(b) / STEP)
		if fastest < STILL:
			count += 1
		t += STEP
	return count


func test_facing_swings_round_instead_of_snapping() -> void:
	var actor := FxActor.new()
	tree.root.add_child(actor)
	actor.face(Vector3(0, 0, 5))
	assert_true(absf(actor.rotation.y) < 0.01, "a timed turn should not finish instantly")
	actor.face(Vector3(5, 0, 0), 0.0)
	assert_almost_eq(actor.rotation.y, Player.facing_yaw(Vector3(1, 0, 0)), 0.001)
	actor.free()


func test_physics_interpolation_is_on() -> void:
	assert_true(
		ProjectSettings.get_setting("physics/common/physics_interpolation", false),
		"bodies move on physics ticks; interpolation keeps frames between them smooth"
	)


func test_cloth_swings_on_every_class_kit() -> void:
	for character: String in ["warrior", "ranger", "mage", "warrior_alt", "ranger_alt", "mage_alt"]:
		var actor := _actor(character)
		var rigs := actor.skeleton.find_children("*", "ClothRig", false, false)
		assert_eq(rigs.size(), 1, "%s should hang its cloth on a ClothRig" % character)
		actor.free()


## Lifelike gaits (M, 19 Dec): every class kit can walk and run, both clips
## loop, and the step across the loop seam is no bigger than a normal step.
func test_gaits_loop_without_a_hitch() -> void:
	for character: String in ["warrior", "ranger", "mage", "warrior_alt", "ranger_alt", "mage_alt"]:
		var actor := _actor(character)
		for gait: StringName in [&"walk", &"run"]:
			assert_true(actor.has_animation(gait), "%s has %s" % [character, gait])
			if not actor.has_animation(gait):
				continue
			var clip := actor.anim.get_animation(gait)
			assert_eq(clip.loop_mode, Animation.LOOP_LINEAR, "%s %s loops" % [character, gait])
			actor.play(gait, 0.0)
			var bone := actor.skeleton.find_bone("LeftUpperLeg")
			var frames := int(round(clip.length / STEP))
			var steps: Array[float] = []
			actor.anim.advance(0.0)
			var last := actor.skeleton.get_bone_pose_rotation(bone)
			for i in frames + 3:
				actor.anim.advance(STEP)
				var now := actor.skeleton.get_bone_pose_rotation(bone)
				steps.append(last.angle_to(now))
				last = now
			var inside := 0.0
			for i in range(2, frames - 2):
				inside = maxf(inside, steps[i])
			var seam := maxf(steps[frames - 1], maxf(steps[frames], steps[frames + 1]))
			assert_true(
				seam <= inside * 1.5, "%s %s seam %.3f vs %.3f" % [character, gait, seam, inside]
			)
		actor.free()
