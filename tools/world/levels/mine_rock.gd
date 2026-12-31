extends RefCounted
## The rock of the Ember Mines (World & Levels tool, not shipped; called by
## dress_mine.gd): jointed granite, built block by block along the edge of every
## floor. In the town's workings the rock has split on its own slanting joints, and
## the wall steps in and out where the miners have followed them. Deeper down it is
## the empire's work, squared and laid in courses.
##
## References: the Great Orme's stopes, Agricola's woodcuts, granite joints of the
## Mournes. Original work.

const GRANITE := Color(0.33, 0.325, 0.33)
const GRANITE_DARK := Color(0.215, 0.212, 0.225)
const GRANITE_WARM := Color(0.34, 0.285, 0.245)
## Lowest wall that is built: the camera's side has only rubble along the edge.
const LOWEST := 1.9
## Lowest and highest course of the empire's masonry, metres.
const COURSE := Vector2(0.62, 1.05)
## Floor height below which the walls are the empire's.
const EMPIRE := -8.1
## The two sets of joints the granite splits on, degrees off level.
const FLAT_JOINT := 14.0
const STEEP_JOINT := 72.0
const JOINT := 0.022
const WORN_EDGE := 0.07
## A lamp's shadow of a wall comes from a plain sheet (metres between its points) set
## this far behind the deepest block: the blocks themselves, drawn again by every lamp
## whenever anybody moves, were most of what a fight in the harvest hall cost (#362).
const CAST_STEP := 1.0
const CAST_BACK := 0.62

var d: Object  ## the dresser
var b: Object
var rng := RandomNumberGenerator.new()
## Height of the dark sheet over the wall tops, by half metre of plan (see `sheet_at`).
var _dark_top := {}
var _squared := 0.0  ## 1 while laying the empire's masonry, for the shader


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b


func build(holder: Node) -> void:
	var node: Node = b.add(holder, Node3D.new(), "CaveWalls")
	rng.seed = 7400
	var chunks := {}
	var shades := {}
	var blocks := 0
	for chain: Array in d.bk.wall_chains(0.15):
		for run: Dictionary in _runs(chain):
			blocks += _face(chunks, run)
			_shade(shades, run)
	for key: Vector2i in chunks:
		var id := "%d_%d" % [key.x, key.y]
		var wall: MeshInstance3D = d._part(
			node, chunks[key], d.wall_mat(), "cave_wall_" + id, "Wall_" + id
		)
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var behind: Node = b.add(holder, Node3D.new(), "WallShades")
	for key: Vector2i in shades:
		var id := "%d_%d" % [key.x, key.y]
		var shade: MeshInstance3D = d._part(
			behind, shades[key], d.shade_mat(), "cave_shade_" + id, "Shade_" + id
		)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	print("mine rock: %d blocks" % blocks)


func _shade(shades: Dictionary, run: Dictionary) -> void:
	## What the lamps see of a wall: three points high, from under the floor to its top.
	var long: float = run["along"][-1]
	var many := maxi(1, int(ceil(long / CAST_STEP)))
	var last := []
	for i in range(many + 1):
		var s := _spot(run, long * i / many)
		var p: Vector2 = s["at"]
		var n: Vector2 = s["n"]
		var foot := p - n * 0.4
		var base := float(b.h_at(foot.x, foot.y))
		var row := []
		for t: float in [0.0, 0.5, 1.0]:
			var q := p + n * (CAST_BACK + 0.7 * t)
			var v := lerpf(-0.4, float(s["tall"]), t)
			row.append([Vector3(q.x, base + v, -q.y), Color.BLACK, 0.0])
		if not last.is_empty():
			var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
			if not shades.has(key):
				shades[key] = d._tool()
			for k in range(2):
				_quad(
					shades[key], [last[k], row[k], row[k + 1], last[k + 1]], Vector3(-n.x, 0, n.y)
				)
		last = row


func _runs(chain: Array) -> Array:
	## The stretches of an outline that have a wall to see: points, outward
	## directions, heights and metres along.
	var tops := []
	for p: Vector2 in chain:
		tops.append(d.bk.wall_top(p, d.bk.outward(p)))
	var out := []
	var run := {}
	var last := chain.size() - 1
	for i in range(chain.size()):
		# Soften the step where a tall wall meets the camera side's low kerb.
		var tall := 0.0
		var n := Vector2.ZERO
		for k in range(-3, 4):
			var j := clampi(i + k, 0, last)
			tall += float(tops[j]) / 7.0
			n += d.bk.outward(chain[j])
		if tall < LOWEST:
			run = {}
			continue
		if run.is_empty():
			run = {"at": [], "n": [], "tall": [], "along": []}
			out.append(run)
		var before: float = run["along"][-1] if run["along"] else 0.0
		var step: float = (chain[i] as Vector2).distance_to(run["at"][-1]) if run["at"] else 0.0
		run["at"].append(chain[i])
		run["n"].append(n.normalized())
		run["tall"].append(tall)
		run["along"].append(before + step)
	return out.filter(func(r: Dictionary) -> bool: return r["along"][-1] > 0.8)


