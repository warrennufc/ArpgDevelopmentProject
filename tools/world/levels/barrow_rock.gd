extends "res://tools/world/levels/mine_rock.gd"
## The rock of Barrowdeep (World & Levels tool, not shipped; called by
## dress_barrow.gd): bedded limestone that water has opened. A wall is one finely
## displaced sheet: level beds that stand proud or lie back, joints down through
## each bed, a block fallen out here and there, hollows where the water ate, and
## flowstone poured over all of it. On the camera's side, where there is no wall to
## see, a broken lip of rock ends the floor.
##
## References: the Barrowdeep concept pack (PR 129), Dunmore Cave, Aillwee and the
## Burren's bedding. Original work.

const GRAIN_TABLE := preload("res://tools/world/levels/grain_table.gd")
const LIMESTONE := Color(0.385, 0.375, 0.35)
const LIMESTONE_DARK := Color(0.215, 0.215, 0.22)
const LIMESTONE_BUFF := Color(0.41, 0.35, 0.265)
const CALCITE := Color(0.56, 0.5, 0.4)
## Metres between the points of a wall, along it and up it.
const ALONG := 0.2
const UP := 0.17
## Thinnest and thickest bed, and the usual run of a joint, metres.
const BEDS := Vector2(0.18, 1.7)
const JOINTS := Vector2(1.4, 5.2)
## Below this plan y the tomb's own masonry covers the rock.
const CAVE_FROM := 186.0
## Section of the lip on the camera's side: metres out from the floor's edge.
const LIP := [-0.6, -0.35, -0.1, 0.1, 0.35, 0.65, 1.0, 1.4, 1.9, 2.5, 3.2]

## A lamp's shadow of a wall comes from a coarser sheet (metres between its points) set
## this far back in the rock, so the wall never shades itself in patches.
const SHADE_STEP := 0.8
const SHADE_BACK := 0.22
## How far the dark over a wall takes on the colour of the hill behind it. Not all the
## way: this rock's shader comes out paler than the ground's from the same colour.
const BEHIND := 0.38

var nz := FastNoiseLite.new()
var _partings := PackedFloat32Array()  ## the heights of the beds' joints, bottom up


func _init(dresser: Object) -> void:
	super._init(dresser)
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 1.0
	nz.fractal_type = FastNoiseLite.FRACTAL_NONE
	nz.seed = 41
	rng.seed = 4100
	var y := -18.0
	while y < 14.0:
		_partings.append(y)
		y += lerpf(BEDS.x, BEDS.y, pow(rng.randf(), 2.0))


func build(holder: Node) -> void:
	var node: Node = b.add(holder, Node3D.new(), "CaveWalls")
	rng.seed = 4110
	var chunks := {}
	var shades := {}
	var points := 0
	var metres := 0.0
	var lips := {}
	for chain: Array in d.bk.wall_chains(0.15):
		for run: Dictionary in _runs(chain):
			points += _sheet(chunks, shades, run)
			metres += float(run["along"][-1])
		_lip(lips, chain)
	for key: Vector2i in chunks:
		var id := "%d_%d" % [key.x, key.y]
		var wall: MeshInstance3D = d._part(
			node, chunks[key], rock_mat(), "cave_wall_" + id, "Wall_" + id
		)
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for key: Vector2i in shades:
		var id := "%d_%d" % [key.x, key.y]
		var shade: MeshInstance3D = d._part(
			node, shades[key], d.shade_mat(), "cave_shade_" + id, "Shade_" + id
		)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var edge: Node = b.add(holder, Node3D.new(), "FloorLips")
	for key: Vector2i in lips:
		var id := "%d_%d" % [key.x, key.y]
		var mi: MeshInstance3D = d._part(
			edge, lips[key], rock_mat(), "floor_lip_" + id, "Lip_" + id
		)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("barrow rock: %.0f m of wall, %d points" % [metres, points])


func rock_mat() -> Material:
	if not b.mats.has("barrow_limestone"):
		var m := ShaderMaterial.new()
		m.resource_name = "barrow_limestone"
		m.shader = load("res://assets/shaders/world/limestone.gdshader") as Shader
		m.set_shader_parameter("grain", GRAIN_TABLE.texture(b))
		b.mats["barrow_limestone"] = m
	return b.mats["barrow_limestone"]


