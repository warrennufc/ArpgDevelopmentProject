extends RefCounted
## What lies on Barrowdeep's cave floors (World & Levels tool, not shipped; called by
## dress_barrow.gd): terraces of rimstone holding clear water, the hold's laid
## paving, beds of rock fallen from the walls, the oak boat and the waypoint stone.
##
## References: Aillwee and Dunmore Cave (rimstone), Lough Neagh's dugout boats, the
## paving of Irish tower houses. Original work.

const CALCITE := Color(0.56, 0.5, 0.4)
const LIMESTONE := Color(0.385, 0.375, 0.35, 0.0)
const LIMESTONE_DARK := Color(0.215, 0.215, 0.22, 0.0)
const OAK := Color(0.36, 0.295, 0.215)
const DARK_OAK := Color(0.1, 0.082, 0.066)
## Squares of the rimstone's mesh, metres.
const FINE := 0.09
## How far a hall's paving is turned from the map's own axes, so its courses never
## run corner to corner across the screen like tiles.
const LAID := 0.42

var d: Object  ## the dresser
var b: Object
var bk: RefCounted
var rock: RefCounted
var rng := RandomNumberGenerator.new()


func _init(dresser: Object, rock_kit: RefCounted) -> void:
	d = dresser
	b = dresser.b
	bk = dresser.bk
	rock = rock_kit


# --- rimstone -----------------------------------------------------------------


func gours(holder: Node) -> void:
	## Pans of still water behind thin winding lips of calcite, a hand high at most,
	## stepping down from the middle: low enough to walk over.
	## Each terrace is a mesh of its own: as one, all of them were drawn wherever one was.
	rng.seed = 3830
	var look: RefCounted = d.BARROW_LOOK.new(d)
	var i := 0
	for g: Array in b.z["cave"]["gours"]:
		var stone: SurfaceTool = d._tool()
		var water: SurfaceTool = d._tool()
		_terrace(stone, water, Vector2(g[0], g[1]), float(g[2]))
		if water.commit().get_surface_count() == 0:
			print("rimstone: no room at %s, left out" % [g])
			continue
		d._part(holder, stone, rock.rock_mat(), "gour_lips_%d" % i, "GourLips_%d" % i)
		d._part(holder, water, look._pan_water(), "gour_water_%d" % i, "GourWater_%d" % i)
		i += 1