func _spot(run: Dictionary, u: float) -> Dictionary:
	## The outline `u` metres along a run.
	var along: Array = run["along"]
	var i := clampi(along.bsearch(u) - 1, 0, along.size() - 2)
	var span := maxf(float(along[i + 1]) - float(along[i]), 0.001)
	var t := clampf((u - float(along[i])) / span, 0.0, 1.0)
	return {
		"at": (run["at"][i] as Vector2).lerp(run["at"][i + 1], t),
		"n": (run["n"][i] as Vector2).lerp(run["n"][i + 1], t).normalized(),
		"tall": lerpf(run["tall"][i], run["tall"][i + 1], t),
	}


func _face(chunks: Dictionary, run: Dictionary) -> int:
	## Fills one stretch of wall with blocks, from below the floor to the roof's dark.
	var long: float = run["along"][-1]
	var middle := _spot(run, long * 0.5)
	var foot: Vector2 = (middle["at"] as Vector2) - (middle["n"] as Vector2) * 0.4
	var highest := 0.0
	for h: float in run["tall"]:
		highest = maxf(highest, h)
	var stones := []
	var square := float(b.field_at(b.floor_h, foot.x, foot.y)) < EMPIRE
	if square:
		stones = _courses(long, highest)
	else:
		# In pieces of about 24 m, so the joints keep their slant round every bend.
		var pieces := maxi(1, roundi(long / 24.0))
		for k in range(pieces):
			var u0 := long * k / pieces
			var u1 := long * (k + 1) / pieces
			var sheet := PackedVector2Array(
				[Vector2(u0, -0.4), Vector2(u1, -0.4), Vector2(u1, highest), Vector2(u0, highest)]
			)
			_split(sheet, stones)
	var made := 0
	for stone: PackedVector2Array in stones:
		var c := Vector2.ZERO
		for q in stone:
			c += q / stone.size()
		var mid := _spot(run, c.x)
		if c.y < float(mid["tall"]) - 0.1:
			_block(chunks, run, stone, c, mid, square)
			made += 1
	_brow(chunks, run)
	return made


func _courses(long: float, highest: float) -> Array:
	## Squared stone in broken courses.
	var out := []
	var v := -0.4
	while v < highest:
		var course := rng.randf_range(COURSE.x, COURSE.y)
		var u := -rng.randf() * 0.8
		while u < long:
			var wide := rng.randf_range(0.7, 1.9) * (0.8 + 0.4 * course)
			var u0 := maxf(u, 0.0)
			var u1 := minf(u + wide, long)
			u += wide
			if u1 - u0 > 0.12:
				out.append(
					PackedVector2Array(
						[
							Vector2(u0, v),
							Vector2(u1, v),
							Vector2(u1, v + course),
							Vector2(u0, v + course)
						]
					)
				)
		v += course
	return out


func _split(piece: PackedVector2Array, out: Array) -> void:
	## Breaks a sheet of rock on its joints, always across its longer way, until
	## the pieces are of a size to lift. Some stay large.
	var lo := piece[0]
	var hi := piece[0]
	for q in piece:
		lo = lo.min(q)
		hi = hi.max(q)
	var size := hi - lo
	var area := 0.0
	for k in range(piece.size()):
		area += piece[k].cross(piece[(k + 1) % piece.size()]) * 0.5
	area = absf(area)
	if area < 0.05:
		return  # a sliver: the joint is only wider here
	if area < 0.55 or (area < 2.6 and rng.randf() < 0.3):
		out.append(piece)
		return
	var steep := size.x > size.y * 1.15
	var angle := deg_to_rad((STEEP_JOINT if steep else FLAT_JOINT) + rng.randf_range(-13.0, 13.0))
	var along := Vector2(cos(angle), sin(angle))
	var at := lo + size * Vector2(rng.randf_range(0.36, 0.64), rng.randf_range(0.36, 0.64))
	for side: float in [-1.0, 1.0]:
		var part := _cut(piece, at, along.orthogonal() * side)
		if part.size() > 2:
			_split(part, out)


func _cut(piece: PackedVector2Array, at: Vector2, away: Vector2) -> PackedVector2Array:
	## The part of a convex outline on the far side of a line.
	var out := PackedVector2Array()
	for k in range(piece.size()):
		var p := piece[k]
		var q := piece[(k + 1) % piece.size()]
		var dp := (p - at).dot(away)
		var dq := (q - at).dot(away)
		if dp >= 0.0:
			out.append(p)
		if (dp > 0.0 and dq < 0.0) or (dp < 0.0 and dq > 0.0):
			out.append(p.lerp(q, dp / (dp - dq)))
	return out


