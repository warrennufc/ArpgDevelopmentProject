extends "res://tests/test_case.gd"
## The drawing-load tool waits for the lamps' first shadows before it counts a view: a
## view measured alone used to read half as heavy again as in a full run. And the broken
## edges of the mines are dealt out in uneven sizes, never slab beside slab.

const ZONE_LOAD := preload("res://tools/world/levels/zone_load.gd")
const MINE_EDGE := preload("res://tools/world/levels/mine_edge.gd")


## The least of a dresser that mine_edge.gd asks for when it is made.
class NoDresser:
	extends RefCounted
	var b: Object = null


func test_a_falling_count_is_not_settled() -> void:
	var counts: Array[int] = [1560000, 1400000, 1200000, 1020000]
	assert_true(not ZONE_LOAD.settled(counts), "still drawing first shadows")
	counts.append_array([1020000, 1020000])
	assert_true(not ZONE_LOAD.settled(counts), "one of the last four is still high")
	counts.append(1020400)
	assert_true(ZONE_LOAD.settled(counts), "a few hundred triangles of snow do not matter")


func test_too_few_frames_are_never_settled() -> void:
	var counts: Array[int] = [100, 100, 100]
	assert_true(not ZONE_LOAD.settled(counts), "three equal counts are too few")


func test_edge_stones_are_uneven() -> void:
	var edge: Object = MINE_EDGE.new(NoDresser.new(), null)
	var slabs := 0
	var rubble := 0
	var before := 0.0
	for i in range(400):
		var w: float = edge.call("_next_width", before)
		assert_true(
			w < MINE_EDGE.SLAB or before < MINE_EDGE.SLAB, "two slabs side by side make a kerb"
		)
		slabs += 1 if w >= MINE_EDGE.SLAB else 0
		rubble += 1 if w < 0.62 else 0
		before = w
	assert_true(slabs > 25 and rubble > 120, "%d slabs and %d small of 400" % [slabs, rubble])


func test_a_swaying_crowd_may_step_in_and_out_of_a_lamp() -> void:
	## Two centimetres decided whether the hero stood in a lamp's light (Ember Mines,
	## the miners' bridge), so the count went to and fro and never agreed.
	var sway: Array[int] = [900, 1017, 1013, 1017, 1013, 1017, 1013, 1017, 1013, 1017]
	assert_true(not ZONE_LOAD.settled(sway), "not one steady count")
	assert_true(ZONE_LOAD.settled(sway, true), "but steady at both places")
	assert_true(not ZONE_LOAD.settled(sway.slice(0, -1), true), "and the heavier one counts")
	var still_coming: Array[int] = [500, 510, 600, 610, 700, 710, 800, 810]
	assert_true(not ZONE_LOAD.settled(still_coming, true), "both still climbing")


func test_a_lamp_drawn_every_other_frame_is_counted() -> void:
	var counts: Array[int] = [990000, 795764, 869864, 795764, 869864]
	assert_true(not ZONE_LOAD.settled(counts), "the two frames differ")
	assert_true(ZONE_LOAD.takes_turns(counts), "but they repeat")


func test_a_falling_count_does_not_take_turns() -> void:
	var counts: Array[int] = [990000, 869864, 820000, 795764]
	assert_true(not ZONE_LOAD.takes_turns(counts), "still drawing first shadows")
	counts = [795764, 869864, 795764]
	assert_true(not ZONE_LOAD.takes_turns(counts), "three frames are too few")
