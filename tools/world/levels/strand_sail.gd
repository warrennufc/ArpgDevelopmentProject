extends "res://tools/world/levels/strand_timber.gd"
## The two things the player should name at a glance in the game's first picture (World &
## Levels tool, not shipped): the exile galley's striped sail, hung from its fallen yard
## over her mast and casks, and her carved stem. Called by strand_wreck.gd. References: the
## starting-wreck concept pack; wool sails of West Highland and Norse galleys; the beast
## heads and plaitwork of Norse-Gaelic wood carving, cut here as a few big shapes.
## Original work.

const MADDER_CLOTH := Color(0.265, 0.085, 0.06, 0.0)
const PALE_CLOTH := Color(0.4, 0.33, 0.225, 0.0)
const SILT := Color(0.36, 0.33, 0.27, 0.0)
## Oak tarred dark every spring, the edges a hand's wear has warmed, the salt that has dried
## along whatever faces the sky, and the depth of a cut.
const TARRED_OAK := Color(0.19, 0.112, 0.064, 0.0)
const RUBBED := Color(0.34, 0.215, 0.125, 0.0)
const SALT := Color(0.5, 0.46, 0.38, 0.0)
const CUT := Color(0.022, 0.014, 0.01, 0.0)
## How wide each stripe was woven (shares of her width): no two looms agreed.
const STRIPES: Array[float] = [0.17, 0.11, 0.17, 0.15, 0.09, 0.18, 0.13]
## Squares of the mesh across each stripe, and down the drop.
const PER_STRIPE := 16
const DROP := 46
## The sheet lies this far over the sand: soft shade is drawn over what is lower.
const SAIL_LIFT := 0.16
## Where the hem lies on the sand, in her own x and z, yard end to yard end.
const HEM: Array[Vector2] = [
	Vector2(-6.7, 6.0), Vector2(-4.3, 6.3), Vector2(-1.2, 6.0), Vector2(1.9, 6.5), Vector2(4.1, 7.0)
]
## What the sea has torn out of the hem: middle, half width, depth (shares of the sheet).
const TORN_OUT: Array[Vector3] = [
	Vector3(0.12, 0.02, 0.07), Vector3(0.37, 0.085, 0.7), Vector3(0.63, 0.02, 0.09)
]
## The beast's head in two hewn blocks, skull and jaw, nape to nose: x and y from her neck's
## top, then half its height and half its width there.
const SKULL: Array[Vector4] = [
	Vector4(-0.3, 0.4, 0.44, 0.27),
	Vector4(0.3, 0.72, 0.52, 0.35),
	Vector4(0.85, 0.72, 0.46, 0.4),
	Vector4(1.25, 0.58, 0.32, 0.3),
	Vector4(2.0, 0.4, 0.23, 0.24),
	Vector4(2.55, 0.28, 0.24, 0.27),
	Vector4(2.78, 0.2, 0.13, 0.19)
]
const JAW: Array[Vector4] = [
	Vector4(0.2, 0.12, 0.34, 0.27),
	Vector4(0.85, -0.02, 0.27, 0.28),
	Vector4(1.5, -0.24, 0.16, 0.22),
	Vector4(2.25, -0.3, 0.12, 0.2),
	Vector4(2.5, -0.22, 0.08, 0.14)
]
## Half the thickness of the timber the stem is cut from.
const NECK := 0.25
## Her stem's middle line (x, y) and how deep the timber is there.
const STEM: Array[Vector3] = [
	Vector3(7.7, -1.85, 0.6),
	Vector3(8.35, -0.95, 0.74),
	Vector3(8.85, 0.05, 0.82),
	Vector3(9.14, 1.05, 0.86),
	Vector3(9.2, 2.05, 0.9),
	Vector3(9.06, 3.05, 0.98),
	Vector3(8.84, 3.95, 1.1),
	Vector3(8.76, 4.5, 1.16)
]

# --- the sail -----------------------------------------------------------------


