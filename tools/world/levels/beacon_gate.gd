extends RefCounted
## The gate on the beacon stair (World & Levels tool, not shipped), built once and stood in
## two zones: at the head of the steps in Ballywrack and at their foot in the Wrack Mother's
## lair. The town has reared the stem and the sternpost of a wrecked galley either side of
## the way and bound their heads together, so one walks out between them as into a pair of
## jaws. The stem still has her bow planking on it, and that is the barricade.
## References: the whalebone arch at Whitby; the stems of the Skuldelev ships with the hood
## ends of their strakes still nailed on. Original work.
##
## Local +x runs to the far post (up the screen), +z out toward the stair: the camera sees
## that side. `y` is a yard (strand_timber.gd or anything over it) between begin and finish.

const SHORE := preload("res://tools/world/levels/shore_kit.gd")
const KIT := preload("res://tools/world/levels/city_kit.gd")

## Which way the gate looks: turned off the square of the road, or the camera would see it
## edge on and the two posts as one.
const LOOKS := Vector2(0.992, 0.126)
## Half the way between the posts at the ground.
const HALF := 2.5
## [out from the middle, height] up the inner line of each post.
const STEM := [
	[2.5, -0.5],
	[2.62, 0.6],
	[2.72, 1.7],
	[2.66, 2.8],
	[2.42, 3.85],
	[1.98, 4.8],
	[1.36, 5.6],
	[0.6, 6.2],
	[-0.2, 6.45],
	[-0.85, 6.5],
	[-1.4, 6.85],
	[-1.7, 7.4]
]
const STERN := [
	[2.5, -0.5],
	[2.58, 0.6],
	[2.62, 1.6],
	[2.52, 2.6],
	[2.26, 3.6],
	[1.8, 4.5],
	[1.16, 5.25],
	[0.35, 5.8]
]
const SALT := Color(0.42, 0.385, 0.325, 0.0)
const TARRED := Color(0.07, 0.058, 0.048, 0.0)
const RED := Color(0.115, 0.07, 0.055, 0.0)
const STONE := Color(0.33, 0.325, 0.3, 0.0)
const BELL := Color(0.27, 0.28, 0.19, 0.0)
const RAGS := [
	Color(0.44, 0.41, 0.33, 0.0),
	Color(0.3, 0.14, 0.09, 0.0),
	Color(0.46, 0.44, 0.38, 0.0),
	Color(0.4, 0.3, 0.14, 0.0),
	Color(0.48, 0.45, 0.38, 0.0)
]

var y: Object


func _init(yard: Object) -> void:
	y = yard


static func face_from(x: float, north: float) -> Array:
	return [x + LOOKS.x * 50.0, north + LOOKS.y * 50.0]


func build() -> void:
	_post(1.0, STEM, Vector2(0.46, 0.66), Vector2(0.34, 0.42))
	_post(-1.0, STERN, Vector2(0.42, 0.58), Vector2(0.26, 0.28))
	_crown()
	_bow()
	_low_side()
	for s: float in [1.0, -1.0]:
		_footing(s)
		_stakes(s)
		_hang_lantern(s)
	_bell(Vector3(0.0, 3.25, 0.0))


# --- the two posts ------------------------------------------------------------


func _curve(s: float, line: Array, from: float, to: float, steps: int) -> Array:
	var base: float = y.ground(s * HALF, 0.0)
	var out := []
	for k in range(steps + 1):
		var t := lerpf(from, to, float(k) / steps) * (line.size() - 1)
		var i := mini(int(t), line.size() - 2)
		var p: Array = []
		for j in [i - 1, i, i + 1, i + 2]:
			var q: Array = line[clampi(j, 0, line.size() - 1)]
			p.append(Vector2(q[0], q[1]))
		var at: Vector2 = p[1].cubic_interpolate(p[2], p[0], p[3], t - i)
		out.append(Vector3(s * at.x, base + at.y, 0.0))
	return out


