extends "res://tests/test_case.gd"
## The spray's clock in a fight that never pauses (#11): a piece starts on
## the blow after half a minute of blows, as it did after the first one.

const FRAME := 1.0 / 144.0
## Two blows within one piece's life, so there is always something in the air.
const FRAMES_PER_BLOW := 40


func test_pieces_keep_their_age_in_a_fight_that_never_pauses() -> void:
	var life := HitTable.limit(&"particle_seconds")
	var spray := HitSpray.new()
	tree.root.add_child(spray)
	spray.set_process(false)
	var clock := 0.0
	var born: Array[float] = []
	born.resize(spray.multimesh.instance_count)
	var started := 0
	var worst := 0.0
	var early := 0
	for frame in 144 * 30:
		if frame % FRAMES_PER_BLOW == 0:
			spray.burst(_hit(), 1.0)
			# All on one physics tick, so it counts every piece so far.
			for i in range(started, spray.started):
				born[i % born.size()] = clock
			started = spray.started
		spray._process(FRAME)
		if frame % 7 == 0:
			var now: float = spray._paint.get_shader_parameter(&"now")
			for i in spray.multimesh.visible_instance_count:
				var shown := now - _half(spray._flights[i].a)
				if clock - born[i] < life:
					worst = maxf(worst, absf(shown - (clock - born[i])))
				elif shown < life - 0.001:
					early += 1
		clock += FRAME
	assert_true(started > 2 * born.size(), "every piece was used again: %d" % started)
	assert_true(worst < 0.001, "a piece is %.4f s away from its real age" % worst)
	assert_eq(early, 0, "a piece that has landed never comes back")
	spray.queue_free()


## The number as the graphics card keeps it.
func _half(value: float) -> float:
	var bytes := PackedByteArray([0, 0])
	bytes.encode_half(0, value)
	return bytes.decode_half(0)


func _hit() -> Dictionary:
	return {
		"made_of": &"sluagh",
		"from": Vector3.ZERO,
		"at": Vector3(0, 1, -2),
		"ground": Vector3(0, 0, -2),
		"radius": 0.4,
		"pieces": 14,
		"dust": 4,
	}