func _block(
	chunks: Dictionary,
	run: Dictionary,
	stone: PackedVector2Array,
	c: Vector2,
	mid: Dictionary,
	square: bool
) -> void:
	var p: Vector2 = mid["at"]
	var tall: float = mid["tall"]
	var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
	if not chunks.has(key):
		chunks[key] = d._tool()

	# How far this block stands out of the face, and how it leans.
	var out := rng.randf_range(-0.09, 0.09)
	var lean := Vector2(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.04, 0.06))
	if not square:
		out = rng.randf_range(-0.16, 0.16)
		out += 0.9 * b.noise.get_noise_3d(p.x * 1.6, c.y * 3.0, p.y * 1.6)
		lean = Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.22, 0.34))
		if rng.randf() < 0.12:
			out += 0.25  # a block has come away
		# The foot of the wall is worn back to one line, or its blocks overhang the
		# floor and read as scraps of paper where a narrow way is seen end-on.
		# So it is all the way up a squeeze, where shoulders and tubs have rubbed.
		var across: Vector2 = p - (mid["n"] as Vector2) * 1.9
		var room := smoothstep(-1.3, -1.9, float(b.lerp_field(b.sd_walk, across.x, across.y)))
		var free := smoothstep(0.1, 1.9, c.y) * lerpf(0.4, 1.0, room)
		out *= lerpf(0.25, 1.0, free)
		lean *= lerpf(0.2, 1.0, free)

	var tone := GRANITE.lerp(GRANITE_DARK, rng.randf())
	tone = tone.lerp(GRANITE_WARM, rng.randf() * rng.randf() * 0.8) * rng.randf_range(0.84, 1.16)
	var rub := 1.0 - smoothstep(2.2, 3.6, float(d._off_walked(p.x, p.y)))
	# Fresh pick work lies as high as an arm swings, and patchy.
	var fresh := smoothstep(3.3, 1.6, c.y) * smoothstep(0.1, 0.5, rng.randf())

	var ring := []
	for k in range(stone.size()):
		# Long sides get a point in the middle, so they follow a bend of the wall.
		var q := stone[k]
		var next := stone[(k + 1) % stone.size()]
		for f: float in [0.0, 0.5] if q.distance_to(next) > 0.8 else [0.0]:
			var e := q.lerp(next, f)
			var v := minf(e.y, tall + 0.1)
			var t := clampf(v / tall, 0.0, 1.0)
			var o := 0.26 + t * 0.7 + out + lean.x * (e.x - c.x) + lean.y * (e.y - c.y)
			# Kept in front of the terrain's own rise, or its black rock shows through.
			o = clampf(o, -0.02, 0.5 + t * 0.7)
			ring.append(_corner(_spot(run, e.x), o, v, tall, tone, rub, fresh))
	_squared = 1.0 if square else 0.0
	_stone(chunks[key], ring, mid["n"])


func _corner(
	s: Dictionary, o: float, v: float, tall: float, tone: Color, rub: float, fresh: float
) -> Array:
	## [position, colour, rub] of one corner of a block's face.
	var p: Vector2 = s["at"]
	var q: Vector2 = p + (s["n"] as Vector2) * o
	var t := v / tall
	# Measured from the floor just here: a road that falls takes the wall with it.
	var foot: Vector2 = p - (s["n"] as Vector2) * 0.4
	var base: float = b.h_at(foot.x, foot.y)
	# Contact shade at the foot and the roof's dark at the top.
	var c := tone * lerpf(0.5, 1.0, smoothstep(-0.25, 0.8, v))
	c = c.lerp(d.ROOF_BLACK, smoothstep(0.6, 0.92, t))
	var reach: float = 2.2 + 0.9 * b.noise2.get_noise_2d(p.x * 2.0, p.y * 2.0)
	var worn := rub * (1.0 - smoothstep(reach - 0.6, reach + 0.7, v))
	# Paler still where his dark side stands against the wall and not the floor.
	var rubbed: Color = d.rubbed_color() * (0.5 + 1.6 * tone.g)
	c = c.lerp(rubbed * (1.0 + 0.6 * float(d._worn_spot(p.x, p.y))), worn * 0.88)
	c.a = fresh * (1.0 - worn)
	return [Vector3(q.x, base + v, -q.y), c, worn]