func _post(s: float, line: Array, foot: Vector2, head: Vector2) -> void:
	# Payed with tar to her old waterline, bare and salt-white over it.
	var wet := 0.3
	var cut := foot.lerp(head, wet)
	y.sweep(_curve(s, line, 0.0, wet, 5), Vector3.BACK, foot, cut, TARRED * 1.5)
	y.sweep(_curve(s, line, wet, 0.76, 13), Vector3.BACK, cut, head, SALT * 1.15)
	var tip := Vector2(0.07, 0.09) if s > 0.0 else head * 0.85
	y.sweep(_curve(s, line, 0.76, 1.0, 8), Vector3.BACK, head, tip, SALT * 1.15)
	# The apron inside it, scarfed on and shorter, a step darker.
	var apron := []
	for p: Vector3 in _curve(s, line, 0.05, 0.5, 10):
		apron.append(p - Vector3(s * 0.36, 0, 0))
	y.sweep(apron, Vector3.BACK, Vector2(0.28, 0.2), Vector2(0.18, 0.1), SALT * 0.62)
	for t: float in [0.2, 0.34, 0.5] if s > 0.0 else [0.24, 0.46]:
		_lashing(_curve(s, line, t, t + 0.045, 4), 0.42 - 0.16 * t, Color(0.3, 0.245, 0.15, 0.0))


## Turns of rope round something, along `pts`.
func _lashing(pts: Array, r: float, col: Color) -> void:
	for k in range(pts.size()):
		var way: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var a := Vector3.BACK
		var c := way.cross(a).normalized()
		var ring := []
		var thick := []
		for j in range(13):
			var ang := TAU * j / 12.0
			ring.append(pts[k] + a * cos(ang) * r * 0.8 + c * sin(ang) * r)
			thick.append(0.05)
		SHORE.tube(y.st, ring, thick, col * y.rng.randf_range(0.8, 1.15), 5)


## Where stem and sternpost cross: a fat seizing, and its tails blowing off it.
func _crown() -> void:
	var stem: Array = _curve(1.0, STEM, 0.67, 0.73, 4)
	_lashing(stem, 0.36, Color(0.3, 0.24, 0.14, 0.0))
	var knot: Vector3 = stem[2]
	for k in range(5):
		var at := knot + Vector3(y.rng.randf_range(-0.35, 0.35), -0.3, 0.24 * (k % 2 * 2 - 1))
		_rag(at, y.rng.randf_range(0.8, 1.35), 0.24, RAGS[k])


# --- her bow, and the low side ------------------------------------------------


## A point on the bow's planking: `l` metres aft of the stem, `h` over the ground.
func _flank(l: float, h: float) -> Vector3:
	var heel := STEM[clampi(roundi(h / 1.05 + 0.5), 0, 5)] as Array
	var along: float = heel[0] + 0.16 + l * 0.62 + 0.055 * l * l
	var z := 0.16 + 0.95 * (1.0 - exp(-l * 0.62)) + 0.13 * h * (1.0 - exp(-l))
	var p: Vector3 = y.on_ground(along, z)
	# She stands on her own line, not on every hump.
	p.y = lerpf(y.ground(HALF, 0.0), p.y, 0.6) + h - 0.045 * l * l
	return p


func _bow() -> void:
	var lengths := [5.0, 4.7, 4.9, 3.9, 4.2, 3.0, 2.4, 2.6, 1.5, 1.2, 0.7]
	for i in range(lengths.size()):
		var reach: float = lengths[i]
		var h := 0.15 + i * 0.4
		var pts := []
		for k in range(10):
			var l := reach * k / 9.0
			pts.append(_flank(l, h + 0.05 * l) + Vector3(0, 0, 0.035 * (i % 2)))
		var tone := TARRED * 1.9
		if i >= 3:
			tone = SALT * y.rng.randf_range(0.6, 0.85)
		if i in [5, 6]:
			tone = RED.lerp(SALT * 0.6, y.rng.randf_range(0.1, 0.3))
		var lean := Vector3(0, 1.0, 0.24).normalized()
		var size := Vector2(0.45, 0.075)
		y.sweep(pts, lean, size * 0.85, size, tone)
		var way: Vector3 = (pts[9] - pts[8]).normalized()
		y._tear(pts[9] - lean * 0.21, pts[9] + lean * 0.21, way, Vector3.BACK, 0.7, tone)
	# Her frames behind, the longest still standing over the torn strakes.
	var tops := [4.9, 4.5, 3.3, 3.0]
	for k in range(tops.size()):
		var l := 0.75 + k * 1.05
		var pts := []
		for j in range(7):
			var h := lerpf(-0.3, tops[k], j / 6.0)
			pts.append(_flank(l, h) - Vector3(0, 0, 0.16) + Vector3(0.02 * h * h, 0, 0.0))
		var tone: Color = SALT * y.rng.randf_range(0.5, 0.72)
		y.sweep(pts, Vector3.RIGHT, Vector2(0.24, 0.22), Vector2(0.17, 0.15), tone)
		var half := Vector3(0.08, 0, 0)
		y._tear(pts[6] - half, pts[6] + half, Vector3(0.1, 1, 0), Vector3.BACK, 0.4, tone)


