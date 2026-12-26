class_name LegIK
extends RefCounted
## Closed-form leg solver: hip, one or two middle joints, ankle, foot.
##
## Three-bone legs (upper, middle, cannon) are reduced to a two-bone triangle
## by letting the upper bone and the cannon turn together. That keeps knee and
## hock folding as a pair, and no solution exists with a joint bent backwards.


## Writes hip, knee, (hock,) ankle, foot into joints starting at base. pole is
## the direction the first joint points to. Returns how far the foot falls
## short because it was out of reach (0 when it reaches).
static func solve(
	joints: PackedVector3Array,
	base: int,
	leg: LegSpec,
	hip: Vector3,
	foot: Vector3,
	ankle_dir: Vector3,
	pole: Vector3
) -> float:
	var ankle := foot + ankle_dir * leg.tip
	var line := ankle - hip
	var wanted := line.length()
	var along := line / wanted if wanted > 0.0001 else Vector3.DOWN
	var side := pole - along * pole.dot(along)
	if side.length_squared() < 0.0001:
		side = Vector3.UP - along * along.y
	side = side.normalized()

	var span := wanted
	var a := leg.upper
	var upper_angle := 0.0
	var mid_angle := 0.0
	var folded := false
	if leg.lower > 0.0:
		# The upper bone plus the cannon act as one rigid bone of length rigid.
		var tie := deg_to_rad(leg.lower_offset_deg)
		var vx := a + leg.lower * cos(tie)
		var vy := -leg.lower * sin(tie)
		var rigid := sqrt(vx * vx + vy * vy)
		span = clampf(wanted, absf(rigid - leg.middle) + 0.01, rigid + leg.middle - 0.0001)
		upper_angle = _corner(rigid, span, leg.middle) - atan2(vy, vx)
		mid_angle = -_corner(leg.middle, span, rigid)
		folded = upper_angle - tie >= mid_angle and wanted <= span + 0.0001
	if not folded:
		# Straight lower leg: a plain two-bone leg. Meets the folded case where
		# the last joint is exactly straight, so there is no jump between them.
		var b := leg.middle + leg.lower
		span = clampf(wanted, absf(a - b) + 0.01, leg.reach())
		upper_angle = _corner(a, span, b)
		mid_angle = -_corner(b, span, a)

	var knee := hip + (along * cos(upper_angle) + side * sin(upper_angle)) * a
	var mid := along * cos(mid_angle) + side * sin(mid_angle)
	joints[base] = hip
	joints[base + 1] = knee
	var at := base + 2
	if leg.lower > 0.0:
		joints[at] = knee + mid * leg.middle
		at += 1
	var short := wanted - span
	joints[at] = ankle - along * short
	joints[at + 1] = foot - along * short
	return absf(short)


## Angle at the corner between sides a and b of a triangle, opposite side c.
static func _corner(a: float, b: float, c: float) -> float:
	return acos(clampf((a * a + b * b - c * c) / (2.0 * a * b), -1.0, 1.0))
