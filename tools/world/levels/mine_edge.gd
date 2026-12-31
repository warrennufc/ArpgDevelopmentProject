extends RefCounted
## The near edge of every floor of the Ember Mines (World & Levels tool, not shipped;
## called by dress_mine.gd). The camera looks in where the rock has been taken away,
## so on its side there is no wall, and the floor used to end like cut paper against
## the dark. Now the rock is broken off there: in the town's workings in lumps, in the
## empire's halls along a kerb of dressed stones, stepping down and out of the light.
##
## A hand high by the walked line and never over HIGHEST, so it hides no fight.
## Outside the walkable outline, so it needs no colliders. Original work.

## Highest wall that still counts as cut away: mine_rock.gd builds everything above.
const CUT_BELOW := 2.3
const EMPIRE := -8.1
## Plan direction from the floor to the camera: a wall on this side shows only its back.
const TO_CAMERA := Vector2(0.7071, -0.7071)
## How far the stones may climb with the ground out there (m over the floor) on the
## camera's side. Behind the hero, where they can hide nothing, they may go higher.
const HIGHEST := 0.75
const GRANITE := Color(0.33, 0.325, 0.33)
const GRANITE_DARK := Color(0.215, 0.212, 0.225)
const GRANITE_WARM := Color(0.34, 0.285, 0.245)
## Rows from the floor's edge outward: middle (m off the outline), depth, how much
## lower than the first, and how much of the light is left.
const ROWS := [[0.32, 0.62, 0.0, 1.3], [0.95, 0.75, 0.12, 0.8], [1.65, 0.9, 0.26, 0.36]]
## Where high rock stands between the camera and a floor, it falls away behind its brink
## almost along the line of sight, and the picture has one hard black edge there. The
## same rows along that brink, from it toward the camera: middle, depth, how much lower
## than the edge of the floor in the picture, and how much of the light is left.
const BRINK := [
	[0.2, 0.7, 0.0, 1.1],
	[0.7, 0.75, 0.16, 0.85],
	[1.25, 0.85, 0.56, 0.7],
	[1.9, 1.0, 1.0, 0.5],
	[2.7, 1.2, 1.5, 0.28],
]
## Metres of slope a brink must swallow before it is worth breaking up, and between two
## looks across and along the view.
const BRINK_HIDES := 0.9
const LOOK := 0.5
## A sliver of dark rock no higher than this in the picture (m), seen between a brink
## and the floor behind it, still belongs to the brink's black edge.
const THIN_DARK := 0.9
## Two points this near each other (m) in neighbouring strips are one brink.
const JOINS := 3.2
## Ground counts as seen when it fills at least this share of what level ground would.
const SEEN := 0.35
## How far the picture climbs for a metre of height, against a metre of ground.
const VIEW_SLOPE := 0.7071

## How a broken edge is dealt out: share of stones, then width (m) from and to. Many are
## rubble, some a man's length, and now and then a whole slab.
const SIZES := [[0.48, 0.3, 0.6], [0.34, 0.65, 1.15], [0.18, 1.6, 2.2]]
const SLAB := 1.6
## Metres of edge between two bites where it has fallen away, and how wide a bite is.
const BITE_EVERY := Vector2(2.4, 6.5)
const BITE_WIDE := Vector2(0.4, 1.0)

var d: Object  ## the dresser
var b: Object
var rock: Object  ## the walls (mine_rock.gd), already built
var rng := RandomNumberGenerator.new()
var _chunks := {}


func _init(dresser: Object, walls: Object) -> void:
	d = dresser
	rock = walls
	b = dresser.b
	rng.seed = 8100


func build(holder: Node) -> void:
	var node: Node = b.add(holder, Node3D.new(), "FloorEdges")
	var many := 0
	for chain: Array in d.bk.wall_chains(0.15):
		var step: float = (chain[1] as Vector2).distance_to(chain[0])
		var bites := _bites((chain.size() - 1) * step)
		for row in range(ROWS.size()):
			many += _row(chain, row, bites)
	var brink := 0
	for line: Array in _brinks():
		brink += _break_brink(line)
	for key: Vector2i in _chunks:
		var id := "%d_%d" % [key.x, key.y]
		var mi: MeshInstance3D = d._part(
			node, _chunks[key], d.wall_mat(), "floor_edge_" + id, "Edge_" + id
		)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("mine edge: %d stones, %d on the brinks" % [many, brink])