# --- the walls ----------------------------------------------------------------


func _sheet(chunks: Dictionary, shades: Dictionary, run: Dictionary) -> int:
	var long: float = run["along"][-1]
	var many := maxi(2, int(ceil(long / ALONG)))
	var highest := 0.0
	for h: float in run["tall"]:
		highest = maxf(highest, h)
	var rows := int(ceil((highest + 0.4) / UP))
	var pours := _pours(run)
	var last := []
	var last_shade := []
	var skip := maxi(1, int(round(SHADE_STEP / ALONG)))
	for i in range(many + 1):
		var u := long * i / many
		var spot := _spot(run, u)
		var column := _column(spot, u, rows, pours)
		if i % skip == 0 or i == many:
			var thin := _thinned(column["pts"], spot["n"])
			if not last_shade.is_empty():
				var at: Vector2 = column["at"]
				var home := Vector2i(int(at.x) / d.CHUNK, int(at.y) / d.CHUNK)
				if not shades.has(home):
					shades[home] = d._tool()
				stitch(shades[home], last_shade, thin, column["room"])
			last_shade = thin
		if not last.is_empty():
			var p: Vector2 = column["at"]
			var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
			if not chunks.has(key):
				chunks[key] = d._tool()
			stitch(chunks[key], last, column["pts"], column["room"])
		last = column["pts"]
	return (many + 1) * rows


func _thinned(pts: Array, n: Vector2) -> Array:
	## The same wall in a few points, a hand's breadth behind its face, for lamps to
	## cast. The fine one drawn again for every lamp took a view to two million triangles.
	var out := []
	var back := Vector3(n.x, 0, -n.y) * SHADE_BACK
	var skip := maxi(1, int(round(SHADE_STEP / UP)))
	for r in range(0, pts.size() + skip - 1, skip):
		var q: Array = pts[mini(r, pts.size() - 1)]
		out.append([(q[0] as Vector3) + back, q[1], q[2]])
	return out


func _pours(run: Dictionary) -> Array:
	## Where flowstone comes down this stretch: [metres along, half width, share of
	## the wall it covers, phase].
	var out := []
	var long: float = run["along"][-1]
	var u := rng.randf_range(1.0, 6.0)
	while u < long:
		var s := _spot(run, u)
		var p: Vector2 = s["at"]
		var free: bool = (
			p.y > CAVE_FROM
			and float(s["tall"]) > 3.0
			and float(d._off_walked(p.x, p.y)) > 2.4
			and not d._near_landmark(p.x, p.y, 1.4)
		)
		if free:
			var wide := rng.randf_range(0.55, 1.7)
			out.append([u, wide, rng.randf_range(0.62, 1.05), rng.randf() * TAU])
			if rng.randf() < 0.5:  # and a thinner one beside it
				out.append(
					[u + wide + 0.7, wide * 0.5, rng.randf_range(0.35, 0.7), rng.randf() * TAU]
				)
		u += rng.randf_range(4.0, 11.0) if free else 1.0
	return out