func _terrace(stone: SurfaceTool, water: SurfaceTool, c: Vector2, reach: float) -> void:
	# The pans: uneven, small at the rim of the patch and wide in the middle.
	var pans := []
	for k in range(400):
		var a := rng.randf() * TAU
		var out := pow(rng.randf(), 0.6) * reach * 1.25
		var p := c + Vector2(cos(a) * 1.25, sin(a) * 0.85) * out
		var room := lerpf(1.35, 0.5, out / (reach * 1.25)) * (0.55 + reach * 0.17)
		var free := true
		for q: Dictionary in pans:
			free = free and p.distance_to(q["at"]) > room
		if free:
			var held := (
				out < reach * 0.92
				and float(b.lerp_field(b.sd_walk, p.x, p.y)) < -0.4
				and float(d._off_walked(p.x, p.y)) > 1.6
			)
			var level := float(b.h_at(p.x, p.y)) + 0.04 + 0.06 * (1.0 - out / reach)
			pans.append({"at": p, "held": held, "level": level})
	var n := int(ceil((reach * 1.3 + 0.8) / FINE))
	var rows := []
	for j in range(-n, n + 1):
		var row := []
		for i in range(-n, n + 1):
			row.append(_rim(pans, c + Vector2(i, j) * FINE))
		rows.append(row)
	stone.set_smooth_group(0)
	for j in range(n * 2):
		for i in range(n * 2):
			var quad := [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
			if quad.all(func(q: Dictionary) -> bool: return not q["crust"]):
				continue
			for k: int in [0, 2, 1, 0, 3, 2]:
				stone.set_color(quad[k]["tone"])
				stone.set_uv(Vector2.ZERO)
				stone.add_vertex(quad[k]["pos"])
			var pan: int = quad[0]["pan"]
			if pan < 0 or quad.any(func(q: Dictionary) -> bool: return int(q["pan"]) != pan):
				continue
			for k: int in [0, 2, 1, 0, 3, 2]:
				var pos: Vector3 = quad[k]["pos"]
				# COLOR.r is how shallow it is: the pale bed shows through at the lip.
				water.set_color(Color(quad[k]["shallow"], 0.0, 0.0))
				water.add_vertex(Vector3(pos.x, float(pans[pan]["level"]) - 0.012, pos.z))


func _rim(pans: Array, p: Vector2) -> Dictionary:
	## One point of a terrace: which pan it is in (-1 outside), how high, what tone.
	var nz: FastNoiseLite = rock.nz
	var q := p + Vector2(nz.get_noise_2d(p.x * 0.9, p.y * 0.9), nz.get_noise_2d(p.y, p.x)) * 0.28
	q += Vector2(nz.get_noise_2d(p.x * 3.0, p.y * 3.0), nz.get_noise_2d(p.y * 3.0, p.x)) * 0.07
	var near := [9.0, 9.0, 9.0]  # nearest pan, next nearest, nearest that holds water
	var own := -1
	var held := -1
	for k in range(pans.size()):
		var far := q.distance_to(pans[k]["at"])
		if far < near[0]:
			near[1] = near[0]
			near[0] = far
			own = k
		elif far < near[1]:
			near[1] = far
		if pans[k]["held"] and far < near[2]:
			near[2] = far
			held = k
	var ground: float = b.h_at(p.x, p.y)
	var grain := 0.86 + 0.24 * nz.get_noise_2d(p.x * 5.0, p.y * 5.0)
	var out := {"pan": -1, "crust": false, "shallow": 1.0, "tone": Color.BLACK}
	if held < 0:
		out["pos"] = d.w3(p.x, p.y, ground - 0.1)
		return out
	var level: float = pans[held]["level"]
	if own == held:
		var in_by: float = (near[1] - near[0]) * 0.5
		var bed := lerpf(0.022, -0.075, smoothstep(0.015, 0.13, in_by))
		out["pan"] = own
		out["crust"] = true
		out["shallow"] = 1.0 - smoothstep(0.08, 0.6, in_by)
		var tone := CALCITE * lerpf(1.12, 0.6, smoothstep(0.03, 0.16, in_by)) * grain
		tone.a = 0.6
		out["tone"] = tone
		out["pos"] = d.w3(p.x, p.y, level + bed)
		return out
	# The outer face, then a thin crust that runs out over the clay.
	var off: float = (near[2] - near[0]) * 0.5
	var fall := smoothstep(0.0, 0.16, off)
	var spread := smoothstep(0.14, 0.5 + 0.2 * nz.get_noise_2d(p.x * 1.4, p.y * 1.4), off)
	var y := lerpf(level + 0.022, ground + 0.02, fall)
	out["crust"] = off < 0.6
	var tone := CALCITE * lerpf(1.0, 0.62, fall) * grain
	tone.a = 0.5
	out["tone"] = tone
	out["pos"] = d.w3(p.x, p.y, lerpf(y, ground - 0.05, spread))
	return out


# --- paving -------------------------------------------------------------------


func flags(holder: Node) -> void:
	## The hold's laid floor: broad flags in uneven courses, bedded almost level with
	## the clay, cracked under load and robbed in patches.
	var tiles := {}
	rng.seed = 3660
	var laid := 0
	for e: Array in b.z["flags"]:
		var c := Vector2(e[0], e[1])
		var reach := Vector2(e[2], e[3])
		var far := maxf(reach.x, reach.y) + 1.0
		var v := -far
		while v < far:
			var deep := rng.randf_range(0.75, 1.5)
			var u := -far - rng.randf()
			while u < far:
				var wide := lerpf(deep, 1.1, 0.5) * rng.randf_range(0.6, 1.9)
				var mid := Vector2(u + wide * 0.5, v + deep * 0.5).rotated(LAID)
				u += wide
				var p := c + mid
				var patch: float = b.noise.get_noise_2d(p.x * 2.0, p.y * 2.0 + 90.0)
				if (mid / reach).length() > 1.0 + patch or patch < -0.2:
					continue
				if float(b.lerp_field(b.sd_walk, p.x, p.y)) > -0.7 or not d._roofed(p.x, p.y):
					continue
				var tile := Vector2i((p / 20.0).floor())
				if not tiles.has(tile):
					tiles[tile] = d._tool()
				# Two smaller stones often make up the depth of a course.
				var cut := rng.randf_range(0.36, 0.64) if rng.randf() < 0.45 * deep else 1.0
				var side := Vector2(0, deep * 0.5).rotated(LAID)
				_flag(tiles[tile], p - side * (1.0 - cut), Vector2(wide, deep * cut))
				if cut < 1.0:
					_flag(tiles[tile], p + side * cut, Vector2(wide, deep * (1.0 - cut)))
				laid += 1
			v += deep
	for tile: Vector2i in tiles:
		var id := "%d_%d" % [tile.x, tile.y]
		var mi: MeshInstance3D = d._part(
			holder, tiles[tile], rock.rock_mat(), "paving_" + id, "Flags_" + id
		)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("paving: %d flags" % laid)


func _flag(st: SurfaceTool, p: Vector2, size: Vector2) -> void:
	var feet: float = 1.0 - smoothstep(1.2, 2.4, float(d._off_walked(p.x, p.y)))
	feet = maxf(feet, d._worn_spot(p.x, p.y))
	var tone: Color = d.flag_color(rng.randi_range(0, 3))
	tone = tone.lerp(d.flag_color(5), feet) * rng.randf_range(0.86, 1.04)
	var h := size * 0.5 - Vector2.ONE * rng.randf_range(0.015, 0.035)
	var ring := PackedVector2Array(
		[Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]
	)
	for k in range(4):
		ring[k] *= Vector2(rng.randf_range(0.95, 1.0), rng.randf_range(0.93, 1.0))
	if rng.randf() < 0.3:  # a corner gone
		var a := rng.randf_range(0.3, 1.1)
		var at := Vector2(h.x if rng.randf() < 0.5 else -h.x, h.y if rng.randf() < 0.5 else -h.y)
		ring = rock._cut(ring, at * rng.randf_range(0.62, 0.85), -at.rotated(a - 0.7))
	var pieces := [ring]
	if size.x > 1.2 and rng.randf() < 0.4:  # cracked across
		var across := Vector2.RIGHT.rotated(rng.randf_range(-0.5, 0.5))
		var at := Vector2(rng.randf_range(-0.25, 0.25) * size.x, 0.0)
		pieces = [rock._cut(ring, at + across * 0.012, across), rock._cut(ring, at, -across)]
	for piece: PackedVector2Array in pieces:
		if piece.size() > 2:
			_stone(st, p, piece, tone * rng.randf_range(0.95, 1.05), 1.0 - 0.6 * feet)


func _stone(
	st: SurfaceTool, p: Vector2, ring: PackedVector2Array, tone: Color, proud: float
) -> void:
	var up := rng.randf_range(0.012, 0.05) * proud
	var tip := Vector2(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.02, 0.02)) * proud
	var face := tone
	face.a = 0.0
	var rows := [[], [], []]
	var c := Vector2.ZERO
	for v in ring:
		c += v / ring.size()
	for v in ring:
		for q: Array in [[0, 1.0, -0.12, 0.3], [1, 1.0, -0.014, 0.62], [2, 0.035, 0.0, 1.0]]:
			var on := v
			if q[0] == 2:
				on = v.move_toward(c, float(q[1]))
			var at := p + on.rotated(LAID)
			var y := float(b.h_at(at.x, at.y)) + up + on.dot(tip) + float(q[2])
			var shade := face * float(q[3])
			shade.a = 0.0
			rows[q[0]].append([d.w3(at.x, at.y, y), shade, 0.0])
	var hub_at := p + c.rotated(LAID)
	var hub: Vector3 = d.w3(hub_at.x, hub_at.y, float(b.h_at(hub_at.x, hub_at.y)) + up)
	st.set_smooth_group(-1)
	for k in range(ring.size()):
		var j := (k + 1) % ring.size()
		for r in range(2):
			for v: Array in [
				rows[r][k], rows[r + 1][j], rows[r][j], rows[r][k], rows[r + 1][k], rows[r + 1][j]
			]:
				_corner(st, v[0], v[1])
		for v: Array in [rows[2][k], [hub, face], rows[2][j]]:
			_corner(st, v[0], v[1])


