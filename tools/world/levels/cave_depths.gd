extends RefCounted
## What lies past the near edge of a cave's floor (World & Levels tool, not shipped;
## used by dress_mine.gd and dress_barrow.gd). The camera looks in where the rock has
## been taken away, and there the picture used to go flat black over up to half the
## screen. Now the rock steps down from the floor's edge in broken ledges, losing the
## light as it goes, with thin air drifting over the drop, and here and there a lamp
## burns far below ("deep_lamp" landmarks).
##
## The camera never tilts, so a stone standing on the black hilltop looks just like the
## brink of a ledge further down: its top, then its face, then the dark under it. So
## nothing is dug out, and the floor, its walls and the walking map stay as they were.
## No stone may stand in front of a floor (`_covers_floor`). Original work.

const GRAIN_TABLE := preload("res://tools/world/levels/grain_table.gd")
const CHUNK := 20
## Plan direction from the floor to the camera.
const TO_CAMERA := Vector2(0.7071, -0.7071)
## Metres of height that climb the picture as far as one metre of ground does.
const VIEW_SLOPE := 0.7071

## Each ledge: metres off the floor where it breaks off, how much light is left, and how
## tall its stones stand (the first lies low, so the floor's own edge stays the edge).
const LEDGES := [[3.5, 0.34, 0.5], [6.9, 0.3, 1.1], [10.4, 0.24, 1.3], [14.4, 0.14, 1.3]]
## How far a ledge's line wanders in and out (m).
const WANDER := 1.2
## The stones of one ledge from its brink back toward the floor: metres back, height
## over the black (m), share of the ledge's light.
const ROWS := [[0.0, 0.95, 1.0], [0.9, 0.66, 0.78], [1.7, 0.36, 0.55]]
## No stone lies nearer to a floor than this (m): its own edge stones lie there.
const NEAREST := 2.6
## A ledge that runs up and down the screen shows no faces, only loose tops. Where the
## floor's edge faces the camera less squarely than this, the ledges cross the screen
## instead, one every so many metres, and this tall.
const FACES := 0.35
const CROSS := 3.7
## But only where the nearest floor lies up the picture: on its other side the dark is
## the top of its own wall, and nothing drops there.
const DOWN := 0.0
const CROSS_TALL := 1.15
## Their share of the light, and how much of them has fallen away in long gaps.
const CROSS_LIGHT := 0.8
const FALLEN := -0.28
## How near its sides a stone needs another on its line (m).
const BESIDE := 0.6
## How far up the picture a stone is checked for floor behind it (m of plan).
const LOOKS := 7.0

## Metres off the floor where the drifting air starts and where the last of it is gone.
const FROM := 2.5
const TO := 17.0
## A drop hangs under a floor that lies up the picture: looked for along these turns
## from straight up the screen (degrees).
const FAN := [0.0, -20.0, 20.0, -40.0, 40.0, -60.0, 60.0]
## Passes that even out the distances so found.
const EVEN := 6
## Metres kept from a floor on the far side, where the black is the top of its wall.
const WALL := Vector2(3.5, 5.0)
## The least share of a drop a stone needs.
const SURE := 0.5
## How wide the shelf of rock is that a lamp far below stands on, its height over the
## black, and how small it looks from up here.
const LAMP_SHELF := 1.6
const LAMP_UP := 0.8
const LAMP_SIZE := 0.5
const STAKE := Color(0.24, 0.18, 0.12)

var d: Object  ## the dresser
var b: Object
var look: Dictionary  ## {"tones": [Color, ...], "mat": Material, "beds": slabs in a stone, "long"}
var top_at: Callable  ## height of whatever black sheet lies over a plan point
var rng := RandomNumberGenerator.new()
var _lamps := PackedVector2Array()
var _off := PackedFloat32Array()
var _drop := PackedFloat32Array()
var _dark := PackedVector2Array()  ## where a stone may lie, by half metre


func _init(dresser: Object, how: Dictionary, black_top: Callable) -> void:
	d = dresser
	b = dresser.b
	look = how
	top_at = black_top
	rng.seed = 9300


func build(holder: Node) -> void:
	_find_drops()
	var node: Node = b.add(holder, Node3D.new(), "Depths")
	_build_ledges(node)
	_build_air(node)