func _brinks() -> Array:
	## The lines where rock cuts off the view of a floor behind it: lists of [the last
	## point of rock well seen, how high in the picture the floor behind it starts].
	## Read the way the camera does, in strips that run away from it.
	var right := TO_CAMERA.orthogonal()
	var open := []
	var done := []
	var mid := Vector2(b.bx0 + b.bx1, b.by0 + b.by1) * 0.5
	var reach := (Vector2(b.bx1 - b.bx0, b.by1 - b.by0)).length() * 0.5
	var u := -reach
	while u < reach:
		var found := []
		var v := reach
		var highest := -INF
		var brow := Vector2.ZERO
		var brow_up := -INF
		var hid := 0.0
		while v > -reach:
			var p := mid + right * u + TO_CAMERA * v
			v -= LOOK * 0.5
			if p.x < b.bx0 + 1 or p.x > b.bx1 - 1 or p.y < b.by0 + 1 or p.y > b.by1 - 1:
				continue
			var up := _in_picture(p, _rock_top(p))
			var level := VIEW_SLOPE * LOOK * 0.5
			if up > highest + level * SEEN:
				var floors := float(b.lerp_field(b.sd_walk, p.x, p.y)) < 0.4
				if hid > BRINK_HIDES and floors and _is_brink(brow):
					found.append([brow, up])
				if floors or hid < BRINK_HIDES or up - brow_up > THIN_DARK:
					brow = p
					brow_up = up
					hid = 0.0
			else:
				hid += LOOK * 0.5
			highest = maxf(highest, up)
		var still := []
		for line: Array in open:
			var near := -1
			for k in range(found.size()):
				if (found[k][0] as Vector2).distance_to(line[-1][0]) < JOINS:
					near = k
			if near < 0:
				done.append(line)
				continue
			line.append(found[near])
			found.remove_at(near)
			still.append(line)
		for p in found:
			still.append([p])
		open = still
		u += LOOK
	done.append_array(open)
	return done.filter(func(line: Array) -> bool: return line.size() > 3).map(_close_set)


func _close_set(line: Array) -> Array:
	## The same line with a point at least every LOOK metres.
	var out := [line[0]]
	for i in range(1, line.size()):
		var a: Array = line[i - 1]
		var c: Array = line[i]
		var many := maxi(1, ceili((a[0] as Vector2).distance_to(c[0]) / LOOK))
		for k in range(1, many + 1):
			var t := float(k) / many
			out.append([(a[0] as Vector2).lerp(c[0], t), lerpf(a[1], c[1], t)])
	return out


func _rock_top(p: Vector2) -> float:
	return maxf(float(b.h_at(p.x, p.y)), rock.sheet_at(p))


func _in_picture(p: Vector2, height: float) -> float:
	## How high in the camera's picture a point stands, in metres of its own height.
	return height - VIEW_SLOPE * p.dot(TO_CAMERA)


func _is_brink(p: Vector2) -> bool:
	## High rock, not the low lip of a floor: that has its own stones.
	return (
		float(b.lerp_field(b.sd_walk, p.x, p.y)) > 0.8
		and float(b.lerp_field(b.sd_pool, p.x, p.y)) > 1.6
	)


func _next_width(before: float) -> float:
	## Never two slabs side by side: that would be a kerb again.
	var roll := rng.randf()
	for rule: Array in SIZES:
		roll -= rule[0]
		if roll < 0.0 and (float(rule[1]) < SLAB or before < SLAB):
			return rng.randf_range(rule[1], rule[2])
	return rng.randf_range(SIZES[0][1], SIZES[0][2])


func _bites(long: float) -> Array[Vector2]:
	## Where along an edge its first stones have gone over: [from, to] in metres.
	var out: Array[Vector2] = []
	var at := rng.randf_range(0.8, BITE_EVERY.y)
	while at < long - 1.0:
		var wide := rng.randf_range(BITE_WIDE.x, BITE_WIDE.y)
		out.append(Vector2(at, at + wide))
		at += wide + rng.randf_range(BITE_EVERY.x, BITE_EVERY.y)
	return out


