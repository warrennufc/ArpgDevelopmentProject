extends "res://tests/test_case.gd"
## Key sampling, interrupts and the exact spring.


func _track(times: Array, xs: Array) -> MoveTrack:
	var track := MoveTrack.new()
	track.times = PackedFloat32Array(times)
	for x: float in xs:
		track.values.append(Vector3(x, 0.0, 0.0))
	return track


func test_curve_hits_keys_and_never_overshoots() -> void:
	var track := _track([0.0, 0.1, 0.5, 0.6], [0.0, 1.0, 1.0, -2.0])
	assert_almost_eq(track.sample(0.1).x, 1.0)
	assert_almost_eq(track.sample(0.6).x, -2.0)
	assert_almost_eq(track.sample(9.0).x, -2.0)
	for i in 61:
		var x := track.sample(i * 0.01).x
		assert_true(x <= 1.0001 and x >= -2.0001, "at %.2f: %.3f" % [i * 0.01, x])


func test_interrupt_does_not_pop() -> void:
	var move := KeyedMove.new()
	move.duration = 1.0
	move.tracks = [_track([0.0, 0.5, 1.0], [0.0, 1.0, 0.0])]
	var player := MovePlayer.new()
	player.play(move)
	for i in 30:
		player.advance(1.0 / 60.0)
	var held := player.values[0].x
	assert_almost_eq(held, 1.0, 0.01)
	player.play(null)
	var last := held
	for i in 12:
		player.advance(1.0 / 60.0)
		assert_true(absf(player.values[0].x - last) < 0.25, "frame %d" % i)
		last = player.values[0].x
	assert_almost_eq(last, 0.0)


func test_directional_move_turns_with_the_blow() -> void:
	var move := KeyedMove.new()
	move.directional = true
	move.duration = 1.0
	var track := MoveTrack.new()
	track.times = PackedFloat32Array([0.0, 0.1])
	track.values = PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.0, 0.2)])
	move.tracks = [track]
	var player := MovePlayer.new()
	# From the left (a quarter turn anticlockwise): pushed to the right.
	player.play(move, PI * 0.5)
	player.advance(0.1)
	assert_almost_eq(player.values[0], Vector3(0.2, 0.0, 0.0))


func test_spring_is_the_same_at_any_rate() -> void:
	for damping: float in [0.4, 1.0]:
		var slow := DampedSpring.new()
		var fast := DampedSpring.new()
		for i in 30:
			slow.step(Vector3.ONE, 2.0, damping, 1.0 / 60.0)
			fast.step(Vector3.ONE, 2.0, damping, 1.0 / 120.0)
			fast.step(Vector3.ONE, 2.0, damping, 1.0 / 120.0)
		assert_almost_eq(slow.value, fast.value, 0.0005)