func _column(s: Dictionary, u: float, rows: int, pours: Array) -> Dictionary:
	## One upright line of the sheet: [position, colour, rub], floor to roof.
	var p: Vector2 = s["at"]
	var n: Vector2 = s["n"]
	# Between two floors the rock runs out to an edge: it stops short of the next room,
	# and stands lower the thinner it is.
	var depth := 0.0
	while depth < 5.5 and _in_rock(p + n * (depth + 0.25), depth + 0.25):
		depth += 0.25
	var tall := lerpf(0.5, float(s["tall"]), smoothstep(0.1, 1.4, depth))
	var foot := p - n * 0.4
	var base: float = b.h_at(foot.x, foot.y)
	var rub := 1.0 - smoothstep(2.2, 3.6, float(d._off_walked(p.x, p.y)))
	# In a squeeze the rock is rubbed back to one line, or it would cover the way.
	var across := p - n * 1.9
	var room := smoothstep(-1.2, -1.9, float(b.lerp_field(b.sd_walk, across.x, across.y)))
	var over: float = b.rock_over(p.x, p.y)
	var cap: Color = (d.ROOF_BLACK as Color).lerp(Color(0.1, 0.09, 0.065), 1.0 - over)
	var pts := []
	for r in range(rows + 1):
		var y := lerpf(-0.4, tall, float(r) / rows)
		var t := clampf(y / tall, 0.0, 1.0)
		var bed := _bed(p, u, base + y)
		var o: float = 0.22 + t * 0.66 + float(bed["out"]) * lerpf(0.4, 1.0, room)
		var tone: Color = bed["tone"]
		var flow := 0.0
		for q: Array in pours:
			var got := _pour(q, u, y, tall)
			if got.x > flow:
				flow = got.x
				o = lerpf(o, 0.1 + t * 0.7 + got.y, got.x)
				tone = tone.lerp(CALCITE * got.z, got.x)
		# Kept in front of the terrain's own rise, or its black rock shows through, and
		# off the floor people walk on.
		o = clampf(o, lerpf(-0.02, -0.4, flow * room), minf(0.52 + t * 0.7, depth + 0.1))
		var c := tone * lerpf(0.5, 1.0, smoothstep(-0.25, 0.8, y))
		c = c.lerp(cap, smoothstep(0.62, 0.95, t))
		var reach: float = 2.2 + 0.9 * nz.get_noise_2d(p.x * 0.3, p.y * 0.3)
		var worn := rub * (1.0 - smoothstep(reach - 0.6, reach + 0.7, y))
		c = c.lerp(d.rubbed_color() * (0.45 + 1.5 * tone.g), worn * 0.9)
		c.a = flow * (1.0 - worn)
		var at := p + n * o
		pts.append([Vector3(at.x, base + y, -at.y), c, worn])
	pts.append_array(_over(p, n, base + tall, cap, depth))
	return {"at": p, "pts": pts, "room": Vector3(-n.x, 0.1, n.y)}


func _bed(p: Vector2, u: float, y: float) -> Dictionary:
	## How far the bare rock lies back at one point of a wall, and its colour.
	var lie := y + 0.02 * p.x + 0.1 * nz.get_noise_2d(p.x * 0.16, p.y * 0.16)
	var k := clampi(_partings.bsearch(lie) - 1, 0, _partings.size() - 2)
	var low := _partings[k]
	var thick := _partings[k + 1] - low
	var edge := minf(lie - low, low + thick - lie)
	# The bed as a whole stands proud or lies back, and goes on doing so for metres.
	var out := 0.34 * nz.get_noise_3d(p.x * 0.17, k * 7.3, p.y * 0.17)
	# Its joints, and the blocks between them.
	var wide := lerpf(JOINTS.x, JOINTS.y, _hash(k, 1)) * (0.7 + 0.5 * thick)
	# They lean, each bed its own way.
	var along := (u + (lie - low) * (_hash(k, 8) - 0.5) * 1.1) / wide + _hash(k, 2) * 9.0
	var cell := floori(along)
	var from := cell + 0.35 * (_hash(k, cell) - 0.5)
	var to := cell + 1 + 0.35 * (_hash(k, cell + 1) - 0.5)
	var block := cell
	if along < from:
		block = cell - 1
	elif along > to:
		block = cell + 1
	var nearest := cell if absf(along - from) < absf(along - to) else cell + 1
	var crack := minf(absf(along - from), absf(along - to)) * wide
	# Most are tight; now and then water has opened one wide.
	var gape := lerpf(0.25, 1.0, pow(_hash(k * 13, nearest), 2.0))
	out += 0.17 * (_hash(k * 3 + 1, block) - 0.5)
	var gone := _hash(k * 5 + 2, block) < 0.09
	if gone:
		out += 0.3
	# Water has rounded every edge and opened the joints between.
	var open := 0.4 + 0.6 * _hash(k, 4)
	var part := 1.0 - smoothstep(0.02, 0.15, edge)
	var split := (1.0 - smoothstep(0.02, 0.06 + 0.12 * gape, crack)) * gape
	var cut := maxf(part * open, split)
	out += 0.17 * cut
	out += 0.07 * nz.get_noise_3d(p.x * 0.8, y * 1.3, p.y * 0.8)
	out += 0.035 * nz.get_noise_3d(p.x * 2.3, y * 2.6, p.y * 2.3)
	var tone := LIMESTONE.lerp(LIMESTONE_DARK, 0.75 * _hash(k * 7, block))
	tone = tone.lerp(LIMESTONE_BUFF, 0.55 * _hash(k, 6) * _hash(k * 11, block))
	tone *= 0.9 + 0.22 * nz.get_noise_3d(p.x * 0.5, y * 0.8, p.y * 0.5)
	tone *= 1.0 - 0.62 * cut
	if gone:
		tone *= 0.72
	return {"out": out, "tone": tone}


