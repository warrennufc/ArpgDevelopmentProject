class_name LocomotionMath
extends RefCounted
## Pure maths for the hero's movement animation: no scene, no state, so all of
## it is unit tested. Angles are radians. Yaw 0 looks along +Z (the bodies'
## front) and grows counter-clockwise seen from above, like Node3D.rotation.y.

const LN2 := 0.69314718


## Yaw of a ground direction for a body whose front is +Z.
static func yaw_of(direction: Vector3) -> float:
	return atan2(direction.x, direction.z)


## Ground direction a body with this yaw looks along.
static func direction_of(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Critically damped spring toward zero, solved exactly so that two half ticks
## give the same answer as one whole tick. Works on float and Vector3.
## Returns [value, velocity]. The remaining offset halves about every halflife.
static func spring_decay(value: Variant, velocity: Variant, halflife: float, delta: float) -> Array:
	var y := 2.0 * LN2 / maxf(halflife, 0.0001)
	var j: Variant = velocity + value * y
	var e := exp(-y * delta)
	return [(value + j * delta) * e, (velocity - j * (y * delta)) * e]


## Eases a value toward a target; frame-rate independent.
static func damp(value: float, target: float, halflife: float, delta: float) -> float:
	return lerpf(target, value, exp(-LN2 * delta / maxf(halflife, 0.0001)))


## Rotation as axis * angle, always the short way round.
static func rotation_vector(q: Quaternion) -> Vector3:
	var p := -q if q.w < 0.0 else q
	var axis := Vector3(p.x, p.y, p.z)
	var s := axis.length()
	if s < 0.000001:
		return axis * 2.0
	return axis * (2.0 * atan2(s, p.w) / s)


static func from_rotation_vector(v: Vector3) -> Quaternion:
	var angle := v.length()
	if angle < 0.000001:
		return Quaternion.IDENTITY
	return Quaternion(v / angle, angle)


## Where the hips should point relative to the aim, for a travel direction
## relative to the aim. Running forward the hips turn toward the travel; running
## backward they turn so the hero backpedals; both stop at the twist limit.
static func hips_offset(travel: float, backward: bool, limit: float) -> float:
	if backward:
		return clampf(wrapf(travel + PI, -PI, PI), -limit, limit)
	return clampf(travel, -limit, limit)


## Whether the hero backpedals. It takes a clear change of direction to switch,
## so travel hovering round square-on to the aim never flickers.
static func is_backward(travel: float, was_backward: bool, enter: float, leave: float) -> bool:
	return absf(travel) > (leave if was_backward else enter)


## Shares of the forward, right, backward and left loops for a travel direction
## relative to the hips (radians, clockwise: 0 forward, PI / 2 to the right).
static func direction_weights(clockwise: float) -> Vector4:
	var turn := fposmod(clockwise, TAU) / (PI / 2.0)
	var first := int(turn) % 4
	var share := turn - floorf(turn)
	var weights := Vector4.ZERO
	weights[first] = 1.0 - share
	weights[(first + 1) % 4] += share
	return weights


## Shares of loops sorted by native speed: the two either side of speed.
static func speed_weights(speeds: PackedFloat32Array, speed: float) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	weights.resize(speeds.size())
	if speeds.is_empty():
		return weights
	if speed <= speeds[0]:
		weights[0] = 1.0
		return weights
	for i in range(1, speeds.size()):
		if speed < speeds[i]:
			var share := smoothstep(speeds[i - 1], speeds[i], speed)
			weights[i - 1] = 1.0 - share
			weights[i] = share
			return weights
	weights[speeds.size() - 1] = 1.0
	return weights


## Splits a speed into playback rate and stride scale, given the blended loops'
## own stride (metres per cycle) and cadence (cycles per second). rates is the
## natural window (lowest, highest); past it the stride grows to max_stride, and
## only then does the rate rise further, so the feet always cover the ground
## exactly. Returns (rate, stride scale).
static func rate_and_stride(
	speed: float, stride: float, cadence: float, rates: Vector2, max_stride: float
) -> Vector2:
	var native := stride * cadence
	if native < 0.01:
		return Vector2.ONE
	var rate := clampf(speed / native, rates.x, rates.y)
	rate = maxf(rate, speed / (native * max_stride))
	return Vector2(rate, speed / (native * rate))


## True while phase is inside a planted window (start, length), both 0 to 1.
static func in_window(phase: float, start: float, length: float) -> bool:
	return fposmod(phase - start, 1.0) < length


## Blends angles or phases that wrap round at period, weighted.
static func blend_wrapped(
	values: PackedFloat32Array, weights: PackedFloat32Array, period: float
) -> float:
	var total := Vector2.ZERO
	for i in values.size():
		total += Vector2.from_angle(values[i] / period * TAU) * weights[i]
	return fposmod(total.angle() / TAU * period, period)


## Lean of the body as a ground vector (direction, length = radians) from the
## acceleration it is under, softly limited.
static func lean_from_acceleration(accel: Vector3, gain: float, limit: float) -> Vector3:
	var pull := flat(accel) * gain / 9.81
	var size := pull.length()
	if size < 0.0001:
		return Vector3.ZERO
	return pull / size * (limit * tanh(size / limit))


## Tilts upright things toward a ground vector by its length in radians.
static func tilt(lean: Vector3) -> Quaternion:
	return from_rotation_vector(Vector3.UP.cross(lean))


## Interior knee angle (radians, PI = straight) that puts the ankle at distance.
static func knee_angle(thigh: float, shin: float, distance: float) -> float:
	var d := clampf(distance, absf(thigh - shin) + 0.001, thigh + shin - 0.0001)
	return acos(clampf((thigh * thigh + shin * shin - d * d) / (2.0 * thigh * shin), -1.0, 1.0))


## Smooth path from one point to another, leaving at start_velocity and
## arriving at rest. t runs 0 to 1 over duration seconds.
static func hermite(
	from: Vector3, start_velocity: Vector3, to: Vector3, t: float, duration: float
) -> Vector3:
	var u := 1.0 - t
	var ease := t * t * (3.0 - 2.0 * t)
	return from.lerp(to, ease) + start_velocity * (duration * t * u * u)


## Value of a [[seconds, value], ...] curve, straight lines between the points.
static func curve_at(points: Array, seconds: float) -> float:
	if points.is_empty():
		return 0.0
	if seconds <= float(points[0][0]):
		return points[0][1]
	for i in range(1, points.size()):
		if seconds < float(points[i][0]):
			var share := inverse_lerp(points[i - 1][0], points[i][0], seconds)
			return lerpf(points[i - 1][1], points[i][1], share)
	return points[-1][1]
