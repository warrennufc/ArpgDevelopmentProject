extends "res://tests/test_case.gd"
## Act 4: a Leap, a Dash or a Blink never lands the hero on floor he cannot walk out of
## (tests/support/zone_pockets.gd, #236).

const ZONES: Array[String] = ["rathsolas", "hospice_last_lantern", "solasi_quarter", "queens_rath"]


func test_no_leap_lands_him_in_a_pocket() -> void:
	var pockets := await ZonePockets.found(tree, 4, ZONES)
	assert_true(pockets.is_empty(), "he can be shut in: %s" % [pockets])