func _find_drops() -> void:
	## Per cell: metres to the floor whose drop this is, and 0 to 1 how sure a drop.
	_off.resize(b.sd_walk.size())
	_off.fill(99.0)
	_drop.resize(b.sd_walk.size())
	var ways: Array = FAN.map(
		func(turn: float) -> Vector2: return (-TO_CAMERA).rotated(deg_to_rad(turn))
	)
	for y in range(b.by0 + 1, b.by1):
		for x in range(b.bx0 + 1, b.bx1):
			var i: int = b.idx(x, y)
			var near: float = b.sd_walk[i]
			if near < 1.0 or near > TO or float(b.rock_over(x, y)) < 0.9:
				continue
			for way: Vector2 in ways:
				var far := near
				while far < minf(TO, _off[i]):
					var left := float(b.field_at(b.sd_walk, x + way.x * far, y + way.y * far))
					if left < 0.3:
						_off[i] = far
						break
					far += maxf(left, 0.5)
			if _off[i] > TO:
				continue
			# Near another floor, it is the top of that one's wall.
			var mine := 1.0 - smoothstep(1.3, 1.9, _off[i] / near)
			_drop[i] = maxf(mine, smoothstep(WALL.x, WALL.y, near))
			_drop[i] *= smoothstep(0.5, 2.5, float(b.sd_pool[i]))
	# The turns of the fan leave seams, and a ledge would break at each of them.
	var w: int = b.bx1 - b.bx0 + 1
	for k in range(EVEN):
		var was := _off.duplicate()
		for i in range(w + 1, _off.size() - w - 1):
			if was[i] > TO:
				continue
			var sum := 0.0
			var many := 0
			for j: int in [i, i - 1, i + 1, i - w, i + w]:
				if was[j] <= TO:
					sum += was[j]
					many += 1
			_off[i] = sum / many


# --- ledges -------------------------------------------------------------------


func _build_ledges(node: Node) -> void:
	for y in range(b.by0 * 2 + 4, b.by1 * 2 - 4):
		for x in range(b.bx0 * 2 + 4, b.bx1 * 2 - 4):
			var p := Vector2(x, y) * 0.5
			if _drop[b.idx(roundi(p.x), roundi(p.y))] < SURE:
				continue
			if float(b.lerp_field(b.sd_walk, p.x, p.y)) > NEAREST:
				_dark.append(p)
	var lamps: Array = b.z["landmarks"].filter(
		func(lm: Dictionary) -> bool: return lm["kind"] == "deep_lamp"
	)
	for lm: Dictionary in lamps:
		_lamps.append(Vector2(lm["pos"][0], lm["pos"][1]))
	var chunks := {}
	var many := 0
	for ledge: Array in LEDGES:
		for row: Array in ROWS:
			many += _row(chunks, ledge, row)
	for row: Array in ROWS:
		many += _cross_row(chunks, row)
	for key: Vector2i in chunks:
		var id := "%d_%d" % [key.x, key.y]
		var part: MeshInstance3D = d._part(
			node, chunks[key], look["mat"], "depths_" + id, "Ledge_" + id
		)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lm: Dictionary in lamps:
		_deep_lamp(node, lm)
	print("depths: %d stones in %d pieces" % [many, chunks.size()])


func _off_line(p: Vector2, line: float) -> float:
	## Metres from a plan point to a ledge's own wandering line, plus outward.
	var sway: float = b.noise.get_noise_2d(p.x * 2.2 + line * 40.0, p.y * 2.2)
	sway += 0.5 * b.noise2.get_noise_2d(p.x * 3.0, p.y * 3.0 + line * 40.0)
	return float(b.lerp_field(_off, p.x, p.y)) - line - sway * WANDER


func _row(chunks: Dictionary, ledge: Array, row: Array) -> int:
	## Stones side by side along one line. Every half metre of ground near it is asked in
	## turn, and takes a stone if it clears the ones already laid.
	var line := float(ledge[0]) - float(row[0])
	var laid := _round_lamps()
	var stones := []
	for p in _dark:
		if absf(float(b.lerp_field(_off, p.x, p.y)) - line) > WANDER * 1.2:
			continue
		if absf(_off_line(p, line)) > 0.3 or not _faces_us(p):
			continue
		var wide := _next_wide()
		if not _has_room(laid, p, wide):
			continue
		if rng.randf() < 0.06:
			continue  # fallen away
		# A stone lies along its own ledge, or the row falls apart into loose blocks.
		var n := Vector2(
			_off_line(p + Vector2(0.8, 0), line) - _off_line(p - Vector2(0.8, 0), line),
			_off_line(p + Vector2(0, 0.8), line) - _off_line(p - Vector2(0, 0.8), line)
		)
		_cut(stones, p, n, wide, [line, ledge[1], ledge[2]], row)
	return _set_down(chunks, stones)


