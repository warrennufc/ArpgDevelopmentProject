extends "res://tests/test_case.gd"
## Act 2: a Leap, a Dash or a Blink never lands the hero on floor he cannot walk out of
## (tests/support/zone_pockets.gd, #236). Slieve Morne had three: two peat hags a
## step from the zone's edge and from the bog pool, and a notch in the turf-cut pool.

const ZONES: Array[String] = ["slieve_morne", "dunkeel", "barrowdeep", "ember_mines"]


func test_no_leap_lands_him_in_a_pocket() -> void:
	var pockets := await ZonePockets.found(tree, 2, ZONES)
	assert_true(pockets.is_empty(), "he can be shut in: %s" % [pockets])
