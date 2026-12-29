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

var d: Object  ## the dresser
var b: Object
var rng := RandomNumberGenerator.new()
var _chunks := {}


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b
	rng.seed = 8100


func build(holder: Node) -> void:
	var node: Node = b.add(holder, Node3D.new(), "FloorEdges")
	var many := 0
	for chain: Array in d.bk.wall_chains(0.15):
		for row in range(ROWS.size()):
			many += _row(chain, row)
	for key: Vector2i in _chunks:
		var id := "%d_%d" % [key.x, key.y]
		var mi: MeshInstance3D = d._part(
			node, _chunks[key], d.wall_mat(), "floor_edge_" + id, "Edge_" + id
		)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("mine edge: %d stones" % many)


func _cut_away(p: Vector2) -> bool:
	var n: Vector2 = d.bk.outward(p)
	var far := p + n * 1.6
	return (
		(float(d.bk.wall_top(p, n)) < CUT_BELOW or n.dot(TO_CAMERA) > 0.25)
		and float(b.lerp_field(b.sd_pool, p.x, p.y)) > 1.6
		and float(b.lerp_field(b.sd_walk, far.x, far.y)) > 0.9
	)


func _row(chain: Array, row: int) -> int:
	## One row of stones along the stretches of an outline that are cut away.
	var step: float = (chain[1] as Vector2).distance_to(chain[0])
	var long := (chain.size() - 1) * step
	var at := rng.randf() * 0.5
	var made := 0
	while at < long - 0.4:
		var i := clampi(int(at / step), 0, chain.size() - 2)
		var p: Vector2 = (chain[i] as Vector2).lerp(chain[i + 1], fposmod(at / step, 1.0))
		var square := float(b.field_at(b.floor_h, p.x, p.y)) < EMPIRE
		var w := rng.randf_range(0.8, 1.35) if square else rng.randf_range(0.45, 1.25)
		at += w + 0.02
		# A stone missing now and then lets the dark in.
		var gone := rng.randf() < (0.08 if square else 0.05)
		if gone or not _cut_away(p):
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
	var deep := float(rule[1]) * rng.randf_range(0.85, 1.2)
	var tone := GRANITE.lerp(GRANITE_DARK, rng.randf())
	tone = tone.lerp(GRANITE_WARM, rng.randf() * 0.7) * rng.randf_range(0.8, 1.2)
	var key := Vector2i(int(p.x) / d.CHUNK, int(p.y) / d.CHUNK)
	if not _chunks.has(key):
		_chunks[key] = d._tool()
	_block(
		_chunks[key],
		Transform3D(Basis(along, Vector3.UP, out), d.w3(c.x, c.y, top)),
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
	var crown := []
	var lip := []
	var root := []
	for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		var x: float = q[0] * size.x * 0.5 + rng.randf_range(-swing, swing) * 0.3
		var z: float = q[1] * size.z * 0.5 + rng.randf_range(-swing, swing) * 0.5
		var y := rng.randf_range(-swing, swing) * 0.32
		crown.append(Vector3(x - q[0] * worn, y, z - q[1] * worn))
		lip.append(Vector3(x, y - worn * 0.8, z))
		root.append(Vector3(x, -size.y, z + (0.3 if q[1] > 0 else 0.0)))
	st.set_smooth_group(-1)
	var squared := 1.0 if look[3] else 0.0
	_poly(st, xf, crown, [tone * left, tone * left, tone * left * 0.6, tone * left * 0.6], squared)
	for k in range(4):
		var j := (k + 1) % 4
		var edge := tone * left * 1.25
		_poly(st, xf, [crown[k], crown[j], lip[j], lip[k]], [edge, edge, edge, edge], squared)
		var side := tone * left * (0.6 if k == 0 else 0.5)
		var dark: Color = d.ROOF_BLACK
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