func _pour(q: Array, u: float, y: float, tall: float) -> Vector3:
	## Flowstone at one point: how much of it there is, how far it stands out of the
	## wall's slope (negative is into the room) and its shade.
	var top := tall * float(q[2])
	var t := clampf(y / top, 0.0, 1.2)
	# It comes out of one bed narrow, spreads, and lands in an apron.
	var half := float(q[1]) * (lerpf(1.0, 0.3, pow(minf(t, 1.0), 1.3)) + 0.45 * exp(-y * 2.2))
	var phase := float(q[3])
	var side := (u - float(q[0])) / half
	side += 0.18 * sin(y * 1.7 + phase) + 0.25 * nz.get_noise_2d(u * 0.7 + phase * 9.0, y * 1.1)
	var there := 1.0 - smoothstep(0.86, 1.0, absf(side))
	# It wells out of a joint in the rock, so its head is ragged, not cut.
	var head := 0.88 + 0.22 * nz.get_noise_2d(u * 1.6, phase * 5.0)
	there *= 1.0 - smoothstep(head - 0.08, head, t)
	if there <= 0.0:
		return Vector3.ZERO
	var fall := cos(clampf(side, -1.0, 1.0) * PI * 0.5)
	# Pipes and curtains: folds that follow the fall, each run its own width, and
	# lobes where one pulse of water stopped over the last.
	var run := side * float(q[1]) + 0.12 * sin(y * 1.3 + phase)
	var fold := nz.get_noise_2d(run * 2.6 + phase * 7.0, y * 0.22) * 1.2
	fold += 0.5 * nz.get_noise_2d(run * 6.0 + phase * 3.0, y * 0.5)
	var lobe := y * 0.8 + 0.9 * nz.get_noise_2d(run * 1.1 + 40.0, y * 0.3 + phase) + phase
	var step := fposmod(lobe, 1.0)
	var full := smoothstep(head, 0.5, t)
	var out := (-0.4 * sqrt(maxf(fall, 0.0)) - 0.16 * fold - 0.13 * (1.0 - step) * fall) * full
	out -= 0.34 * exp(-y * 2.2) * fall
	var shade := 0.5 + 0.42 * smoothstep(-0.75, 0.55, fold) + 0.16 * (1.0 - step)
	# Dark where it turns back to meet the wall.
	shade *= lerpf(0.42, 1.0, smoothstep(0.0, 0.55, fall))
	return Vector3(there, out, shade * lerpf(0.5, 0.86, full))


func _in_rock(q: Vector2, off: float) -> bool:
	return float(b.lerp_field(b.sd_walk, q.x, q.y)) > off * 0.6


func _over(p: Vector2, n: Vector2, top: float, cap: Color, depth: float) -> Array:
	## The dark over the wall: on over the terrain's own slope until that has gone
	## black too, or its triangles show as teeth; never as far as the next room. On the
	## open hill there is turf or a cairn behind, and the rock only turns under it.
	## Near that hill the ground behind is not black, so the dark takes on its colour
	## toward its back edge, or it ends as a hard black patch on paler rock.
	var dark := cap
	dark.a = 0.0
	var cave: bool = float(b.rock_over(p.x, p.y)) > 0.6
	var ends := [[1.25, 0.05], [2.2, 0.3], [maxf(3.0, depth), 0.2]]
	if not cave:
		ends = [[1.0, 0.05], [1.3, -0.3], [1.5, -0.8]]
	var out := []
	for q: Array in ends:
		var at := p + n * minf(float(q[0]), depth + 0.1)
		var y := top + float(q[1])
		if cave and float(q[0]) > 1.5:
			y = maxf(top, float(b.h_at(at.x, at.y))) + float(q[1])
		var tone := dark
		if cave and float(q[0]) > 1.5 and float(b.field_at(b.sd_walk, at.x, at.y)) > 1.8:
			tone = dark.lerp(d.terrain_color(b, roundi(at.x), roundi(at.y)), BEHIND)
			tone.a = 0.0
		out.append([Vector3(at.x, y, -at.y), tone, 0.0])
	return out