static func _bitten(bites: Array[Vector2], from: float, to: float) -> bool:
	return bites.any(func(q: Vector2) -> bool: return from < q.y and to > q.x)


func _break_brink(line: Array) -> int:
	var made := 0
	# How far along the edge each of its points lies.
	var far: Array[float] = [0.0]
	for i in range(1, line.size()):
		far.append(far[-1] + (line[i - 1][0] as Vector2).distance_to(line[i][0]))
	var long: float = far[-1]
	var bites := _bites(long)
	for row in range(BRINK.size()):
		var rule: Array = BRINK[row]
		var at := rng.randf() * -0.3
		var w := 0.0
		while at < long - 0.2:
			w = _next_width(w)
			if row > 1:
				# Deep in the shade a slab would be one black shape before the lit ones.
				w = minf(w, 1.1)
			var mid := at + w * 0.5
			at += w
			var i := clampi(far.bsearch(mid), 1, line.size() - 1)
			if row > 1 and mini(i, line.size() - 1 - i) < row + 1:
				continue  # no dark block stands out past a line's end
			if row == 0 and _bitten(bites, mid - w * 0.1, mid + w * 0.1):
				continue
			var a: Vector2 = line[i - 1][0]
			var e: Vector2 = line[i][0]
			var c := a.lerp(e, clampf((mid - far[i - 1]) / maxf(far[i] - far[i - 1], 0.01), 0, 1))
			var along: Vector2 = (line[mini(i + 1, line.size() - 1)][0] as Vector2) - a
			var n := along.orthogonal().normalized()
			if n.dot(TO_CAMERA) < 0.0:
				n = -n
			# Mostly toward the camera, or the dark rows step out sideways at a corner.
			n = (n * 0.4 + TO_CAMERA).normalized()
			var p := c + n * (float(rule[0]) + rng.randf_range(-0.3, 0.24))
			# It keeps off every floor, and off the near side of a thin rib of rock.
			if float(b.lerp_field(b.sd_walk, p.x, p.y)) < 0.5:
				continue
			_brink_stone(p, n, w, rule, line, i)
			made += 1
	return made


func _room_above(p: Vector2, w: float, top: float, line: Array) -> float:
	## How far (m, in the picture) a stone's top stays under the edge of the lit floor,
	## at the worst place along its width; -INF if it reaches past the brink's end.
	var right := TO_CAMERA.orthogonal()
	var room := INF
	for side: float in [-0.75, -0.4, 0.0, 0.4, 0.75]:
		var u := p.dot(right) + side * w
		var near := INF
		var edge := -INF
		for q: Array in line:
			var off := absf((q[0] as Vector2).dot(right) - u)
			if off < near:
				near = off
				edge = q[1]
		if near > LOOK:
			return -INF
		room = minf(room, edge - _in_picture(p, top))
	return room


func _brink_stone(p: Vector2, n: Vector2, w: float, rule: Array, line: Array, i: int) -> void:
	var edge: float = line[i][1]
	var slab := w >= SLAB
	var turn := rng.randf_range(-0.45, 0.45) * (0.4 if slab else 1.4)
	var along := Vector3(-n.y, 0, -n.x).rotated(Vector3.UP, turn)
	var out := Vector3(n.x, 0, -n.y).rotated(Vector3.UP, turn)
	# Up to where the floor starts in the picture, a hand over or under, so the stones
	# are its edge and hide none of it.
	var top := edge - _in_picture(p, 0.0) - float(rule[2]) + rng.randf_range(-0.22, 0.2)
	top = maxf(top, _rock_top(p) + rng.randf_range(0.04, 0.2))
	var over := _room_above(p, w, top, line)
	if over == -INF and rule != BRINK[0]:
		return  # past the brink's end the first row is enough, or they pile up
	if slab and over > -INF:
		# So wide a stone would cover the floor where the edge bends: it lies lower.
		top += minf(over - 0.02, 0.0)
	var left: float = rule[3]
	# A dark stone that stands as high as the lit floor, or past the brink's end against
	# a lit wall, is a black box in the picture. It takes the light of the first row.
	var room := _room_above(p, w, top, line)
	if room < float(rule[2]) * 0.85:
		left = BRINK[0][3]
	var tone := GRANITE.lerp(GRANITE_DARK, rng.randf())
	tone = tone.lerp(GRANITE_WARM, rng.randf() * 0.5) * rng.randf_range(0.8, 1.15)
	var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
	if not _chunks.has(key):
		_chunks[key] = d._tool()
	_block(
		_chunks[key],
		Transform3D(_tipped(along, out, w), d.w3(p.x, p.y, top)),
		Vector3(w * 1.1 + 0.06, 1.3, float(rule[1]) * _depth(w)),
		[tone, left, 0.34, false, room == -INF]
	)