func _corner(st: SurfaceTool, at: Vector3, tone: Color) -> void:
	st.set_color(tone)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(at)


# --- fallen rock ----------------------------------------------------------------


func breakdown(holder: Node) -> void:
	## Beds that have come off the far walls and lie broken at their feet, off the
	## floor anyone can stand on.
	var tiles := {}
	rng.seed = 3870
	bk.rng.seed = 3870
	var fallen := 0
	for chain: Array in bk.wall_chains(0.15):
		var wait := 4.0
		for p: Vector2 in chain:
			wait -= bk.WALL_STEP
			if wait > 0.0 or p.y < 186.0:
				continue
			var n: Vector2 = bk.outward(p)
			if bk.wall_top(p, n) < 3.2 or d._near_landmark(p.x, p.y, 0.8):
				continue
			if float(d._off_walked(p.x, p.y)) < 2.6:
				continue
			wait = rng.randf_range(2.0, 9.0)
			var tile := Vector2i((p / 40.0).floor())
			if not tiles.has(tile):
				tiles[tile] = d._tool()
			for k in range(rng.randi_range(2, 6)):
				var side := Vector2(-n.y, n.x) * rng.randf_range(-1.3, 1.3)
				var at := p + side + n * rng.randf_range(-0.05, 0.4)
				var size := Vector3(
					rng.randf_range(0.5, 1.5),
					rng.randf_range(0.16, 0.42),
					rng.randf_range(0.4, 0.9)
				)
				var tip := Basis.from_euler(
					Vector3(rng.randfn() * 0.25, rng.randf() * TAU, rng.randfn() * 0.3)
				)
				var y := float(b.h_at((p - n * 0.4).x, (p - n * 0.4).y)) + size.y * 0.3 + k * 0.1
				var tone := LIMESTONE.lerp(LIMESTONE_DARK, rng.randf() * 0.8)
				bk.hewn(tiles[tile], Transform3D(tip, d.w3(at.x, at.y, y)), size, tone, 0.1)
				fallen += 1
	# Heaps where a wall has come down whole, over a corner too thin to stand.
	for q: Array in b.z["cave"]["scree"]:
		var c := Vector2(q[0], q[1])
		var tile := Vector2i((c / 40.0).floor())
		if not tiles.has(tile):
			tiles[tile] = d._tool()
		var reach := float(q[2])
		var base := float(b.field_at(b.floor_h, c.x, c.y))
		for k in range(int(reach * reach * 30.0)):
			var a := rng.randf() * TAU
			var out := sqrt(rng.randf()) * reach
			var at := c + Vector2(cos(a), sin(a)) * out
			if float(b.lerp_field(b.sd_walk, at.x, at.y)) < -0.1:
				continue  # not on the floor
			var up := float(q[3]) * (1.0 - pow(out / reach, 1.5)) * rng.randf_range(0.55, 1.0)
			var size := Vector3(0.95, 0.42, 0.65) * rng.randf_range(0.3, 1.0)
			var tip := Basis.from_euler(
				Vector3(rng.randfn() * 0.2, rng.randf() * TAU, rng.randfn() * 0.2)
			)
			var tone := LIMESTONE.lerp(LIMESTONE_DARK, rng.randf() * 0.8)
			bk.hewn(
				tiles[tile], Transform3D(tip, d.w3(at.x, at.y, base + up + 0.05)), size, tone, 0.1
			)
			fallen += 1
	for tile: Vector2i in tiles:
		var id := "%d_%d" % [tile.x, tile.y]
		d._part(holder, tiles[tile], rock.rock_mat(), "fallen_beds_" + id, "FallenBeds_" + id)
	print("breakdown: %d beds" % fallen)