func stitch(st: SurfaceTool, a: Array, c: Array, out: Vector3) -> void:
	## Joins two rows of points; the side facing `out` is the front.
	var facing := Vector3.ZERO
	for r in range(a.size() - 1):
		var p: Vector3 = a[r][0]
		facing += (p - (c[r][0] as Vector3)).cross(p - (c[r + 1][0] as Vector3))
	var turned := facing.dot(out) < 0.0
	st.set_smooth_group(0)
	for r in range(a.size() - 1):
		var quad := [a[r], c[r + 1], c[r], a[r], a[r + 1], c[r + 1]]
		if turned:
			quad = [a[r], c[r], c[r + 1], a[r], c[r + 1], a[r + 1]]
		for v: Array in quad:
			st.set_color(v[1])
			st.set_uv(Vector2(v[2], 0.0))
			st.add_vertex(v[0])


func _hash(a: int, c: int) -> float:
	var h := (a * 73856093) ^ (c * 19349663) ^ 0x5bd1e995
	h = (h ^ (h >> 13)) * 1274126177
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


# --- the floor's edge -----------------------------------------------------------


func _lip(chunks: Dictionary, chain: Array) -> void:
	## Where the camera looks over the edge of a floor: broken beds a hand or two
	## high, going down into the dark. Without it the floor ends like cut paper.
	var last := []
	for i in range(chain.size() * 2 - 1):
		var p: Vector2 = chain[i / 2]
		if i % 2 == 1:
			p = p.lerp(chain[i / 2 + 1], 0.5)
		var n: Vector2 = d.bk.outward(p)
		var far := p + n * 1.6
		var wanted: bool = (
			p.y > 152.0
			and float(d.bk.wall_top(p, n)) < LOWEST + 0.4
			and float(b.lerp_field(b.sd_pool, p.x, p.y)) > 1.6
			and float(b.lerp_field(b.sd_walk, far.x, far.y)) > 0.9
			and float(b.rock_over(p.x, p.y)) > 0.6
		)
		if not wanted:
			last = []
			continue
		var row := _lip_row(p, n)
		if not last.is_empty():
			var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
			if not chunks.has(key):
				chunks[key] = d._tool()
			stitch(chunks[key], last, row, Vector3.UP)
		last = row


func _lip_row(p: Vector2, n: Vector2) -> Array:
	var foot := p - n * 0.6
	var base: float = b.h_at(foot.x, foot.y)
	# Low where the hero walks hard by it, so it never covers more than his feet.
	var room := smoothstep(1.2, 2.6, float(d._off_walked(p.x, p.y)))
	# Broken in blocks: each stands at its own height and ends at its own line.
	var block := nz.get_noise_2d(p.x * 0.55, p.y * 0.55)
	var chip := nz.get_noise_2d(p.x * 1.7 + 30.0, p.y * 1.7)
	var rise := lerpf(0.1, 0.34, room) * (0.75 + 0.9 * block + 0.35 * chip)
	rise = floorf(maxf(rise, 0.03) / 0.09) * 0.09 + 0.05
	var set_in := 0.42 * nz.get_noise_2d(p.x * 0.6, p.y * 0.6 + 50.0) + 0.16 * chip
	var tone := LIMESTONE.lerp(LIMESTONE_DARK, 0.5 + 0.5 * block)
	tone = tone.lerp(LIMESTONE_BUFF, 0.25 + 0.25 * chip) * 0.85
	var out := []
	for k in range(LIP.size()):
		var o: float = LIP[k] + set_in * (1.0 if k < 7 else 0.0)
		var at := p + n * o
		var ground: float = b.h_at(at.x, at.y)
		var up := smoothstep(-0.35, 0.1, LIP[k])
		var y := lerpf(ground - 0.12, maxf(base, ground) + rise, up)
		if k > 5:
			y = maxf(ground + 0.05, y - 0.05 * (k - 5))
		y += 0.05 * nz.get_noise_3d(at.x * 2.1, k, at.y * 2.1)
		var into := smoothstep(0.2, 2.1, LIP[k] + 0.8 * chip + 0.5 * block)
		var c := (tone * (0.55 + 0.45 * up)).lerp(d.ROOF_BLACK, into)
		c.a = 0.0
		out.append([Vector3(at.x, y, -at.y), c, 0.0])
	return out