func _tipped(along: Vector3, out: Vector3, w: float) -> Basis:
	## A stone that lies as it fell: rubble any way it likes, a slab hardly tipped, and
	## always a little down toward the dark.
	var most := clampf(0.2 / w, 0.05, 0.3)
	var tip := Basis(along, rng.randf_range(0.0, most))
	tip = Basis(out, rng.randf_range(-most, most)) * tip
	return tip * Basis(along, Vector3.UP, out)


func _depth(w: float) -> float:
	return rng.randf_range(0.8, 1.15) if w < 0.6 else rng.randf_range(0.95, 1.35)


func _cut_away(p: Vector2) -> bool:
	var n: Vector2 = d.bk.outward(p)
	var far := p + n * 1.6
	return (
		(float(d.bk.wall_top(p, n)) < CUT_BELOW or n.dot(TO_CAMERA) > 0.25)
		and float(b.lerp_field(b.sd_pool, p.x, p.y)) > 1.6
		and float(b.lerp_field(b.sd_walk, far.x, far.y)) > 0.9
	)


func _row(chain: Array, row: int, bites: Array[Vector2]) -> int:
	## One row of stones along the stretches of an outline that are cut away.
	var step: float = (chain[1] as Vector2).distance_to(chain[0])
	var long := (chain.size() - 1) * step
	var at := rng.randf() * 0.5
	var made := 0
	var w := 0.0
	while at < long - 0.4:
		var i := clampi(int(at / step), 0, chain.size() - 2)
		var p: Vector2 = (chain[i] as Vector2).lerp(chain[i + 1], fposmod(at / step, 1.0))
		var square := float(b.field_at(b.floor_h, p.x, p.y)) < EMPIRE
		w = _next_width(w)
		if square:
			# A mason's kerb: long stones, with here and there a short one let in.
			w = rng.randf_range(0.45, 0.8) if rng.randf() < 0.3 else rng.randf_range(1.0, 2.1)
		var from := at
		at += w + 0.02
		# Bitten out: the row below shows there.
		if row == 0 and _bitten(bites, from + w * 0.4, from + w * 0.6):
			continue
		var mid := minf(from + w * 0.5, long - 0.01)
		i = clampi(int(mid / step), 0, chain.size() - 2)
		p = (chain[i] as Vector2).lerp(chain[i + 1], fposmod(mid / step, 1.0))
		if not _cut_away(p):
			continue
		_stone(p, w, row, square)
		made += 1
	return made