## A hatch cover stood on its edge against the work: a heavy frame round a grating.
func _hatch(foot: Vector3, turn: float, wide: float, tall: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -0.42), foot)
	var tone := SALT * 0.85
	for s: float in [-1.0, 1.0]:
		var x := s * wide * 0.5
		var side := [t * Vector3(x, -0.1, 0), t * Vector3(x, tall, 0)]
		y.sweep(side, t.basis.x, Vector2(0.18, 0.15), Vector2(0.18, 0.15), tone)
	for h: float in [0.06, tall - 0.09]:
		var bar := [t * Vector3(-wide * 0.5, h, 0.02), t * Vector3(wide * 0.5, h, 0.02)]
		y.sweep(bar, t.basis.y, Vector2(0.18, 0.15), Vector2(0.18, 0.15), tone * 1.1)
	var back := [
		t * Vector3(-wide * 0.5, 0, -0.05),
		t * Vector3(wide * 0.5, 0, -0.05),
		t * Vector3(wide * 0.5, tall, -0.05),
		t * Vector3(-wide * 0.5, tall, -0.05)
	]
	KIT.quad(y.st, back[0], back[1], back[2], back[3], TARRED * 0.5, t.basis.z)
	for k in range(1, 5):
		var x := lerpf(-wide * 0.5, wide * 0.5, k / 5.0)
		var bar := [t * Vector3(x, 0.1, 0.0), t * Vector3(x, tall - 0.1, 0.0)]
		y.sweep(bar, t.basis.x, Vector2(0.1, 0.06), Vector2(0.1, 0.06), tone * 0.75)
	for k in range(1, 7):
		var h := lerpf(0.0, tall, k / 7.0)
		var bar := [t * Vector3(-wide * 0.46, h, 0.03), t * Vector3(wide * 0.46, h, 0.03)]
		y.sweep(bar, t.basis.y, Vector2(0.09, 0.05), Vector2(0.09, 0.05), tone * 0.9)


## Between the camera and the way: nothing here stands over the hero's chest.
func _low_line(l: float, h: float) -> Vector3:
	var p: Vector3 = y.on_ground(-2.75 - l, 0.12 - 0.28 * l - 0.05 * l * l)
	return p + Vector3(0, h, 0)


func _low_side() -> void:
	var lengths := [3.9, 3.5, 2.3]
	for i in range(lengths.size()):
		var reach: float = lengths[i]
		var pts := []
		for k in range(8):
			var l := reach * k / 7.0
			pts.append(_low_line(l, 0.2 + i * 0.38 - 0.03 * l) + Vector3(0, 0, 0.1 + 0.05 * i))
		var tone: Color = [TARRED * 1.9, SALT * 0.7, RED.lerp(SALT, 0.15)][i]
		y.sweep(pts, Vector3.UP, Vector2(0.4, 0.075), Vector2(0.44, 0.075), tone)
		var way: Vector3 = (pts[7] - pts[6]).normalized()
		var half := Vector3(0, 0.2, 0)
		y._tear(pts[7] - half, pts[7] + half, way, Vector3.BACK, 0.6, tone)
	for k in range(4):
		var foot := _low_line(0.55 + k * 0.95, -0.3) - Vector3(0, 0, 0.1)
		var tip := foot + Vector3(-0.1, [1.75, 1.5, 1.6, 1.15][k], -0.12)
		var tone: Color = SALT * y.rng.randf_range(0.55, 0.8)
		y.sweep([foot, tip], Vector3.RIGHT, Vector2(0.24, 0.2), Vector2(0.18, 0.16), tone)
		var half := Vector3(0.08, 0, 0)
		y._tear(tip - half, tip + half, Vector3.UP, Vector3.BACK, 0.22, tone)
	_hatch(_low_line(2.3, 0.0) + Vector3(0, 0, 0.72), -0.3, 1.3, 1.1)


