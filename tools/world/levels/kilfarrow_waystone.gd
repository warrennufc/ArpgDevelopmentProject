extends RefCounted
## Kilfarrow's waypoint (World & Levels tool, not shipped): a pale standing stone, older
## than the town that was built round it. Ogham is cut up the corner it turns to the
## street, a ringed cross was added later over the niche, and in the niche the ember
## burns. It stands in a ring of worn flags. Its origin is the foot of the stone, the
## ember on the axis.
##
## References: the ogham stones of Ardmore and Kilmalkedar, the cross slabs of Reask.
## Original work; the strokes spell nothing (PLACEHOLDER until Story gives the words).

const KIT := preload("res://tools/world/levels/city_kit.gd")
const SPLIT := preload("res://tools/world/levels/split_stone.gd")
const PALE := Color(0.45, 0.437, 0.405, 0.25)
const CUT := Color(0.075, 0.07, 0.075, 0.0)
const FLAG := Color(0.175, 0.166, 0.158, 0.25)
const GLOW_LOW := Color(0.5, 0.16, 0.03, 0.0)
const GLOW_HIGH := Color(0.16, 0.05, 0.015, 0.0)
## Turned so that the broad face and the lettered corner both look at the fixed camera.
const YAW := 0.5
const TALL := 2.95
## Half the stone's thickness, and how deep the niche's back lies behind the middle.
const DEEP := 0.23
const BACK := -0.13
## The niche: foot, spring of its arch, half width.
const NICHE := Vector3(1.3, 1.68, 0.21)
const EMBER_AT := Vector3(0.02, 1.46, 0.036)

var st := SurfaceTool.new()
var hot := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var turn := Transform3D(Basis(Vector3.UP, YAW), Vector3.ZERO)


func mesh(stone: Material, glass: Material) -> Mesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	hot.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 1500
	_stone()
	_niche()
	_ogham()
	_ringed_cross(Vector2(-0.02, 2.24), 0.24)
	_flags()
	var out := st.commit()
	out.surface_set_material(0, stone)
	out = hot.commit(out)
	out.surface_set_material(1, glass)
	return out


## The stone's left and right edges at a height: it narrows, leans a little and is not even.
func _edge(y: float, side: float) -> float:
	var half := lerpf(0.52, 0.36, pow(clampf(y / TALL, 0.0, 1.0), 1.5))
	return side * half + 0.03 * sin(y * 2.3 + side) + 0.02 * y


func _thick(y: float) -> float:
	return DEEP * lerpf(1.1, 0.8, clampf(y / TALL, 0.0, 1.0)) if y > 1.9 else DEEP


func _niche_half(y: float) -> float:
	if y < NICHE.x or y > NICHE.y + NICHE.z:
		return 0.0
	return NICHE.z if y <= NICHE.y else sqrt(maxf(NICHE.z ** 2 - (y - NICHE.y) ** 2, 0.0))


func _tone(y: float) -> Color:
	# Damp and green at the foot, weathered pale above.
	var k := lerpf(0.5, 1.0, smoothstep(0.0, 0.9, y)) * rng.randf_range(0.94, 1.05)
	var wet := Color(0.86, 1.0, 0.84) if y < 0.4 else Color.WHITE
	return Color(PALE.r * k * wet.r, PALE.g * k * wet.g, PALE.b * k * wet.b, PALE.a)


func _put(into: SurfaceTool, q: Array, col: Color, out: Vector3) -> void:
	KIT.quad(into, turn * q[0], turn * q[1], turn * q[2], turn * q[3], col, turn.basis * out)


