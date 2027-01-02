extends "res://tests/test_case.gd"
## The loops of the two-legged Sluagh, as the game reads them.

const CLIPS := "res://assets/animation/sluagh_locomotion.glb"
const CHASER := "res://data/enemies/chaser.tres"
const BODY := "res://assets/characters/sluagh.glb"


func test_a_mob_finds_its_loops() -> void:
	var library := ClipLibrary.open(CLIPS)
	var names: Array[String] = []
	for clip in library.loops(&"sluagh"):
		names.append(clip.name)
	assert_eq(names[0], "sluagh_walk", "slowest first")
	names.sort()
	assert_eq(
		names,
		["sluagh_chase", "sluagh_step_left", "sluagh_step_right", "sluagh_walk"] as Array[String],
		"everything it moves with"
	)
	assert_eq(library.loops().size(), 0, "no hero ever blends one in")


func test_chase_and_side_steps_play_at_their_own_pace_at_the_chasers_speed() -> void:
	var library := ClipLibrary.open(CLIPS)
	var chaser: ChaserData = load(CHASER)
	for clip_name: StringName in [&"sluagh_chase", &"sluagh_step_left", &"sluagh_step_right"]:
		var speed := library.clip(clip_name).native_speed
		assert_almost_eq(chaser.move_speed / speed, 1.0, 0.05, "%s: playback rate" % clip_name)


func test_the_side_steps_go_to_their_sides() -> void:
	var library := ClipLibrary.open(CLIPS)
	assert_eq(library.clip(&"sluagh_step_right").direction, 90.0)
	assert_eq(library.clip(&"sluagh_step_left").direction, 270.0)


func test_it_stands_still_in_its_idle() -> void:
	var idle := ClipLibrary.open(CLIPS).clip(&"sluagh_idle")
	assert_true(idle != null and idle.loop, "a loop to stand in")
	assert_eq(idle.native_speed, 0.0)
	assert_true(idle.is_planted(ClipLibrary.LEFT, 0.5) and idle.is_planted(ClipLibrary.RIGHT, 0.5))


func test_the_loops_can_be_blended_in_step() -> void:
	var library := ClipLibrary.open(CLIPS)
	for clip in library.loops(&"sluagh"):
		assert_almost_eq(clip.window(ClipLibrary.LEFT).x, 0.0, 0.001, "left foot lands at phase 0")
		assert_almost_eq(clip.window(ClipLibrary.RIGHT).x, 0.5, 0.06, "right foot half way")


## The clips turn the bones of the body they were made on: same names, same rest pose.
func test_the_clips_fit_the_body() -> void:
	var body: Node = (load(BODY) as PackedScene).instantiate()
	var clips: Node = (load(CLIPS) as PackedScene).instantiate()
	var wearer: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var source: Skeleton3D = clips.find_children("*", "Skeleton3D", true, false)[0]
	for bone in source.get_bone_count():
		var at := wearer.find_bone(source.get_bone_name(bone))
		assert_true(at >= 0, "the body has %s" % source.get_bone_name(bone))
		var apart := (
			wearer.get_bone_global_rest(at).affine_inverse() * source.get_bone_global_rest(bone)
		)
		assert_true(
			(
				apart.origin.length() < 0.001
				and apart.basis.get_rotation_quaternion().get_angle() < 0.01
			),
			"%s rests the same way" % source.get_bone_name(bone)
		)
	body.free()
	clips.free()