# --- the boat and the waypoint ----------------------------------------------------


func dugout(st: SurfaceTool) -> void:
	## A boat hollowed out of one oak, 4.2 m: a round hull, a square stern with its
	## board let in, a blunt raised bow, and the marks of the adze inside.
	rng.seed = 3880
	var rings := []
	var many := 22
	for i in range(many + 1):
		var t := float(i) / many
		var u := lerpf(-2.1, 2.1, t)
		var bow := smoothstep(0.66, 1.0, t)
		var half := 0.4 * sqrt(1.0 - 0.93 * bow * bow) * lerpf(0.86, 1.0, smoothstep(0.0, 0.3, t))
		var keel := 0.2 * pow(bow, 2.0)
		var rail := 0.56 + 0.13 * bow + 0.03 * sin(t * 9.0)
		var solid := maxf(smoothstep(0.86, 0.97, t), 1.0 - smoothstep(0.02, 0.05, t))
		var ring := []
		for k in range(11):  # the outside, rail to rail
			var a := PI * k / 10.0
			var y := lerpf(rail, keel, pow(sin(a), 0.7))
			var tone := OAK.lerp(DARK_OAK, 0.35 + 0.5 * sin(a)) * rng.randf_range(0.88, 1.1)
			ring.append([Vector3(u, y, -cos(a) * half), tone])
		for k in range(9):  # and back through the hollow
			var a := PI * (1.0 - k / 8.0)
			var deep := lerpf(rail - 0.01, keel + 0.1, pow(sin(a), 0.6) * (1.0 - solid))
			var tone := OAK.lerp(DARK_OAK, 0.25 + 0.6 * sin(a)) * rng.randf_range(0.8, 1.2)
			ring.append([Vector3(u, deep, -cos(a) * maxf(half - 0.055, 0.01)), tone])
		ring.append(ring[0])
		rings.append(ring)
	for i in range(many):
		_wrap(st, rings[i], rings[i + 1])
	for end: Array in [rings[0], rings[many]]:
		var c := Vector3.ZERO
		for k in range(11):
			c += (end[k][0] as Vector3) / 11.0
		var flip: bool = end == rings[0]
		for k in range(10):
			for v: Array in (
				[end[k], [c, DARK_OAK], end[k + 1]] if flip else [end[k + 1], [c, DARK_OAK], end[k]]
			):
				st.set_color(v[1])
				st.add_vertex(v[0])
	# Two thwarts and the paddle laid across them.
	for u: float in [-1.05, 0.55]:
		d._box(st, Transform3D(Basis(), Vector3(u, 0.5, 0)), Vector3(0.17, 0.045, 0.74), OAK)
	var laid := Transform3D(Basis(Vector3.UP, 0.12), Vector3(-0.2, 0.56, 0.12))
	d._box(st, laid, Vector3(1.9, 0.035, 0.04), OAK * 1.35)
	d._box(
		st, laid * Transform3D(Basis(), Vector3(1.1, 0, 0)), Vector3(0.5, 0.02, 0.17), OAK * 1.35
	)