## Draws the sail laced to the yard y0-y1. `props` holds [from, to, radius] of each timber
## and cask under it. It is a height over the sand, so every bit the camera sees is its
## upper side; a hem and a lining close it from below.
func _sheet(y0: Vector3, y1: Vector3, props: Array) -> void:
	var nu := STRIPES.size() * PER_STRIPE
	var grid := []
	for i in range(nu + 1):
		var col := []
		for j in range(DROP + 1):
			col.append(_sheet_at(_across(i), float(j) / DROP, y0, y1, props))
		grid.append(col)
	var skin := []
	for i in range(nu + 1):
		var col := []
		for j in range(DROP + 1):
			var du: Vector3 = grid[mini(i + 1, nu)][j] - grid[maxi(i - 1, 0)][j]
			var dv: Vector3 = grid[i][mini(j + 1, DROP)] - grid[i][maxi(j - 1, 0)]
			var n := dv.cross(du).normalized()
			col.append([grid[i][j], n if n.y > 0.0 else -n, _shade_at(grid, i, j)])
		skin.append(col)
	for i in range(nu):
		var red := (i / PER_STRIPE) % 2 == 0
		for j in range(DROP):
			var quad := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var c: Array = skin[i + q.x][j + q.y]
				quad.append([c[0], c[1], _wool(red, c[0], c[2], float(j + q.y) / DROP)])
			SHORE.face(st, quad)
	_sail_lining(grid, nu)
	_hem(grid, nu)


## How far along the yard column `i` of the mesh lies: its columns follow the stripes.
func _across(i: int) -> float:
	var u := 0.0
	for k in range(STRIPES.size()):
		u += STRIPES[k] * clampf(float(i) / PER_STRIPE - k, 0.0, 1.0)
	return u


## Where the sheet's point `u` along the yard and `v` down the drop has come to rest.
func _sheet_at(u: float, v: float, y0: Vector3, y1: Vector3, props: Array) -> Vector3:
	var w := v * _reach(u)
	var head := y0.lerp(y1, lerpf(0.05, 0.93, u)) + Vector3(0, -0.07, 0.1)
	# Slack between its lashings, and for a stretch torn right out of them.
	head.y -= 0.17 * pow(sin(u * PI * 7.0), 2.0)
	var loose := smoothstep(0.26, 0.33, u) * smoothstep(0.53, 0.45, u)
	head += Vector3(0.1, -0.62, 0.42) * loose
	var hem := _hem_at(u)
	# A few big folds, slantwise, so the stripes break over them.
	var turn := u * 7.3 + 0.3 * sin(u * 11.0) + w * 1.15
	var own := 0.7 + 0.5 * dice(floorf(turn + 0.5), 3.0)
	var sway := (0.07 * sin(u * 23.0) + 0.09 * sin(turn * TAU + 1.0)) * smoothstep(0.95, 0.75, u)
	var x := lerpf(head.x, hem.x, w) + sway * w
	var z := lerpf(head.z, hem.y, w)
	var bed := ground(x, z)
	# It falls off the yard in a slack curve and runs out in a heap over the sand.
	# At the seaward end there is slack enough for a corner to lie out flat.
	var lands := lerpf(0.5, 0.66, smoothstep(0.1, 0.4, u))
	var hang := pow(maxf(1.0 - w / lands, 0.0), 1.6)
	hang *= lerpf(1.0, smoothstep(-0.1, 0.17, u), smoothstep(0.0, 0.3, w))
	var h := (head.y - bed) * hang
	h += own * 0.62 * pow(0.5 + 0.5 * cos(turn * TAU), 1.9) * sin(PI * clampf(w * 0.8 + 0.06, 0, 1))
	# Two long rolls where the slack slid down to the hem.
	for roll: Array in [[0.62, 0.2, 2.0], [0.86, 0.3, 0.5]]:
		var off: float = w - roll[0] - 0.06 * sin(u * 13.0 + roll[2])
		h += float(roll[1]) * exp(-off * off * 230.0) * (0.55 + 0.45 * sin(u * 16.0 + roll[2]))
	h = maxf(h, 0.0) + SAIL_LIFT
	for p: Array in props:
		var flat := _plan_gap(Vector2(x, z), p)
		var over := flat.y + float(p[2]) + 0.07 - 1.25 * maxf(flat.x - 0.12, 0.0) - bed
		if over > 0.0:
			h = _blend(h, over, 0.16)
	# The seaward corner has gone under the sand.
	var sunk := smoothstep(0.17, 0.02, u) * smoothstep(0.72, 0.98, w)
	return Vector3(x, bed + lerpf(h, -0.02, sunk), z)


