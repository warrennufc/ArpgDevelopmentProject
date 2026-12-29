extends "res://tests/test_case.gd"
## Act 3: a Leap, a Dash or a Blink never lands the hero on floor he cannot walk out of
## (tests/support/zone_pockets.gd, #236). Kilfarrow's market had two, behind the crates
## and between the people at the cook fire.

const ZONES: Array[String] = ["doirewood", "kilfarrow", "thorn_abbey"]


func test_no_leap_lands_him_in_a_pocket() -> void:
	var pockets := await ZonePockets.found(tree, 3, ZONES)
	assert_true(pockets.is_empty(), "he can be shut in: %s" % [pockets])