func _cross_row(chunks: Dictionary, row: Array) -> int:
	## The same stones in lines straight across the screen, beside a floor whose edge
	## runs up it.
	var laid := _round_lamps()
	var stones := []
	for p in _dark:
		if _faces_us(p) or float(d.bk.outward(p).dot(TO_CAMERA)) < DOWN:
			continue
		var sway: float = b.noise.get_noise_2d(p.x * 2.2, p.y * 2.2 + 90.0) * WANDER * 2.4
		var down := p.dot(TO_CAMERA) + sway + float(row[0])
		if absf(down - roundf(down / CROSS) * CROSS) > 0.3:
			continue
		var off := float(b.lerp_field(_off, p.x, p.y))
		if off > float(LEDGES[-1][0]) + sway:
			continue
		if b.noise2.get_noise_2d(p.x * 2.6 + 50.0, p.y * 2.6) < FALLEN:
			continue
		var wide := _next_wide()
		if not _has_room(laid, p, wide):
			continue
		if rng.randf() < 0.06:
			continue
		var left := remap(off, LEDGES[0][0], LEDGES[-1][0], LEDGES[0][1], LEDGES[-1][1])
		left *= CROSS_LIGHT
		_cut(stones, p, TO_CAMERA, wide, [0.0, left, CROSS_TALL], row)
	return _set_down(chunks, stones)


func _cut(stones: Array, p: Vector2, way: Vector2, wide: float, ledge: Array, row: Array) -> void:
	## Shapes one stone whose ledge drops away along `way`, unless it would hide a floor.
	var tall := float(row[1]) * float(ledge[2]) * rng.randf_range(0.6, 1.35)
	var deep := rng.randf_range(0.9, 1.3)
	var n := (way.normalized() + TO_CAMERA * 0.35).normalized()
	var ground: float = top_at.call(p)
	var side := Vector2(-n.y, n.x) * wide * 0.55
	for q: Vector2 in [p, p + side, p - side]:
		if _covers_floor(q - n * deep * 0.5, ground + tall + 0.1):
			return
	var left := float(ledge[1]) * float(row[2])
	stones.append(
		{"p": p, "n": n, "wide": wide, "tall": tall, "deep": deep, "ground": ground, "left": left}
	)


func _set_down(chunks: Dictionary, stones: Array) -> int:
	## Sets the stones of one line, but for those in no run of three or more: one or two
	## alone in the dark hang in the air.
	var beside := []
	for i in range(stones.size()):
		beside.append([])
		for j in range(stones.size()):
			var gap := (stones[i]["p"] as Vector2).distance_to(stones[j]["p"])
			if i != j and gap < (stones[i]["wide"] + stones[j]["wide"]) * 0.5 + BESIDE:
				beside[i].append(j)
	var made := 0
	for i in range(stones.size()):
		var most: int = beside[i].size()
		for j: int in beside[i]:
			most = maxi(most, beside[j].size())
		if most >= 2:
			_stone(chunks, stones[i])
			made += 1
	return made


func _faces_us(p: Vector2) -> bool:
	var out := Vector2(
		b.lerp_field(_off, p.x + 1.5, p.y) - b.lerp_field(_off, p.x - 1.5, p.y),
		b.lerp_field(_off, p.x, p.y + 1.5) - b.lerp_field(_off, p.x, p.y - 1.5)
	)
	return out.normalized().dot(TO_CAMERA) > FACES


func _next_wide() -> float:
	var wide := rng.randf_range(0.5, 1.0)
	if rng.randf() < 0.4:
		wide = rng.randf_range(1.1, 2.0)
	return wide * float(look["long"])


func _round_lamps() -> Dictionary:
	## Stones laid so far, by 2 m square: none yet, but the lamps' shelves take room.
	var laid := {}
	for p in _lamps:
		laid[Vector2i((p / 2.0).floor())] = [[p, LAMP_SHELF * 1.2]]
	return laid


func _has_room(laid: Dictionary, p: Vector2, wide: float) -> bool:
	## Whether a stone clears the others; if so, it is laid.
	var at := Vector2i((p / 2.0).floor())
	for j in range(-1, 2):
		for i in range(-1, 2):
			for q: Array in laid.get(at + Vector2i(i, j), []):
				if p.distance_to(q[0]) < (wide + float(q[1])) * 0.42:
					return false
	laid[at] = laid.get(at, []) + [[p, wide]]
	return true