func _stone(p: Vector2, w: float, row: int, square: bool) -> void:
	var n: Vector2 = d.bk.outward(p)
	var rule: Array = ROWS[row]
	var foot := p - n * 0.6
	var base := float(b.h_at(foot.x, foot.y))
	var room := smoothstep(1.2, 2.8, float(d._off_walked(p.x, p.y)))
	var rise := lerpf(0.08, 0.24, room)
	var swing := 0.12
	var turn := rng.randf_range(-0.05, 0.05)
	if not square or row > 0:
		rise = lerpf(0.08, 0.3, room) * rng.randf_range(0.35, 1.5)
		swing = 0.3
		turn = rng.randf_range(-0.38, 0.38)
	var c := p + n * (float(rule[0]) + (0.0 if square else rng.randf_range(-0.12, 0.16)))
	rise = maxf(rise - float(rule[2]), 0.04 - float(rule[2]))
	# Over whatever ground lies out there, or the slope swallows it.
	var top := maxf(base + rise, float(b.h_at(c.x, c.y)) + rng.randf_range(0.02, 0.2))
	# But never so high on the camera's side that it hides who stands behind it.
	top = minf(top, base + (1.7 if n.dot(TO_CAMERA) < 0.25 else HIGHEST))
	var along := Vector3(-n.y, 0, -n.x).rotated(Vector3.UP, turn)
	var out := Vector3(n.x, 0, -n.y).rotated(Vector3.UP, turn)
	var deep := float(rule[1]) * (rng.randf_range(0.85, 1.2) if square else _depth(w))
	var tone := GRANITE.lerp(GRANITE_DARK, rng.randf())
	tone = tone.lerp(GRANITE_WARM, rng.randf() * 0.7) * rng.randf_range(0.8, 1.2)
	var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
	if not _chunks.has(key):
		_chunks[key] = d._tool()
	_block(
		_chunks[key],
		Transform3D(
			Basis(along, Vector3.UP, out) if square else _tipped(along, out, w * 1.5),
			d.w3(c.x, c.y, top)
		),
		Vector3(w, 0.9, deep),
		[tone, float(rule[3]), swing if not square else 0.05, square]
	)


func _block(st: SurfaceTool, xf: Transform3D, size: Vector3, look: Array) -> void:
	## A stone with its top at y = 0: uneven corners, a knocked-off edge that catches
	## the lamps, and faces that lose the light as they go down and out (local +z).
	var tone: Color = look[0]
	var left: float = look[1]
	var swing: float = look[2]
	var worn := 0.045 if look[3] else rng.randf_range(0.05, 0.12)
	# Broken stone is no box: it narrows to one end, and its long faces are askew.
	var narrow := [1.0, 1.0, 1.0, 1.0]
	if not look[3]:
		var end := rng.randi() % 2
		narrow[end] = rng.randf_range(0.45, 1.0)
		narrow[3 - end] = rng.randf_range(0.55, 1.0)
	var crown := []
	var lip := []
	var root := []
	for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		var x: float = q[0] * size.x * 0.5 + rng.randf_range(-swing, swing) * 0.3
		var z: float = (
			q[1] * size.z * 0.5 * float(narrow[crown.size()]) + rng.randf_range(-swing, swing) * 0.5
		)
		var y := rng.randf_range(-swing, swing) * 0.32
		crown.append(Vector3(x - q[0] * worn, y, z - q[1] * worn))
		lip.append(Vector3(x, y - worn * 0.8, z))
		root.append(Vector3(x, -size.y, z + (0.3 if q[1] > 0 else 0.0)))
	st.set_smooth_group(-1)
	var squared := 1.0 if look[3] else 0.0
	_poly(st, xf, crown, [tone * left, tone * left, tone * left * 0.6, tone * left * 0.6], squared)
	for k in range(4):
		var j := (k + 1) % 4
		var edge := tone * left * lerpf(0.7, 1.25, clampf(left, 0.0, 1.0))
		_poly(st, xf, [crown[k], crown[j], lip[j], lip[k]], [edge, edge, edge, edge], squared)
		var side := tone * left * (0.6 if k == 0 else 0.5)
		var dark: Color = side * 0.7 if look.size() > 4 and look[4] else d.ROOF_BLACK
		_poly(st, xf, [lip[k], lip[j], root[j], root[k]], [side, side, dark, dark], squared)


func _poly(st: SurfaceTool, xf: Transform3D, pts: Array, tones: Array, squared: float) -> void:
	var c := Vector3(0, -0.4, 0)
	var mid: Vector3 = (pts[0] + pts[1] + pts[2] + pts[3]) * 0.25
	var up: Vector3 = ((pts[2] as Vector3) - pts[0]).cross((pts[1] as Vector3) - pts[0])
	var turned := up.dot(mid - c) < 0.0
	# A turned basis can be left-handed; then the front is the other side.
	if xf.basis.determinant() < 0.0:
		turned = not turned
	for i: int in [0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]:
		var col: Color = tones[i]
		col.a = 0.0
		st.set_color(col)
		st.set_uv(Vector2(0.0, squared))
		st.add_vertex(xf * (pts[i] as Vector3))