# --- dripstone ------------------------------------------------------------------


func dripstone(st: SurfaceTool, r: float, tall: float) -> void:
	## A stalagmite and its young, grown out of one boss of flowstone: every one a
	## stack of tiers where the drip has splashed, fluted below each.
	_boss(st, r)
	_drip(st, Vector3.ZERO, r * 0.62, tall)
	var young := rng.randi_range(3, 5)
	var turn := rng.randf() * TAU
	for k in range(young):
		var a := turn + TAU * (k + rng.randf_range(-0.25, 0.25)) / young
		var at := Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(0.75, 1.05)
		var h := tall * rng.randf_range(0.15, 0.62)
		_drip(st, at, r * lerpf(0.16, 0.34, h / (tall * 0.5)), h)


func _boss(st: SurfaceTool, r: float) -> void:
	var rings := []
	for i in range(6):
		var t := i / 5.0
		var ring := []
		for j in range(23):
			var a := TAU * (j % 22) / 22.0
			var lobe := 1.0 + 0.16 * sin(a * 3.0 + r * 9.0) + 0.07 * sin(a * 7.0)
			var w := r * lerpf(1.75, 0.3, t) * lobe
			var y := 0.24 * r * sqrt(t) * 1.6 - 0.1 * (1.0 - t)
			var shade := 0.55 + 0.35 * t
			ring.append([Vector3(cos(a) * w, y, sin(a) * w), CALCITE * shade, 0.0])
		rings.append(ring)
	_rings(st, rings)


func _drip(st: SurfaceTool, foot: Vector3, r: float, tall: float) -> void:
	var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05)) * tall
	var phase := rng.randf() * TAU
	var tier := rng.randf_range(0.26, 0.45)
	var rows := maxi(8, int(tall / 0.075))
	var sides := 20 if r > 0.2 else 10
	var tone := CALCITE.lerp(LIMESTONE, rng.randf_range(0.1, 0.55))
	var rings := []
	for i in range(rows + 1):
		var t := float(i) / rows
		var y := t * tall
		var w := r * (1.0 - 0.72 * pow(t, 0.9)) + r * 0.7 * exp(-y * 4.0)
		# The rounded crown.
		w *= sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (t - 0.93) / 0.07), 2.0)))
		var ring := []
		for j in range(sides + 1):
			var a := TAU * (j % sides) / sides
			var way := Vector2(cos(a), sin(a))
			# The splash tiers climb and wander round it, never one ring over the next.
			var lie := (
				y / tier + phase + 0.9 * nz.get_noise_3d(way.x * 0.6, y * 0.9, way.y * 0.6 + phase)
			)
			var step := fposmod(lie, 1.0)
			var pipe := nz.get_noise_3d(way.x * 1.9, y * 0.5 + phase * 5.0, way.y * 1.9)
			var here := w * (1.0 + 0.2 * (0.6 - step) + 0.3 * pipe)
			var at := foot + lean * t * t + Vector3(way.x * here, y - 0.05, way.y * here)
			var shade := (0.5 + 0.34 * t) * (0.66 + 0.4 * smoothstep(1.0, 0.45, step))
			shade *= 1.0 + 0.4 * pipe
			var c := tone * shade
			c.a = 0.9
			ring.append([at, c, 0.0])
		rings.append(ring)
	_rings(st, rings)


func _rings(st: SurfaceTool, rings: Array) -> void:
	## Rings from the foot up, joined; each ring closes on itself.
	for i in range(rings.size() - 1):
		var lower: Array = rings[i]
		var upper: Array = rings[i + 1]
		for j in range(lower.size() - 1):
			var out := Vector3.ZERO
			for k in range(lower.size() - 1):
				out -= (lower[k][0] as Vector3) / (lower.size() - 1)
			out = (out + lower[j][0]) * Vector3(1, 0, 1) + Vector3(0, 0.01, 0)
			stitch(st, [lower[j], upper[j]], [lower[j + 1], upper[j + 1]], out)