func _stone() -> void:
	var rows := [-0.3, 0.4, 0.9, NICHE.x, NICHE.y]
	for k in range(1, 7):
		rows.append(NICHE.y + NICHE.z * sin(PI * 0.5 * k / 6.0))
	rows.append_array([2.15, 2.5])
	for i in range(rows.size() - 1):
		var y0: float = rows[i]
		var y1: float = rows[i + 1]
		var tone := _tone((y0 + y1) * 0.5)
		var z0 := _thick(y0)
		var z1 := _thick(y1)
		var n0 := _niche_half(y0) if y0 >= NICHE.x else 0.0
		var n1 := _niche_half(y1) if y0 >= NICHE.x else 0.0
		for s: float in [-1.0, 1.0]:
			_put(
				st,
				[
					Vector3(s * n0, y0, z0),
					Vector3(_edge(y0, s), y0, z0),
					Vector3(_edge(y1, s), y1, z1),
					Vector3(s * n1, y1, z1)
				],
				tone,
				Vector3.BACK
			)
			_put(
				st,
				[
					Vector3(_edge(y0, s), y0, z0),
					Vector3(_edge(y0, s), y0, -z0),
					Vector3(_edge(y1, s), y1, -z1),
					Vector3(_edge(y1, s), y1, z1)
				],
				tone,
				Vector3.RIGHT * s
			)
		_put(
			st,
			[
				Vector3(_edge(y0, -1), y0, -z0),
				Vector3(_edge(y0, 1), y0, -z0),
				Vector3(_edge(y1, 1), y1, -z1),
				Vector3(_edge(y1, -1), y1, -z1)
			],
			tone,
			Vector3.FORWARD
		)
	# The head: broken to a slant long ago, higher on the lettered side.
	var foot: float = rows[-1]
	var z := _thick(foot)
	var top := [
		Vector2(_edge(foot, -1), foot),
		Vector2(-0.27, 2.68),
		Vector2(0.1, 2.86),
		Vector2(0.3, TALL),
		Vector2(_edge(foot, 1) + 0.015, 2.74),
		Vector2(_edge(foot, 1), foot)
	]
	var heart := Vector2(0.06, 2.6)
	for i in range(top.size()):
		var p: Vector2 = top[i]
		var q: Vector2 = top[(i + 1) % top.size()]
		for s: float in [-1.0, 1.0]:
			KIT.tri(
				st,
				turn * Vector3(p.x, p.y, s * z),
				turn * Vector3(q.x, q.y, s * z),
				turn * Vector3(heart.x, heart.y, s * z),
				_tone(2.6),
				turn.basis * Vector3(0, 0, s)
			)
		if i < top.size() - 1:
			var mid := (p + q) * 0.5 - heart
			_put(
				st,
				[
					Vector3(p.x, p.y, z),
					Vector3(q.x, q.y, z),
					Vector3(q.x, q.y, -z),
					Vector3(p.x, p.y, -z)
				],
				_tone(2.9),
				Vector3(mid.x, mid.y, 0)
			)


## The hole the ember sits in: its sides are stone, its back is lit.
func _niche() -> void:
	var ring: Array[Vector2] = [Vector2(-NICHE.z, NICHE.x), Vector2(NICHE.z, NICHE.x)]
	for k in range(9):
		var a := PI * k / 8.0
		ring.append(Vector2(cos(a), sin(a)) * NICHE.z + Vector2(0, NICHE.y))
	var heart := Vector2(0, lerpf(NICHE.x, NICHE.y, 0.6))
	for i in range(ring.size()):
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var inward := heart - (p + q) * 0.5
		var tone := Color(0.3, 0.2, 0.13, 0.0)
		_put(
			st,
			[
				Vector3(p.x, p.y, DEEP),
				Vector3(q.x, q.y, DEEP),
				Vector3(q.x, q.y, BACK),
				Vector3(p.x, p.y, BACK)
			],
			tone,
			Vector3(inward.x, inward.y, 0)
		)
		var high := clampf(((p.y + q.y) * 0.5 - NICHE.x) / 0.5, 0.0, 1.0)
		KIT.tri(
			hot,
			turn * Vector3(p.x, p.y, BACK),
			turn * Vector3(q.x, q.y, BACK),
			turn * Vector3(heart.x, heart.y, BACK),
			GLOW_LOW.lerp(GLOW_HIGH, high),
			turn.basis * Vector3.BACK
		)


