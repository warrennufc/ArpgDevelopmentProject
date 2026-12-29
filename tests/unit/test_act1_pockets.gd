extends "res://tests/test_case.gd"
## Act 1: a Leap, a Dash or a Blink never lands the hero on floor he cannot walk out of
## (tests/support/zone_pockets.gd, #236). The Wrack Mother's lair has the same test in
## its own file.

const ZONES: Array[String] = ["drowned_strand", "ballywrack"]


func test_no_leap_lands_him_in_a_pocket() -> void:
	var pockets := await ZonePockets.found(tree, 1, ZONES)
	assert_true(pockets.is_empty(), "he can be shut in: %s" % [pockets])