# --- what goes round them -----------------------------------------------------


func _footing(s: float) -> void:
	# Drystone packed round the heel, biggest at the bottom; the way side kept clear.
	for layer in range(4):
		var r := 0.86 - layer * 0.13
		var n := 11 - layer * 2
		for k in range(n):
			var a: float = TAU * (k + 0.5 * (layer % 2)) / n + y.rng.randf_range(-0.12, 0.12)
			var x := s * (2.78 + cos(a) * r * 0.9)
			var at: Vector3 = y.on_ground(x, sin(a) * r, 0.1 + layer * 0.25)
			var big: Vector3 = Vector3(0.33, 0.19, 0.26) * y.rng.randf_range(0.8, 1.2)
			SHORE.stone(y.st, at, big, STONE * y.rng.randf_range(0.75, 1.15), y.rng, 3, 0.5)


func _stakes(s: float) -> void:
	# Young trees sharpened in the fire, footed under the planking, looking down the stair.
	var spots := [1.3, 1.9, 2.6, 3.2, 4.0] if s > 0.0 else [1.25, 3.3, 4.0]
	for k in range(spots.size()):
		var l: float = spots[k]
		var foot: Vector3 = _flank(l, 0.05) if s > 0.0 else _low_line(l, 0.05)
		var long: float = y.rng.randf_range(2.4, 3.3) if s > 0.0 else y.rng.randf_range(1.9, 2.4)
		var rise: float = y.rng.randf_range(0.95, 1.35) if s > 0.0 else 0.72
		var way := Vector3(0.05 + 0.13 * k if s > 0.0 else -0.15 * k, rise, 1.0).normalized()
		var tone: Color = SALT * y.rng.randf_range(0.8, 1.1)
		var from := foot - way * 0.3
		var neck := foot + way * (long - 0.55)
		y.round_wood([from, neck], [0.14, 0.11], tone * 0.8, 7)
		y.round_wood([neck, foot + way * long], [0.112, 0.012], Color(0.5, 0.41, 0.27, 0.0), 7)
		_prop_up(foot + way * long * 0.38)