func _covers_floor(p: Vector2, top: float) -> bool:
	## Whether a stone with its top at this height would stand before any floor.
	var back := 0.5
	while back < LOOKS:
		var q := p - TO_CAMERA * back
		if float(b.lerp_field(b.sd_walk, q.x, q.y)) < 1.2:
			if top > float(b.h_at(q.x, q.y)) + VIEW_SLOPE * back:
				return true
		back += 0.5
	return false


func _stone(chunks: Dictionary, one: Dictionary) -> void:
	var p: Vector2 = one["p"]
	var n: Vector2 = one["n"]
	var tall: float = one["tall"]
	var turn := rng.randf_range(-0.16, 0.16)
	var along := Vector3(-n.y, 0, -n.x).rotated(Vector3.UP, turn)
	var out := Vector3(n.x, 0, -n.y).rotated(Vector3.UP, turn)
	var key := Vector2i(p / float(CHUNK))
	if not chunks.has(key):
		chunks[key] = d._tool()
	var tones: Array = look["tones"]
	var tone: Color = (tones[0] as Color).lerp(tones[1], rng.randf())
	tone = tone.lerp(tones[2], rng.randf() * 0.6) * rng.randf_range(0.75, 1.25)
	var beds: int = look["beds"]
	for k in range(beds):
		# The beds of one stone: each is set back or out a little from the one over it.
		var top: float = one["ground"] + tall * (1.0 - float(k) / beds)
		var tip := (
			Basis(along, rng.randf_range(0.0, 0.1)) * Basis(out, rng.randf_range(-0.07, 0.07))
		)
		if beds > 1:
			tip = Basis(along, 0.04)
		var slip := n * (rng.randf_range(-0.1, 0.16) if k > 0 else 0.0)
		_block(
			chunks[key],
			Transform3D(tip * Basis(along, Vector3.UP, out), d.w3(p.x + slip.x, p.y + slip.y, top)),
			Vector3(
				float(one["wide"]) * 1.08,
				tall / beds + (0.5 if k == beds - 1 else 0.06),
				one["deep"]
			),
			tone * rng.randf_range(0.88, 1.12),
			float(one["left"]) * (1.0 - 0.28 * k),
			1.0 if k == beds - 1 else 0.45
		)


func _block(
	st: SurfaceTool, xf: Transform3D, size: Vector3, tone: Color, left: float, fades: float
) -> void:
	## One broken stone with its top at y = 0. Local +z faces the camera: that face is
	## darker than the top and goes to black by `fades` at its foot.
	var worn := rng.randf_range(0.05, 0.1)
	var crown := []
	var lip := []
	var root := []
	# Broken stone is no box: each corner has gone its own way.
	for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		var x := (
			float(q[0]) * size.x * rng.randf_range(0.42, 0.55)
			+ rng.randf_range(-0.12, 0.12) * size.x
		)
		var z := float(q[1]) * size.z * 0.5 + rng.randf_range(-0.16, 0.16)
		var y := rng.randf_range(-0.05, 0.05)
		crown.append(Vector3(x - float(q[0]) * worn, y, z - float(q[1]) * worn))
		lip.append(Vector3(x, y - worn * 0.9, z))
		root.append(Vector3(x, -size.y, z))
	var top := tone * left
	_poly(st, xf, crown, [top * 0.7, top * 0.7, top, top])
	for k in range(4):
		var j := (k + 1) % 4
		var edge := top * 1.25
		_poly(st, xf, [crown[k], crown[j], lip[j], lip[k]], [edge, edge, edge, edge])
		var side := top * 0.62
		var foot := side.lerp(d.ROOF_BLACK, fades)
		_poly(st, xf, [lip[k], lip[j], root[j], root[k]], [side, side, foot, foot])


func _poly(st: SurfaceTool, xf: Transform3D, pts: Array, tones: Array) -> void:
	var mid: Vector3 = (pts[0] + pts[1] + pts[2] + pts[3]) * 0.25
	var up: Vector3 = ((pts[2] as Vector3) - pts[0]).cross((pts[1] as Vector3) - pts[0])
	var turned := up.dot(mid - Vector3(0, -0.3, 0)) < 0.0
	if xf.basis.determinant() < 0.0:
		turned = not turned
	st.set_smooth_group(-1)
	for i: int in [0, 2, 1, 0, 3, 2] if turned else [0, 1, 2, 0, 2, 3]:
		var col: Color = tones[i]
		col.a = 0.0
		st.set_color(col)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(xf * (pts[i] as Vector3))


