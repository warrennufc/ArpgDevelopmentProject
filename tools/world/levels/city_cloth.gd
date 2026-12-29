extends RefCounted
## Shop awnings of the Act 4 streets (World & Levels tool, not shipped): woven cloth that
## hangs. Nailed to a batten along the wall, laced to a pole that two raking struts hold
## up, sagging between them, with a short valance cut into tongues. Fire and three years
## of weather have had their share: on some a corner has torn loose and drops, and hems
## are scorched. The cloth itself is hospice_canvas.gd's sewn sheet.
##
## References: the shop pentices in 15th-century street scenes (a cloth on two struts over
## a drop-board counter); the madder, woad and saffron awnings of the High Street concept
## pack. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const CANVAS := preload("res://tools/world/levels/hospice_canvas.gd")
const POLE := Color(0.17, 0.12, 0.08, 0.0)
const SCORCH := Color(0.06, 0.05, 0.045, 0.0)
const VALANCE := 0.3


## From `back` (left and right on the wall) to `front` (left and right on the pole), in the
## space of xf. `looks` is any number: it decides how this one has fared.
static func awning(
	st: SurfaceTool, xf: Transform3D, back: Array, front: Array, cloth: Color, looks: int
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(looks)
	var tones: Array[float] = []
	for k in range(4):
		tones.append(rng.randf_range(0.86, 1.12))
	# How far the right-hand front corner has dropped from its pole.
	var torn := rng.randf_range(0.45, 0.8) if rng.randf() < 0.4 else 0.0
	var flip := rng.randf() < 0.5
	var sag := rng.randf_range(0.1, 0.17)
	var burnt := rng.randf_range(0.3, 1.0)
	var out := ((front[0] as Vector3) - (back[0] as Vector3)).normalized()
	var hang := func(u: float, v: float) -> Vector3:
		var a: Vector3 = (back[0] as Vector3).lerp(back[1], u)
		var p := a.lerp((front[0] as Vector3).lerp(front[1], u), v)
		p.y -= sag * sin(PI * u) * (0.25 + 0.75 * v) + 0.07 * sin(PI * v)
		p.y += 0.018 * sin(u * 26.0 + looks) * v
		var loose := smoothstep(0.45, 1.0, 1.0 - u if flip else u) * smoothstep(0.1, 1.0, v)
		return xf * (p + (Vector3.DOWN - out * 0.35) * torn * loose)
	var tone := func(u: float, v: float) -> Color:
		var c: Color = CANVAS.breadth(cloth, tones, u * 4.0, 1.0)
		return c.lerp(SCORCH, burnt * smoothstep(0.55, 1.1, v + 0.12 * sin(u * 17.0)))
	CANVAS.sheet(st, hang, tone, 12, 6, xf.basis * Vector3(0, 1, 0.3))
	# The valance: tongues of the same cloth along the front edge.
	var fringe := func(u: float, v: float) -> Vector3:
		var top: Vector3 = hang.call(u, 1.0)
		var long := VALANCE * (0.55 + 0.45 * absf(sin(u * PI * 7.0)))
		return top + xf.basis * (Vector3.DOWN * long + out * 0.03) * v
	var trim := func(u: float, v: float) -> Color:
		return (tone.call(u, 1.0) as Color) * (0.92 if v < 0.5 else 0.78)
	CANVAS.sheet(st, fringe, trim, 28, 1, xf.basis * Vector3(0, 0.1, 1))
	KIT.beam(st, xf * (back[0] as Vector3), xf * (back[1] as Vector3), 0.09, POLE)
	var over: Vector3 = ((front[1] as Vector3) - (front[0] as Vector3)).normalized() * 0.14
	KIT.beam(st, xf * (front[0] - over), xf * (front[1] + over), 0.07, POLE)


## An awning's two struts, from the wall under it out to the ends of its pole.
static func struts(st: SurfaceTool, xf: Transform3D, back: Array, front: Array) -> void:
	for k in range(2):
		var foot: Vector3 = back[k]
		foot.y = (front[k] as Vector3).y - 0.75
		KIT.beam(st, xf * foot, xf * (front[k] as Vector3), 0.08, POLE)


## A torn-down awning lying in folds over whatever is under it, between four corners.
static func fallen(st: SurfaceTool, corners: Array, cloth: Color) -> void:
	var tones: Array[float] = [1.05, 0.9, 1.0, 0.86]
	var lies := func(u: float, v: float) -> Vector3:
		var a: Vector3 = (corners[0] as Vector3).lerp(corners[1], u)
		var p := a.lerp((corners[3] as Vector3).lerp(corners[2], u), v)
		var fold := absf(sin(u * 9.0 + v * 4.0)) * 0.13 + absf(sin(v * 7.0 - u * 3.0)) * 0.1
		var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
		return p + Vector3(0.1 * sin(v * 11.0), 0.04 + fold * smoothstep(0.0, 0.2, edge), 0.0)
	var tone := func(u: float, _v: float) -> Color:
		return CANVAS.breadth(cloth, tones, u * 4.0, 1.0)
	CANVAS.sheet(st, lies, tone, 16, 12, Vector3.UP)