## How far off a timber a point lies, seen from above (x), and how high it is there (y).
func _plan_gap(at: Vector2, p: Array) -> Vector2:
	var a := Vector2(p[0].x, p[0].z)
	var c := Vector2(p[1].x, p[1].z)
	var t := clampf((at - a).dot(c - a) / maxf((c - a).length_squared(), 0.0001), 0.0, 1.0)
	return Vector2(at.distance_to(a.lerp(c, t)), lerpf(p[0].y, p[1].y, t))


## The higher of two heights, rounded where they meet.
func _blend(a: float, c: float, soft: float) -> float:
	var k := maxf(soft - absf(a - c), 0.0) / soft
	return maxf(a, c) + k * k * soft * 0.25


func _hem_at(u: float) -> Vector2:
	var t := clampf(u, 0.0, 1.0) * (HEM.size() - 1)
	var i := mini(int(t), HEM.size() - 2)
	return HEM[i].cubic_interpolate(
		HEM[i + 1], HEM[maxi(i - 1, 0)], HEM[mini(i + 2, HEM.size() - 1)], t - i
	)


## Share of the drop that is left at `u`: the hem is frayed, with a few deep tears.
func _reach(u: float) -> float:
	var left := 1.0 - 0.035 * dice(floorf(u * 54.0), 7.0)
	for cut in TORN_OUT:
		left -= cut.z * maxf(1.0 - absf(u - cut.x) / cut.y, 0.0)
	return left


## Light on the crests and dark in the folds, as a painter would set it down.
func _shade_at(grid: Array, i: int, j: int) -> float:
	var nu := grid.size() - 1
	var mid: Vector3 = grid[i][j]
	var round_it := 0.0
	for q: Vector2i in [Vector2i(-5, 0), Vector2i(5, 0), Vector2i(0, -4), Vector2i(0, 4)]:
		var far: Vector3 = grid[clampi(i + q.x, 0, nu)][clampi(j + q.y, 0, DROP)]
		round_it += far.y
	return clampf(0.92 + (mid.y - round_it * 0.25) * 4.5, 0.42, 1.35)


func _wool(red: bool, p: Vector3, shade: float, v: float) -> Color:
	var noise: FastNoiseLite = b.noise2
	var worn := noise.get_noise_2d(p.x * 5.0, p.z * 5.0)
	var c := MADDER_CLOTH if red else PALE_CLOTH
	c = c.lerp(PALE_CLOTH * 0.6, 0.14 + 0.16 * worn) if red else c * (1.0 + 0.25 * worn)
	c *= shade
	# The lower third has drunk the sea, up to a wandering line.
	var line := 0.63 + 0.16 * noise.get_noise_2d(p.x * 9.0, 7.0)
	c *= lerpf(1.0, 0.46, smoothstep(line - 0.03, line + 0.05, v))
	# And sand has washed over the hem in tongues.
	var tongue := 0.9 + 0.22 * noise.get_noise_2d(p.x * 12.0, p.z * 3.0 + 50.0)
	var up := p.y - ground(p.x, p.z)
	var silt := smoothstep(tongue, tongue + 0.04, v) * smoothstep(0.6, 0.3, up)
	c = c.lerp(SILT, maxf(silt, smoothstep(0.15, 0.04, up)) * 0.9)
	c.a = 0.0
	return c