func _deep_lamp(node: Node, lm: Dictionary) -> void:
	## A caged light on a stake, far down where no road of ours goes. Its lamp is one of
	## the layout's "lights", like any other.
	var p := Vector2(lm["pos"][0], lm["pos"][1])
	var ground: float = top_at.call(p)
	# The kit's dice go back as they were, or all that is built later would change.
	var dice := [d.bk.rng.seed, d.bk.rng.state]
	d.bk.rng.seed = hash(lm["id"])
	rng.seed = hash(lm["id"])
	var shelf: SurfaceTool = d._tool()
	var tones: Array = look["tones"]
	var side := Vector3(0.7071, 0, -0.7071)
	var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP)).rotated(Vector3.UP, 0.25)
	for k in range(3):
		var at: Vector3 = d.w3(p.x, p.y, ground + LAMP_UP - 0.24 * k)
		at += turn * Vector3(rng.randf_range(-0.4, 0.4) * k, 0, 0.3 * k)
		var wide := LAMP_SHELF * rng.randf_range(0.7, 1.0)
		_block(shelf, Transform3D(turn, at), Vector3(wide, 0.4, 1.2), tones[k], 0.3, 0.9)
	var root: Node = b.add(node, Node3D.new(), "LM_%s" % lm["id"])
	d._part(root, shelf, look["mat"], "%s_shelf" % lm["id"], "Shelf")
	var post := Node3D.new()
	post.transform = Transform3D(
		Basis(Vector3.UP, rng.randf_range(0.6, 1.0)).scaled(Vector3.ONE * LAMP_SIZE),
		d.w3(p.x, p.y, ground + LAMP_UP)
	)
	b.add(root, post, "Post")
	var wood: SurfaceTool = d._tool()
	b.call(
		"_tube", wood, [Vector3.DOWN * 0.3, Vector3(0.08, 2.3, 0)], [0.08, 0.06], STAKE, STAKE, 6
	)
	var arm := Vector3(0.7, 2.26, 0)
	b.call("_tube", wood, [Vector3(0, 2.1, 0), arm], [0.05, 0.04], STAKE, STAKE, 5)
	d._part(post, wood, d._wood(), "%s_stake" % lm["id"], "Stake")
	var iron: SurfaceTool = d._tool()
	var glow: SurfaceTool = d._tool()
	d.bk.cage(iron, glow, arm - Vector3(0.05, 0.1, 0), 1.25, Basis())
	d.bk.rng.seed = dice[0]
	d.bk.rng.state = dice[1]
	d._part(post, iron, d._metal(), "%s_cage" % lm["id"], "Cage")
	d._part(post, glow, d._ember_mat(), "%s_flame" % lm["id"], "Flame")
	for part in root.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- air ----------------------------------------------------------------------


func _build_air(node: Node) -> void:
	## Thin dust hanging over the drop, drawn as light added to the dark.
	var chunks := {}
	for y in range(b.by0 + 2, b.by1 - 2):
		for x in range(b.bx0 + 2, b.bx1 - 2):
			var quad := [
				Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)
			]
			if not quad.any(_shows):
				continue
			var key := Vector2i(Vector2(x, y) / (CHUNK * 2.0))
			if not chunks.has(key):
				chunks[key] = SurfaceTool.new()
				(chunks[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			for k: int in [0, 2, 1, 0, 3, 2]:
				_corner(chunks[key], quad[k])
	for key: Vector2i in chunks:
		var id := "%d_%d" % [key.x, key.y]
		var part: MeshInstance3D = d._part(
			node, chunks[key], _air_mat(), "depths_air_" + id, "Air_" + id
		)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _shows(q: Vector2i) -> bool:
	var i: int = b.idx(q.x, q.y)
	return _drop[i] > 0.02 and _off[i] > FROM and _off[i] < TO


func _corner(st: SurfaceTool, q: Vector2i) -> void:
	var i: int = b.idx(q.x, q.y)
	st.set_uv(Vector2(minf(_off[i], TO), _drop[i]))
	st.add_vertex(d.w3(q.x, q.y, float(top_at.call(Vector2(q))) + 0.05))


func _air_mat() -> Material:
	if not b.mats.has("cave_depths"):
		var m := ShaderMaterial.new()
		m.resource_name = "cave_depths"
		m.shader = load("res://assets/shaders/world/cave_depths.gdshader") as Shader
		m.set_shader_parameter("grain", GRAIN_TABLE.texture(b))
		b.mats["cave_depths"] = m
	return b.mats["cave_depths"]