func _stone(st: SurfaceTool, ring: Array, n: Vector2) -> void:
	## A block's face with its edges knocked off, and sides running back into the
	## joints. Flat shaded.
	var into := Vector3(n.x, 0, -n.y)
	var many := ring.size()
	var c := Vector3.ZERO
	var mean := Color(0, 0, 0, 0)
	for q: Array in ring:
		c += (q[0] as Vector3) / many
		mean += (q[1] as Color) / many
	var lip := []  # the outline at the joint
	var front := []  # the face proper
	var root := []  # back in the rock
	for q: Array in ring:
		var at: Vector3 = q[0]
		var to := (c - at).normalized()
		var edge := at + to * JOINT + into * rng.randf_range(0.02, 0.09)
		var worn: Color = q[1]
		lip.append([edge, worn * 0.8, q[2]])
		front.append([at + to * minf(WORN_EDGE + JOINT, at.distance_to(c) * 0.4), worn, q[2]])
		root.append([edge + into * 0.4, worn * 0.25, q[2]])
	st.set_smooth_group(-1)
	for k in range(many):
		var j := (k + 1) % many
		_quad(st, [lip[k], lip[j], front[j], front[k]], -into)
		_quad(st, [root[k], root[j], lip[j], lip[k]], (lip[k][0] + lip[j][0]) * 0.5 - c)
	# The face: broken once more round a high point, as granite breaks.
	mean *= rng.randf_range(0.94, 1.08)
	var at := c.lerp(front[rng.randi() % many][0], rng.randf() * 0.6)
	var peak := [at - into * rng.randf_range(-0.05, 0.13), mean, ring[0][2]]
	for k in range(many):
		_tri(st, front[k], front[(k + 1) % many], peak, -into)


func _quad(st: SurfaceTool, q: Array, out: Vector3) -> void:
	_tri(st, q[0], q[1], q[2], out)
	_tri(st, q[0], q[2], q[3], out)


func _tri(st: SurfaceTool, a: Array, p: Array, q: Array, out: Vector3) -> void:
	var up: Vector3 = ((q[0] as Vector3) - a[0]).cross((p[0] as Vector3) - a[0])
	for v: Array in [a, p, q] if up.dot(out) >= 0.0 else [a, q, p]:
		st.set_color(v[1])
		st.set_uv(Vector2(v[2], _squared))
		st.add_vertex(v[0])


## How high the dark over a wall lies at a plan point; -INF where there is none.
func sheet_at(p: Vector2) -> float:
	return _dark_top.get(Vector2i((p * 2.0).round()), -INF)


func _brow(chunks: Dictionary, run: Dictionary) -> void:
	## The dark over the wall: from the top course back to the rock behind.
	var cap: Color = d.ROOF_BLACK
	cap.a = 0.0
	var at: Array = run["at"]
	var last := []
	for i in range(at.size()):
		var p: Vector2 = at[i]
		var n: Vector2 = run["n"][i]
		var f := p - n * 0.4
		var top: float = float(b.h_at(f.x, f.y)) + float(run["tall"][i])
		var near := p + n * 0.95
		# On over the terrain's own slope until that has gone black too, or its triangles
		# show as teeth along the edge; never as far as the next room.
		var far := 3.0
		while (
			far < 5.5 and float(b.field_at(b.sd_walk, p.x + n.x * far, p.y + n.y * far)) > far * 0.8
		):
			far += 0.5
		# Nor over a thin rib of rock into the floor on its other side.
		while far > 1.6 and float(b.lerp_field(b.sd_walk, p.x + n.x * far, p.y + n.y * far)) < 1.7:
			far -= 0.2
		var mid := p + n * minf(2.2, (0.95 + far) * 0.5)
		var back := p + n * far
		# Down to the rock behind, however low that lies: carried on level, the dark stood
		# metres over it and cut straight across the next road (the Oath Gate's).
		var behind := float(b.h_at(back.x, back.y)) + 0.2
		var over := maxf(
			float(b.h_at(mid.x, mid.y)) + 0.35, minf(top + 0.35, lerpf(top, behind, 0.4))
		)
		var row := [
			[Vector3(near.x, top - 0.25, -near.y), cap, 0.0],
			[Vector3(mid.x, over, -mid.y), cap, 0.0],
			[Vector3(back.x, behind, -back.y), cap, 0.0],
		]
		for k in range(9):
			var t := k / 8.0
			var cell := Vector2i((near.lerp(back, t) * 2.0).round())
			var up: float = lerpf(top - 0.25, over, minf(t * 2.0, 1.0))
			_dark_top[cell] = maxf(
				sheet_at(cell * 0.5), lerpf(up, behind, maxf(t * 2.0 - 1.0, 0.0))
			)
		if not last.is_empty():
			var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
			if not chunks.has(key):
				chunks[key] = d._tool()
			(chunks[key] as SurfaceTool).set_smooth_group(-1)
			for k in range(2):
				_quad(chunks[key], [last[k], row[k], row[k + 1], last[k + 1]], Vector3.UP)
		last = row