## The sheet's underside, in big squares hung under the lowest cloth near each corner, so
## they never come through a fold: nothing looks at it but the light.
func _sail_lining(grid: Array, nu: int) -> void:
	for i in range(0, nu, 8):
		for j in range(0, DROP - 3, 4):
			var quad := []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(8, 0), Vector2i(8, 4), Vector2i(0, 4)]:
				var p: Vector3 = grid[i + q.x][mini(j + q.y, DROP)]
				for di: int in [-8, -4, 0, 4, 8]:
					for dj in range(-4, 5):
						var near: Vector3 = grid[clampi(i + q.x + di, 0, nu)][clampi(
							j + q.y + dj, 0, DROP
						)]
						p.y = minf(p.y, near.y)
				p.y = maxf(p.y - 0.1, ground(p.x, p.z) + 0.01)
				quad.append([p, Vector3.DOWN, PALE_CLOTH * 0.3])
			SHORE.face(st, quad)


## The edge of the cloth all round, turned down, and the rope sewn in where it is whole.
func _hem(grid: Array, nu: int) -> void:
	var edge := []
	for j in range(DROP):
		edge.append([grid[0][j], 0, 0.5])
	for i in range(nu + 1):
		edge.append([grid[i][DROP], i, 0.45])
	for j in range(DROP - 1, -1, -1):
		edge.append([grid[nu][j], nu - 1, 0.4])
	for k in range(edge.size() - 1):
		var a: Vector3 = edge[k][0]
		var c: Vector3 = edge[k + 1][0]
		var out := Vector3(a.z - c.z, 0, c.x - a.x).normalized() * -1.0
		var red := (int(edge[k][1]) / PER_STRIPE) % 2 == 0
		var tone := (MADDER_CLOTH if red else PALE_CLOTH) * 0.2
		tone.a = 0.0
		var quad := []
		for p: Vector3 in [a, c]:
			quad.append([p, out, tone])
		for p: Vector3 in [c, a]:
			var low := Vector3(p.x, maxf(p.y - float(edge[k][2]), ground(p.x, p.z) - 0.02), p.z)
			quad.append([low, out, tone * 0.6])
		SHORE.face(st, quad)
	var run := []
	for i in range(8, nu + 1):
		var u := _across(i)
		var whole := i < nu
		for cut in TORN_OUT:
			whole = whole and absf(u - cut.x) > cut.y * 0.8
		if whole:
			run.append(_over(grid[i][DROP]))
		elif run.size() > 2:
			SHORE.tube(st, run, run.map(func(_p: Vector3) -> float: return 0.05), ROPE * 1.3, 5)
			run = []
		else:
			run = []


func _over(p: Vector3) -> Vector3:
	return p + Vector3(0, 0.03, 0)


## What he walks into: the hung part of the sheet as one leaning block.
func _sheet_shape(y0: Vector3, y1: Vector3) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	var a := y0.lerp(y1, 0.05)
	var c := y0.lerp(y1, 0.93)
	for p: Vector3 in [
		a, c, on_ground(-6.1, 5.1, 0.5), on_ground(-4.2, 5.7, 0.6), on_ground(1.9, 6.1, 0.9)
	]:
		pts.append(p)
		pts.append(on_ground(p.x, p.z, -0.4))
	shape.points = pts
	return shape


# --- the carved stem ----------------------------------------------------------


## Her stem post, one great curved timber ending in a sea-horse's head, with a plait cut
## down its side between two collars. Drawn in her own lie. Gives where the stay is made fast.
func _carved_stem(lie: Transform3D) -> Vector3:
	var fore: Array[Vector2] = []
	var aft: Array[Vector2] = []
	for k in range(49):
		var t := k / 48.0
		var at := _stem_at(t)
		var side := _stem_side(t) * at.z * 0.5
		fore.append(Vector2(at.x, at.y) + side)
		# The mane: four big steps down the back of her neck, each lapped on the next.
		var tuft := fposmod((1.0 - t) * 8.0, 1.0) if t > 0.5 else 0.0
		aft.append(Vector2(at.x, at.y) - side * (1.0 + 1.15 * tuft))
	aft.reverse()
	_cut_out(lie, fore + aft, NECK)
	for face_z: float in [1.0, -1.0]:
		_plait(lie, face_z * (NECK + 0.01))
	_beast(lie, Vector2(STEM[-1].x, STEM[-1].y))
	for t: float in [0.37, 0.41]:
		_collar(lie, t)
	var back := _stem_at(0.86)
	return lie * Vector3(back.x - back.z * 0.5, back.y, 0.0)


