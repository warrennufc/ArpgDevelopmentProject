class_name Gait
extends RefCounted
## Pure gait maths: when each leg steps, and how long and how often.
##
## No nodes and no state, so it can be unit tested on its own. Legs are
## numbered front to back in pairs: even = left, odd = right (0 = left front,
## 1 = right front, 2 = left behind it ...). A leg's phase runs 0..1 over one
## stride: 0 is touchdown, it stands until the duty factor, then swings.

enum Quad { WALK, TROT, CANTER, GALLOP }

const GRAVITY := 9.81
## Touchdown offsets for LF, RF, LH, RH, one row per Quad gait. Neighbouring
## rows are close enough to slide between without a leg stepping backwards.
## Walk: LH, LF, RH, RF a quarter stride apart (lateral sequence). Trot:
## diagonal pairs. Canter: LH, then RH + LF, then RF. Canter and gallop are
## written here for the right lead: see lead_offset().
const QUAD_OFFSETS: Array[Vector4] = [
	Vector4(0.25, 0.75, 0.0, 0.5),
	Vector4(0.5, 1.0, 0.0, 0.5),
	Vector4(0.34, 0.64, 0.0, 0.3),
	Vector4(0.44, 0.58, 0.0, 0.14),
]


## Fills out with the touchdown offset of every leg. quad_gait is a Quad value
## and may sit between two while the gait changes. wave delays each pair
## behind the first a little (many-legged gaits only), so groups ripple. leads
## says for each leg which lead it canters or gallops on: 1 right, -1 left, and
## between the two while it changes over.
static func fill_offsets(
	out: PackedFloat32Array,
	leg_count: int,
	quad_gait: float = 0.0,
	wave: float = 0.0,
	leads := Vector4.ONE
) -> void:
	if leg_count == 4:
		var row := clampi(int(quad_gait), 0, QUAD_OFFSETS.size() - 2)
		var blend := clampf(quad_gait - row, 0.0, 1.0)
		var mixed := QUAD_OFFSETS[row].lerp(QUAD_OFFSETS[row + 1], blend)
		for i in 4:
			out[i] = lead_offset(mixed, i, leads[i])
		return
	for i in leg_count:
		out[i] = 0.5 * group_of(i) + wave * _pair_of(i)


## Touchdown offset of one leg on the lead that lead says (1 right, -1 left). The
## left lead is the right one mirrored, half a stride on. Half a stride on is
## what makes both the same in walk and trot, which have no lead, and keeps the
## way from one lead to the other short: a fifth of a stride in the canter.
static func lead_offset(right: Vector4, leg: int, lead: float) -> float:
	var left := right[leg ^ 1] + (0.5 if leg & 1 else -0.5)
	return lerpf(left, right[leg], 0.5 + 0.5 * lead)


## Alternating group (0 or 1): left and right swap, and so does every pair
## behind. Gives a biped walk, tripods on 6 legs and tetrapods on 8.
static func group_of(leg: int) -> int:
	return (_pair_of(leg) + leg) & 1


static func _pair_of(leg: int) -> int:
	return leg >> 1


static func phase(cycle: float, offset: float) -> float:
	return fposmod(cycle - offset, 1.0)


## Speed made size-free (v^2 / g L), so a pony and a carthorse change gait at
## the same number.
static func froude(speed: float, leg_length: float) -> float:
	return speed * speed / (GRAVITY * maxf(leg_length, 0.01))


## Metres covered per full stride: leg length * factor * Fr ^ exponent. Animals
## of different size move alike at the same Froude number (Alexander and Jayes,
## 1983), so one pair of numbers fits a body plan at every scale.
static func stride_length(
	speed: float, leg_length: float, factor: float, exponent: float, shortest: float
) -> float:
	return leg_length * maxf(shortest, factor * pow(froude(speed, leg_length), exponent))


## Which four-legged gait suits this speed. changes holds the Froude numbers
## of walk-trot, trot-canter and canter-gallop. The current gait is kept until
## the number is a tenth past the change, so a mob at the edge doesn't flicker.
static func pick_quad(froude_number: float, current: int, changes: PackedFloat32Array) -> int:
	var gait := current
	while gait < changes.size() and froude_number > changes[gait] * 1.1:
		gait += 1
	while gait > 0 and froude_number < changes[gait - 1] * 0.9:
		gait -= 1
	return gait


## Feet on the ground at this point of the cycle.
static func feet_down(offsets: PackedFloat32Array, cycle: float, duty: float) -> int:
	var count := 0
	for offset in offsets:
		if phase(cycle, offset) < duty:
			count += 1
	return count


## Foot height over a swing, 0..1. Peaks early: the foot is snatched up, then
## reaches forward and comes down.
static func swing_lift(t: float) -> float:
	var early := 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 1.35)
	return pow(maxf(sin(PI * early), 0.0), 1.3)
