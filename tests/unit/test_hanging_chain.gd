extends "res://tests/test_case.gd"
## The chain a creature drags (the water-horse's broken anchor chain): links keep their
## length, it hangs straight, trails behind a run, never lies under the floor or inside the
## chest, and does the same at any frame rate.

const LINK := 0.17
const COUNT := 7
const START := Vector3(0.0, 2.0, 0.0)
## A gallop, the fastest anything drags it.
const RUN := Vector3(0.0, 0.0, -9.0)
## How much a link may give at a gallop, as a share of its length. Four passes leave about 2%.
const GIVE := 0.05
## The chain keeps itself this far over the floor, so that links have a thickness.
const THICK := 0.03
const RATES: Array[int] = [30, 50, 60, 75, 90, 120, 144, 165, 240]


func _chain(anchor := START, floor_height := -10.0) -> HangingChain:
	var chain := HangingChain.new()
	chain.floor_height = floor_height
	chain.setup(COUNT, LINK, anchor)
	return chain


## Carries the anchor along at velocity and gives where it ends.
func _drag(
	chain: HangingChain, from: Vector3, velocity: Vector3, seconds: float, rate: int
) -> Vector3:
	var steps := roundi(seconds * rate)
	for i in steps:
		from += velocity / rate
		chain.advance(1.0 / rate, from)
	return from


func _worst_give(chain: HangingChain) -> float:
	var worst := 0.0
	for i in COUNT - 1:
		var long := chain.points[i].distance_to(chain.points[i + 1])
		worst = maxf(worst, absf(long - LINK) / LINK)
	return worst


func test_at_rest_it_hangs_straight_down_and_stays_there() -> void:
	var chain := _chain()
	_drag(chain, START, Vector3.ZERO, 2.0, 60)
	for i in COUNT:
		var want := START + Vector3.DOWN * (LINK * i)
		var off := chain.points[i].distance_to(want)
		assert_true(off < LINK * GIVE, "link %d hangs %.3f m from its place" % [i, off])


func test_the_first_link_is_always_in_the_bit() -> void:
	# On every drawn frame, also on one too short for an inner step.
	for delta: float in [1.0 / 60.0, 1.0 / 240.0, 0.0002]:
		var chain := _chain()
		var at := START
		for i in 30:
			at += RUN * delta
			chain.advance(delta, at)
			assert_eq(chain.points[0], at, "frame %d of %.4f s" % [i, delta])


func test_links_keep_their_length_through_a_run_and_a_dead_stop() -> void:
	for rate: int in RATES:
		var chain := _chain()
		var worst := 0.0
		var at := START
		for i in 2 * rate:
			at += (RUN if i < rate else Vector3.ZERO) / rate
			chain.advance(1.0 / rate, at)
			# The first link is pulled to the bit between inner steps, the rest are not.
			worst = maxf(worst, _worst_give(chain))
		assert_true(worst < 0.2, "%d Hz: a link gave %.0f%% on the way" % [rate, worst * 100.0])
		assert_true(_worst_give(chain) < GIVE, "%d Hz: and at the end" % rate)


func test_it_trails_behind_a_run_and_swings_ahead_at_the_stop() -> void:
	var chain := _chain()
	var at := _drag(chain, START, RUN, 1.5, 60)
	var last := chain.points[COUNT - 1]
	assert_true(last.z - at.z > 0.4, "it hangs %.2f m behind at a gallop" % (last.z - at.z))
	var ahead := 0.0
	for i in 60:
		chain.advance(1.0 / 60.0, at)
		ahead = maxf(ahead, at.z - chain.points[COUNT - 1].z)
	assert_true(ahead > 0.1, "it swings %.2f m on past the bit" % ahead)


func test_it_lies_on_the_floor_and_not_under_it() -> void:
	var chain := _chain(START, START.y - LINK * 3.0)
	var at := START
	for i in 180:
		at += (RUN if i < 90 else Vector3.ZERO) / 60.0
		chain.advance(1.0 / 60.0, at)
		for k in range(1, COUNT):
			assert_true(
				chain.points[k].y >= chain.floor_height + THICK - 0.0001, "link %d sank" % k
			)
	var lying := 0
	for k in range(1, COUNT):
		lying += 1 if chain.points[k].y < chain.floor_height + THICK + 0.01 else 0
	assert_true(lying >= 3, "%d links lie on the floor at rest" % lying)