func _stem_at(t: float) -> Vector3:
	var s := clampf(t, 0.0, 1.0) * (STEM.size() - 1)
	var i := mini(int(s), STEM.size() - 2)
	return STEM[i].cubic_interpolate(
		STEM[i + 1], STEM[maxi(i - 1, 0)], STEM[mini(i + 2, STEM.size() - 1)], s - i
	)


## Square to the stem, seaward of its curve.
func _stem_side(t: float) -> Vector2:
	var way := _stem_at(t + 0.02) - _stem_at(t - 0.02)
	return Vector2(way.y, -way.x).normalized()


## A shape sawn out of a thick plank standing in her middle line, its edges worn round.
func _cut_out(lie: Transform3D, outline: Array[Vector2], half: float) -> void:
	var n := outline.size()
	var inner: Array[Vector2] = []
	for k in range(n):
		var d0 := (outline[k] - outline[(k + n - 1) % n]).normalized()
		var d1 := (outline[(k + 1) % n] - outline[k]).normalized()
		var into := Vector2(-d0.y - d1.y, d0.x + d1.x)
		inner.append(outline[k] + into.normalized() * 0.06)
	grain(lie.basis * Vector3.UP)
	var tris := Geometry2D.triangulate_polygon(PackedVector2Array(inner))
	for z: float in [1.0, -1.0]:
		var out := lie.basis * Vector3(0, 0, z)
		for k in range(0, tris.size(), 3):
			var tri := []
			for q in range(3):
				var p := inner[tris[k + q]]
				tri.append([lie * Vector3(p.x, p.y, half * z), out, TARRED_OAK])
			tri.append(tri[2])
			SHORE.face(st, tri)
	for k in range(n):
		var a := outline[k]
		var c := outline[(k + 1) % n]
		var ia := inner[k]
		var ic := inner[(k + 1) % n]
		var away := lie.basis * Vector3(c.y - a.y, a.x - c.x, 0.0).normalized()
		var low := half - 0.07
		SHORE.face(
			st,
			[
				[lie * Vector3(a.x, a.y, -low), away, _salted(away, TARRED_OAK)],
				[lie * Vector3(c.x, c.y, -low), away, _salted(away, TARRED_OAK)],
				[lie * Vector3(c.x, c.y, low), away, _salted(away, TARRED_OAK)],
				[lie * Vector3(a.x, a.y, low), away, _salted(away, TARRED_OAK)]
			]
		)
		for z: float in [1.0, -1.0]:
			var out := (away + lie.basis * Vector3(0, 0, z)).normalized()
			SHORE.face(
				st,
				[
					[lie * Vector3(a.x, a.y, low * z), out, _salted(away, RUBBED)],
					[lie * Vector3(c.x, c.y, low * z), out, _salted(away, RUBBED)],
					[lie * Vector3(ic.x, ic.y, half * z), out, _salted(away, RUBBED)],
					[lie * Vector3(ia.x, ia.y, half * z), out, _salted(away, RUBBED)]
				]
			)
	no_grain()


## Salt dries pale on what faces the sky; under it the wood keeps its own tone.
func _salted(out: Vector3, wood: Color) -> Color:
	return wood.lerp(SALT, smoothstep(0.45, 0.9, out.y))


