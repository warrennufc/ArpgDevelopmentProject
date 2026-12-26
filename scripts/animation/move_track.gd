class_name MoveTrack
extends Resource
## Hand-set keys for one channel of a keyed move. Values are offsets added to
## the walking pose, so every move starts from wherever the body is.

## BODY and SHELL_POS are metres; *_ROT are degrees (pitch, yaw, roll). FREE.x
## and .y lift the left and right front foot off its IK plant (0..1) and carry
## it at FOOT_L / FOOT_R from its rest place; FREE.z curls all legs (death).
## GRIP opens the left (x) and right (y) claw, or the jaw (z). FADE.x dissolves.
enum Channel {
	BODY_POS,
	BODY_ROT,
	NECK_ROT,
	HEAD_ROT,
	TAIL_ROT,
	ARM_L_POS,
	ARM_R_POS,
	ARM_L_ROT,
	ARM_R_ROT,
	GRIP,
	SHELL_POS,
	SHELL_ROT,
	FREE,
	FOOT_L,
	FOOT_R,
	FADE,
}
const CHANNEL_COUNT := 16

@export var channel: Channel = Channel.BODY_POS
@export var times := PackedFloat32Array()
@export var values := PackedVector3Array()

var _slopes := PackedVector3Array()


## Value at time t: a smooth curve through the keys that never swings past
## them, held flat after the last key.
func sample(t: float) -> Vector3:
	var last := times.size() - 1
	if last < 0:
		return Vector3.ZERO
	if t >= times[last]:
		return values[last]
	if t <= times[0]:
		return values[0]
	if _slopes.size() != times.size():
		_slopes = _make_slopes()
	var i := 0
	while times[i + 1] < t:
		i += 1
	var width := times[i + 1] - times[i]
	var u := (t - times[i]) / width
	var u2 := u * u
	var u3 := u2 * u
	return (
		values[i] * (2.0 * u3 - 3.0 * u2 + 1.0)
		+ _slopes[i] * ((u3 - 2.0 * u2 + u) * width)
		+ values[i + 1] * (3.0 * u2 - 2.0 * u3)
		+ _slopes[i + 1] * ((u3 - u2) * width)
	)


func _make_slopes() -> PackedVector3Array:
	var count := times.size()
	var slopes := PackedVector3Array()
	slopes.resize(count)
	if count < 2:
		return slopes
	# Leaves the first key at speed, so a move shows on its very first frame.
	slopes[0] = (values[1] - values[0]) / (times[1] - times[0])
	for i in range(1, count - 1):
		var h0 := times[i] - times[i - 1]
		var h1 := times[i + 1] - times[i]
		var before := (values[i] - values[i - 1]) / h0
		var after := (values[i + 1] - values[i]) / h1
		for axis in 3:
			if before[axis] * after[axis] > 0.0:
				var w0 := 2.0 * h1 + h0
				var w1 := h1 + 2.0 * h0
				slopes[i][axis] = (w0 + w1) / (w0 / before[axis] + w1 / after[axis])
	return slopes