func test_the_floor_stops_what_slides_over_it() -> void:
	# Laid out straight on the ground and pushed aside at a walk, it stops within a hand's
	# length at any frame rate. In the air it would swing round.
	for rate: int in RATES:
		var chain := _chain(START, START.y - THICK)
		for i in COUNT:
			chain.points[i] = START + Vector3.BACK * (LINK * i)
			chain._before[i] = chain.points[i] - Vector3.RIGHT * (2.0 * HangingChain.TICK)
		_drag(chain, START, Vector3.ZERO, 0.5, rate)
		var slid := chain.points[COUNT - 1].x
		assert_true(absf(slid - 0.067) < 0.015, "%d Hz: it slid %.3f m" % [rate, slid])


func test_it_never_goes_inside_the_chest() -> void:
	var chain := _chain()
	chain.bumper_radius = 0.42
	var at := START
	for i in 240:
		at += (RUN if i < 120 else Vector3.ZERO) / 60.0
		chain.bumper = at + Vector3(0.0, -0.4, 0.55)
		chain.advance(1.0 / 60.0, at)
		for k in range(1, COUNT):
			var gap := chain.points[k].distance_to(chain.bumper)
			assert_true(
				gap > chain.bumper_radius - 0.0001, "link %d is %.3f m from its middle" % [k, gap]
			)


func test_it_hangs_the_same_at_every_frame_rate() -> void:
	var ends := []
	for rate: int in RATES:
		var chain := _chain()
		var at := _drag(chain, START, RUN, 1.5, rate)
		ends.append(chain.points[COUNT - 1] - at)
	for i in RATES.size():
		var off: float = ends[i].distance_to(ends[RATES.find(60)])
		assert_true(
			off < 0.08, "%d Hz: the end hangs %.3f m from where it does at 60" % [RATES[i], off]
		)


## Behind an even gallop the end swings gently. At 144 Hz it jerked 6 cm back and forth from
## one frame to the next, because some frames had no inner step and others two frames' worth.
func test_it_does_not_jerk_behind_an_even_gallop() -> void:
	for rate: int in RATES:
		var chain := _chain()
		var at := _drag(chain, START, RUN, 2.0, rate)
		var last := chain.points[COUNT - 1] - at
		var quickest := 0.0
		for i in rate:
			at = _drag(chain, at, RUN, 1.0 / rate, rate)
			var now := chain.points[COUNT - 1] - at
			quickest = maxf(quickest, now.distance_to(last) * rate)
			last = now
		assert_true(
			quickest < 2.5, "%d Hz: the end moves %.1f m/s about the bit" % [rate, quickest]
		)


func test_uneven_frames_leave_an_even_gallop_even() -> void:
	# A long frame after a short one must not add speed to the chain.
	var chain := _chain()
	var at := START
	var last := Vector3.ZERO
	var quickest := 0.0
	for i in 400:
		var delta := 0.005 if i % 3 == 0 else 0.0125
		at += RUN * delta
		chain.advance(delta, at)
		var now := chain.points[COUNT - 1] - at
		if i > 250:
			quickest = maxf(quickest, now.distance_to(last) / delta)
		last = now
	assert_true(quickest < 1.5, "the end moves %.1f m/s about the bit" % quickest)


func test_uneven_frames_do_not_throw_it_about() -> void:
	# Real frames come late and early, now and then one right after another.
	var dice := RandomNumberGenerator.new()
	for number in 10:
		dice.seed = number
		var chain := _chain()
		var at := START
		var highest := -INF
		var worst := 0.0
		for i in 300:
			var delta := 0.0002 if dice.randf() < 0.1 else dice.randf_range(0.004, 0.033)
			at += (RUN if i % 100 < 70 else Vector3.ZERO) * delta
			chain.advance(delta, at)
			highest = maxf(highest, chain.points[COUNT - 1].y - at.y)
			worst = maxf(worst, _worst_give(chain))
		assert_true(highest < LINK * COUNT, "play %d: the end flew %.1f m up" % [number, highest])
		assert_true(worst < 0.2, "play %d: a link gave %.0f%%" % [number, worst * 100.0])


func test_a_teleport_hangs_it_anew_and_a_gallop_does_not() -> void:
	var chain := _chain()
	_drag(chain, START, RUN, 1.0, 60)
	var far := Vector3(40.0, 2.0, 7.0)
	chain.advance(1.0 / 60.0, far)
	for i in COUNT:
		var want := far + Vector3.DOWN * (LINK * i)
		assert_true(chain.points[i].distance_to(want) < 0.01, "link %d came along" % i)
	# One slow frame at a gallop, a sixth of a second: it must keep trailing.
	chain = _chain()
	var at := _drag(chain, START, RUN, 1.0, 60)
	at += RUN / 6.0
	chain.advance(1.0 / 6.0, at)
	var behind := chain.points[COUNT - 1].z - at.z
	assert_true(behind > 0.3, "%.2f m behind after a slow frame" % behind)