## Two straps crossing over and under each other, in a cut field.
func _plait(lie: Transform3D, z: float) -> void:
	var s := signf(z)
	var out := lie.basis * Vector3(0, 0, s)
	var field := []
	for k in range(19):
		var t := lerpf(0.43, 0.88, k / 18.0)
		var at := _stem_at(t)
		field.append([at, _stem_side(t), at.z * 0.5 - 0.13])
	for k in range(18):
		var quad := []
		for q: Array in [[k, -1.0], [k + 1, -1.0], [k + 1, 1.0], [k, 1.0]]:
			var f: Array = field[q[0]]
			var p: Vector2 = Vector2(f[0].x, f[0].y) + f[1] * f[2] * q[1]
			quad.append([lie * Vector3(p.x, p.y, z + 0.004 * s), out, CUT])
		SHORE.face(st, quad)
	for strap: float in [1.0, -1.0]:
		var pts := []
		for k in range(41):
			var t := lerpf(0.43, 0.88, k / 40.0)
			var ph := k / 40.0 * PI * 4.0
			var at := _stem_at(t)
			var p := Vector2(at.x, at.y) + _stem_side(t) * strap * sin(ph) * (at.z * 0.5 - 0.2)
			var over := 0.035 + 0.025 * strap * cos(ph)
			pts.append(lie * Vector3(p.x, p.y, z + over * s))
		var wide := Vector2(0.17, 0.06)
		for k in range(0, 40, 4):
			var bit := pts.slice(k, k + 5)
			var side: Vector3 = (bit[4] - bit[0]).cross(out).normalized()
			sweep(bit, side, wide, wide, RUBBED)


## The head: skull and long jaw hewn in big planes, teeth between them, a heavy brow slanted
## over a deep socket, and ears laid back.
func _beast(lie: Transform3D, top: Vector2) -> void:
	var at := lie * Transform3D(Basis(), Vector3(top.x, top.y, 0.0))
	_hewn(at, SKULL, SALT)
	_hewn(at, JAW, CUT)
	for s: float in [1.0, -1.0]:
		var side := at.basis * Vector3(0, 0, s)
		var socket := [at * Vector3(0.72, 0.84, 0.385 * s), at * Vector3(1.28, 0.56, 0.3 * s)]
		sweep(socket, side, Vector2(0.06, 0.3), Vector2(0.06, 0.16), CUT)
		var brow := [
			at * Vector3(0.38, 1.16, 0.3 * s),
			at * Vector3(0.85, 1.02, 0.4 * s),
			at * Vector3(1.48, 0.66, 0.29 * s)
		]
		sweep(brow, side, Vector2(0.24, 0.24), Vector2(0.14, 0.12), RUBBED)
		var ear := [at * Vector3(0.2, 1.1, 0.2 * s), at * Vector3(-0.5, 1.72, 0.3 * s)]
		sweep(ear, side, Vector2(0.18, 0.36), Vector2(0.04, 0.05), RUBBED)
		var nose := [at * Vector3(2.48, 0.36, 0.27 * s), at * Vector3(2.66, 0.28, 0.235 * s)]
		sweep(nose, side, Vector2(0.05, 0.1), Vector2(0.05, 0.08), CUT)
		for k in range(5):
			var x := 1.35 + k * 0.27
			var long := 0.3 if k == 4 else 0.19
			_tooth(at, Vector3(x, 0.24 - 0.04 * k, 0.17 * s), -long)
			if k < 4:
				_tooth(at, Vector3(x + 0.14, -0.1 - 0.025 * k, 0.14 * s), 0.17)


func _tooth(at: Transform3D, root: Vector3, long: float) -> void:
	var tip := root + Vector3(0.02, long, 0.0)
	round_wood([at * root, at * tip], [0.065, 0.012], SALT * 0.9, 4)