## A cut in the broad face from `a` to `c`, or round the corner when it runs past it.
func _cut(a: Vector2, c: Vector2, wide: float) -> void:
	var side := (c - a).normalized().orthogonal() * wide * 0.5
	var q := []
	for p: Vector2 in [a - side, c - side, c + side, a + side]:
		q.append(Vector3(p.x, p.y, _thick(p.y) + 0.006))
	_put(st, q, CUT, Vector3.BACK)


## Strokes in groups of one to five along the corner: on the broad face, on the narrow
## one, or slantwise across both.
func _ogham() -> void:
	var y := 0.62
	var groups := [[3, 0], [1, 2], [4, 1], [2, 0], [5, 2], [2, 1], [3, 0], [1, 2]]
	for g: Array in groups:
		for k in range(int(g[0])):
			if y > 2.55:
				return
			var x := _edge(y, 1.0)
			var z := _thick(y)
			var slant := 0.07 if g[1] == 2 else 0.0
			if g[1] != 1:
				_cut(Vector2(x + 0.004, y), Vector2(x - 0.19, y - slant), 0.045)
			if g[1] != 0:
				var far := -z + 0.05
				_put(
					st,
					[
						Vector3(x + 0.008, y - 0.022, z + 0.005),
						Vector3(x + 0.008, y - 0.022 + slant, far),
						Vector3(x + 0.008, y + 0.022 + slant, far),
						Vector3(x + 0.008, y + 0.022, z + 0.005)
					],
					CUT,
					Vector3.RIGHT
				)
			y += 0.088
		y += 0.075


func _ringed_cross(c: Vector2, r: float) -> void:
	for k in range(16):
		var a := TAU * k / 16.0
		var n := TAU * (k + 1.1) / 16.0
		_cut(c + Vector2(cos(a), sin(a)) * r, c + Vector2(cos(n), sin(n)) * r, 0.035)
	_cut(c - Vector2(0, r * 0.72), c + Vector2(0, r * 0.72), 0.045)
	_cut(c - Vector2(r * 0.6, 0), c + Vector2(r * 0.6, 0), 0.045)


## A ring of worn flags trodden into the street; one is long gone, one has heaved.
func _flags() -> void:
	const COUNT := 9
	var a := 0.35
	for k in range(COUNT):
		var wide := TAU / COUNT * rng.randf_range(0.8, 1.2)
		var mid := a + wide * 0.5
		a += wide
		if k == 5 or a > 0.35 + TAU + 0.12:
			continue
		var half := Vector3(1.6 * tan(wide * 0.5), 0.09, rng.randf_range(0.34, 0.42))
		var planes := SPLIT.block(half, rng, 0.05, 2, 0.25)
		for s: float in [-1.0, 1.0]:  # cut to the ring: narrow at the foot of the stone
			var out := Vector3(s * cos(wide * 0.5), 0, -sin(wide * 0.5))
			planes.append(Plane(out, 1.15 * sin(wide * 0.5) - 0.025))
		var tip := Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
		var at := Transform3D(
			Basis(Vector3.UP, PI * 0.5 - mid) * tip,
			Vector3(cos(mid) * 1.15, -0.02, sin(mid) * 1.15)
		)
		var tone := FLAG * rng.randf_range(0.82, 1.18)
		var skin := func(_p: Vector3, n: Vector3, _i: int) -> Color:
			var lit := tone * lerpf(0.5, 1.0, smoothstep(0.1, 0.9, n.y))
			lit.a = FLAG.a
			return lit
		SPLIT.draw(st, at, SPLIT.weathered(planes, 0.04, rng), skin)
	# Packing stones jammed round the foot.
	for k in range(7):
		var way := TAU * (k + rng.randf_range(-0.2, 0.2)) / 7.0
		var spot := turn * Vector3(cos(way) * 0.62, 0.04, sin(way) * 0.36)
		KIT.rock(st, spot, Vector3(0.17, 0.13, 0.13), PALE * 0.55, rng)