func _wrap(st: SurfaceTool, a: Array, c: Array) -> void:
	st.set_smooth_group(-1)
	for k in range(a.size() - 1):
		for v: Array in [a[k], c[k + 1], c[k], a[k], a[k + 1], c[k + 1]]:
			st.set_color(v[1])
			st.add_vertex(v[0])


func waypoint_mesh() -> Mesh:
	## A slab of the cave's own rock stood on end under the open sky, with a cup cut
	## for the ember, ogham down one edge and drip-stone run over its shoulder.
	## PLACEHOLDER (issue #125) until World & Levels has one shared waypoint scene.
	var st: SurfaceTool = d._tool()
	bk.rng.seed = 3890
	rng.seed = 3890
	var pale := Color(0.5, 0.48, 0.43, 0.0)
	var part := func(at: Vector3, size: Vector3, tone: Color, tip := 0.0) -> void:
		bk.hewn(st, Transform3D(Basis(Vector3(0, 0, 1), tip), at), size, tone, 0.05)
	part.call(Vector3(0, 0.45, 0.05), Vector3(0.95, 1.7, 0.5), pale)
	part.call(Vector3(-0.32, 1.6, 0.05), Vector3(0.32, 0.8, 0.48), pale)
	part.call(Vector3(0.33, 1.58, 0.05), Vector3(0.3, 0.8, 0.46), pale)
	part.call(Vector3(0, 1.6, -0.12), Vector3(0.5, 0.8, 0.14), pale * Color(0.3, 0.27, 0.25))
	part.call(Vector3(0.02, 2.12, 0.04), Vector3(0.98, 0.42, 0.5), pale, 0.09)
	var y := 1.12
	for group: int in [3, 1, 4, 2]:
		for k in range(group):
			d._box(
				st,
				Transform3D(Basis(), Vector3(0.36, y, 0.3)),
				Vector3(0.24, 0.026, 0.03),
				Color(0.09, 0.085, 0.08, 0.0)
			)
			y -= 0.075
		y -= 0.09
	# A ring of slabs trodden down round it, some sunk, one lost.
	for k in range(10):
		if k == 3:
			continue
		var a := TAU * (k + rng.randf_range(-0.15, 0.15)) / 10.0
		var out := rng.randf_range(1.75, 2.1)
		var xf := Transform3D(
			Basis.from_euler(Vector3(rng.randfn() * 0.06, -a, rng.randfn() * 0.06)),
			Vector3(cos(a) * out, rng.randf_range(-0.03, 0.05), sin(a) * out)
		)
		var size := Vector3(rng.randf_range(0.5, 0.75), 0.24, rng.randf_range(0.7, 1.05))
		bk.hewn(st, xf, size, pale * rng.randf_range(0.8, 1.05), 0.1)
	return b.call("_finish", st, rock.rock_mat(), "mesh_waypoint_stone")