## One block of a carving through `cuts` (x, y, half height, half width): eight flat planes
## round, so each catches its own light. What faces up is `sky`: salt, or the dark mouth.
func _hewn(at: Transform3D, cuts: Array[Vector4], sky: Color) -> void:
	var rings := []
	for c in cuts:
		var ring := []
		for q: Vector2 in [
			Vector2(1, 0.35),
			Vector2(0.5, 1),
			Vector2(-0.5, 1),
			Vector2(-1, 0.35),
			Vector2(-1, -0.45),
			Vector2(-0.6, -1),
			Vector2(0.6, -1),
			Vector2(1, -0.45)
		]:
			ring.append(at * Vector3(c.x, c.y + q.y * c.z, q.x * c.w))
		rings.append(ring)
	grain(at.basis * Vector3.RIGHT)
	for k in range(rings.size() - 1):
		var mid := (
			(at * Vector3(cuts[k].x, cuts[k].y, 0) + at * Vector3(cuts[k + 1].x, cuts[k + 1].y, 0))
			* 0.5
		)
		for j in range(8):
			var p: Array = [
				rings[k][j], rings[k + 1][j], rings[k + 1][(j + 1) % 8], rings[k][(j + 1) % 8]
			]
			_plane(p, mid, sky)
	for k: int in [0, rings.size() - 1]:
		var inside: Vector3 = at * Vector3(cuts[1].x, cuts[1].y, 0)
		var ring: Array = rings[k]
		_plane([ring[0], ring[1], ring[2], ring[3]], inside, sky)
		_plane([ring[0], ring[3], ring[4], ring[7]], inside, sky)
		_plane([ring[7], ring[4], ring[5], ring[6]], inside, sky)
	no_grain()


## One flat plane of a carving, facing away from `inside`.
func _plane(p: Array, inside: Vector3, sky: Color) -> void:
	var out: Vector3 = (p[2] - p[0]).cross(p[3] - p[1]).normalized()
	if out.dot((p[0] + p[2]) * 0.5 - inside) < 0.0:
		out = -out
	var tone := TARRED_OAK.lerp(sky, smoothstep(0.45, 0.9, out.y))
	SHORE.face(st, p.map(func(c: Vector3) -> Array: return [c, out, tone]))


func _collar(lie: Transform3D, t: float) -> void:
	var at := _stem_at(t)
	var side := _stem_side(t) * (at.z * 0.5 + 0.05)
	var a := lie * Vector3(at.x - side.x, at.y - side.y, 0)
	var c := lie * Vector3(at.x + side.x, at.y + side.y, 0)
	var size := Vector2(0.62, 0.15)
	sweep([a, c], lie.basis * Vector3.BACK, size, size, RUBBED)


# --- the burst bow ------------------------------------------------------------


## Strakes that let go of the stem but not of the frames: broad boards fanned out over the
## sand, each a different length, with pale torn ends. `dim` is the hull's size.
func _sprung_strakes(lie: Transform3D, dim: Vector3) -> void:
	# height on her side, length, how far the end stands off, how far it drops
	for q: Array in [
		[0.3, 2.2, 0.9, 0.3], [0.52, 3.0, 1.5, 0.5], [0.7, 2.1, 0.8, 0.0], [0.9, 3.1, 1.1, -0.3]
	]:
		var pts := []
		for k in range(10):
			var t := k / 9.0
			var p := _skin_pt(
				dim, minf(0.58 + t * float(q[1]) * 2.0 / dim.x, 0.96), q[0], 1.0, 1.04
			)
			var away := pow(t, 1.7)
			var at := lie * (p + Vector3(0, -away * float(q[3]), away * float(q[2]) + 0.05))
			at.y = maxf(at.y, ground(at.x, at.z) + 0.08)
			pts.append(at)
		var up := lie.basis * Vector3(0, 1, 0.25)
		var tone := WET_OAK.lerp(GREY_OAK, 0.45) * rng.randf_range(1.05, 1.3)
		sweep(pts, up, Vector2(0.42, 0.08), Vector2(0.38, 0.07), tone)
		var way: Vector3 = (pts[9] - pts[8]).normalized()
		var half := up.normalized() * 0.19
		_tear(pts[9] - half, pts[9] + half, way, lie.basis * Vector3.BACK, 0.8, TORN)