## The crotch of driftwood a stake rests in.
func _prop_up(p: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		var foot: Vector3 = y.on_ground(p.x + s * 0.32, p.z + 0.1, -0.15)
		y.round_wood([foot, p + Vector3(-s * 0.14, 0.16, 0)], [0.065, 0.05], SALT * 0.6, 6)


func _hang_lantern(s: float) -> void:
	# From a hooked knee on the inner face, clear of any head.
	var base: float = y.ground(s * HALF, 0.0)
	var root := Vector3(s * 2.5, base + 3.1, 0.0)
	var hook := Vector3(s * 1.78, base + 3.42, 0.12)
	y.round_wood(
		[root, root.lerp(hook, 0.6) + Vector3(0, 0.1, 0), hook], [0.08, 0.065, 0.045], SALT * 0.7, 7
	)
	y.lantern(hook - Vector3(0, 0.03, 0))


## The galley's own bell on a rope from the crown, and what people have tied round it.
func _bell(mouth: Vector3) -> void:
	mouth.y += y.ground(0.0, 0.0)
	var stops := [
		[0.0, 0.72], [0.07, 0.72], [0.2, 0.58], [0.5, 0.46], [0.95, 0.38], [1.13, 0.3], [1.24, 0.13]
	]
	var pts := stops.map(func(q: Array) -> Vector3: return mouth + Vector3(0, q[0], 0))
	SHORE.tube(y.st, pts, stops.map(func(q: Array) -> float: return q[1]), BELL, 18)
	for h: float in [0.05, 0.52]:
		var r := 0.74 if h < 0.1 else 0.49
		var band := [mouth + Vector3(0, h, 0), mouth + Vector3(0, h + 0.07, 0)]
		SHORE.tube(y.st, band, [r, r], BELL * 1.6, 18)
	var dark := Color(0.02, 0.018, 0.015, 0.0)
	SHORE.tube(
		y.st, [mouth + Vector3(0, 0.01, 0), mouth - Vector3(0, 0.005, 0)], [0.64, 0.64], dark, 16
	)
	var clapper := [mouth + Vector3(0, 0.3, 0), mouth - Vector3(0, 0.16, 0)]
	y.round_wood(clapper, [0.05, 0.1], Color(0.14, 0.12, 0.1, 0.0), 8)
	var ends: Array = _curve(1.0, STEM, 0.69, 0.71, 1)
	var top := mouth + Vector3(0, 1.2, 0)
	y._line(top, ends[0], 0.0, 0.1)
	for s: float in [-1.0, 1.0]:
		# Two guys keep her from swinging at every gust: hers is the alarm.
		var line: Array = STEM if s > 0.0 else STERN
		var post: Vector3 = (
			_curve(s, line, 0.46 if s > 0.0 else 0.64, 0.66, 1)[0] - Vector3(s * 0.2, 0, 0)
		)
		y._line(top, post, 0.22, 0.07)
		for k in range(2):
			var t := 0.62 + 0.24 * k
			var at := top.lerp(post, t) - Vector3(0, 0.88 * t * (1.0 - t), 0)
			_rag(at, y.rng.randf_range(0.6, 0.95), 0.2, RAGS[(k * 2 + int(s > 0.0)) % 5])


## A strip of somebody's cloak, tied by one end, the sea wind in the rest of it.
func _rag(at: Vector3, long: float, wide: float, col: Color) -> void:
	var phase: float = y.rng.randf() * TAU
	# Off the sea, and across the camera's view, whichever way the piece is turned.
	var wind: Vector3 = y.xf.basis.inverse() * Vector3(0.95, 0.0, -0.3)
	var pts := []
	for k in range(7):
		var t := k / 6.0
		var blown := (wind * (0.25 + 1.1 * t) + Vector3.DOWN).normalized() * long * t
		pts.append(at + blown + Vector3(0.05 * sin(phase + t * 6.0) * t, 0, 0))
	for k in range(6):
		var w0 := wide * (0.3 + 0.7 * smoothstep(0.0, 0.3, k / 6.0)) * 0.5
		var w1 := wide * (0.3 + 0.7 * smoothstep(0.0, 0.3, (k + 1) / 6.0)) * 0.5
		var s0 := Vector3(cos(phase + k * 0.5), 0, 0.5 * sin(phase + k * 0.5)).normalized()
		var s1 := Vector3(cos(phase + k * 0.5 + 0.5), 0, 0.5 * sin(phase + k * 0.5 + 0.5))
		s0 = (Vector3.RIGHT + s0 * 0.5).normalized() * w0
		s1 = (Vector3.RIGHT + s1.normalized() * 0.5).normalized() * w1
		var tone := col * (0.85 + 0.25 * sin(phase + k))
		for s: float in [1.0, -1.0]:
			KIT.quad(
				y.st,
				pts[k] - s0,
				pts[k] + s0,
				pts[k + 1] + s1,
				pts[k + 1] - s1,
				tone,
				Vector3(0, 0, s)
			)


## What he bumps into: the two posts and the wreckage heaped out from each.
static func solids(yard: Object, node: Node3D) -> void:
	# [out from the middle, toward the stair, radius, height]
	for q: Array in [
		[2.8, 0.1, 0.55, 4.0],
		[3.7, 0.6, 0.55, 3.0],
		[4.7, 0.9, 0.6, 2.4],
		[-2.8, 0.1, 0.55, 4.0],
		[-3.7, -0.1, 0.5, 1.2],
		[-4.7, -0.5, 0.5, 1.2],
		[-5.7, -1.1, 0.5, 1.2]
	]:
		var at := Transform3D(Basis(), yard.on_ground(q[0], q[1], q[3] * 0.5))
		yard._solid(node, yard.b.call("_cyl", q[2], q[3]), at)
