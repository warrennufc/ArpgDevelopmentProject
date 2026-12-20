extends "res://tests/test_case.gd"


func test_dps_over_window() -> void:
	var meter := DamageMeter.new()
	meter.window = 5.0
	for t in 6:
		meter.record(10.0, float(t))
	# Hits at 0..5 s; at 5 s the window holds all six over a 5 s span.
	assert_almost_eq(meter.dps(5.0), 12.0)
	assert_eq(meter.total, 60.0)


func test_single_hit_reads_as_its_damage_not_infinity() -> void:
	var meter := DamageMeter.new()
	meter.record(25.0, 2.0)
	assert_almost_eq(meter.dps(2.0), 25.0)


func test_old_hits_fall_out_and_idle_time_tracks_last_hit() -> void:
	var meter := DamageMeter.new()
	meter.window = 2.0
	meter.record(10.0, 0.0)
	assert_almost_eq(meter.idle_time(1.5), 1.5)
	assert_eq(meter.dps(3.0), 0.0)
	assert_eq(meter.idle_time(3.0), INF)
	meter.record(0.0, 3.0)
	assert_eq(meter.total, 10.0, "zero damage is not recorded")
