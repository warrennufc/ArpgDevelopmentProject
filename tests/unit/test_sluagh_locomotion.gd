extends "res://tests/test_case.gd"
## The loops of the two-legged Sluagh, as the game reads them.

const CLIPS := "res://assets/animation/sluagh_locomotion.glb"
const CHASER := "res://data/enemies/chaser.tres"


func test_a_mob_finds_its_walk_and_its_chase() -> void:
	var library := ClipLibrary.open(CLIPS)
	var names: Array[StringName] = []
	for clip in library.loops(&"sluagh"):
		names.append(clip.name)
	assert_eq(names, [&"sluagh_walk", &"sluagh_chase"] as Array[StringName], "slowest first")
	assert_eq(library.loops().size(), 0, "no hero ever blends one in")


func test_the_chase_plays_at_its_own_pace_at_the_chasers_speed() -> void:
	var chase := ClipLibrary.open(CLIPS).clip(&"sluagh_chase")
	var chaser: ChaserData = load(CHASER)
	assert_almost_eq(chaser.move_speed / chase.native_speed, 1.0, 0.05, "playback rate")


func test_walk_and_chase_can_be_blended_in_step() -> void:
	var library := ClipLibrary.open(CLIPS)
	for clip in library.loops(&"sluagh"):
		assert_almost_eq(clip.window(ClipLibrary.LEFT).x, 0.0, 0.001, "left foot lands at phase 0")
		assert_almost_eq(clip.window(ClipLibrary.RIGHT).x, 0.5, 0.06, "right foot half way")
