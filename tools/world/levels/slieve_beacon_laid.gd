extends RefCounted
## One piece of the court's works on the Gap while it is being made (World & Levels tool,
## not shipped), used by slieve_beacon.gd: stones laid one at a time (drystone.gd), split
## wood, iron and hung cloth, each in its own mesh. The stones draw only the sides the
## camera sees and cast no shadow: the dark heart behind them does that. Original work.

const SPLIT := preload("res://tools/world/levels/split_stone.gd")
const DRY := preload("res://tools/world/levels/drystone.gd")
const SHORE := preload("res://tools/world/levels/shore_kit.gd")
## The way to the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)
const DARK := Color(0.045, 0.04, 0.04)

var b: Object  ## the zone builder (build_zone.gd)
var d: RefCounted  ## the dresser (dress_slieve.gd)
var rng := RandomNumberGenerator.new()
var xf: Transform3D  ## where the piece stands
var eye: Vector3  ## the way to the camera, in the piece's own axes
var heart: SurfaceTool  ## rough rock that casts the shadow
var stones: SurfaceTool
var wood: SurfaceTool
var iron: SurfaceTool
var cloth: SurfaceTool
var _used := {}


func _init(builder: Object, dresser: RefCounted, id: String, at: Transform3D) -> void:
	b = builder
	d = dresser
	rng.seed = hash(id)
	xf = at
	eye = xf.basis.inverse() * TO_CAMERA
	heart = _begin()
	stones = _begin()
	wood = _begin()
	iron = _begin()
	cloth = _begin()


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Height of the ground at the piece's own (x, z), in the piece's own axes.
func ground(x: float, z: float) -> float:
	var p := xf * Vector3(x, 0, z)
	return float(b.h_at(p.x, -p.z)) - xf.origin.y


## Saves what was made and stands it in the zone.
func finish(holder: Node, id: String, shape: Shape3D = null, shape_at := Transform3D()) -> Node3D:
	var mesh: Mesh = d.call("_keep", heart, d.sk.rock_mat(), "mesh_%s" % id)
	var node: Node3D = b.call("_prop_body", holder, "LM_%s" % id, mesh, xf, shape, shape_at)
	var rest := {
		"Stones": [stones, d.sk.rock_mat()],
		"Wood": [wood, d.call("_wood")],
		"Iron": [iron, d.call("_metal")],
		"Cloth": [cloth, d.call("_cloth")]
	}
	for part: String in rest:
		if _used.has(part):
			extra(node, part, id, rest[part][0], rest[part][1], part in ["Wood", "Cloth"])
	return node


func extra(
	node: Node3D, part: String, id: String, st: SurfaceTool, m: Material, shade: bool
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = d.call("_keep", st, m, "mesh_%s_%s" % [id, part.to_lower()])
	if not shade:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(node, mi, part)


# --- stone --------------------------------------------------------------------


## One stone cut by `planes`. `snow` is how much of it may lie on the stone, 0 to 1.
func laid(at: Transform3D, planes: Array[Plane], col: Color, snow := 0.0) -> void:
	var skin := func(_p: Vector3, n: Vector3, _i: int) -> Color:
		var lit := col * lerpf(0.66, 1.14, smoothstep(-0.4, 0.9, n.y))
		lit.a = 1.0 - snow
		return lit
	SPLIT.draw(stones, at, planes, skin, 0.0, 0.22, eye)
	_used["Stones"] = true


## A single rough block of half sizes `half`.
func block(at: Transform3D, half: Vector3, col: Color, snow := 0.0, bite := 0.3) -> void:
	laid(at, SPLIT.block(half, rng, 0.07, 4, bite), col, snow)


## Lays a face of stones `size.x` long. `o`: "top" (x -> metres), "place" (the stone's
## middle, as Vector2(along, up), -> Transform3D), "tone" (the same -> Color, its alpha
## the snow), "big" (how much larger than a field wall's stones they are), "deep",
## "holes" as in drystone.gd, "plain" (the middle -> true for a stone with no corners off).
func lay_face(long: float, o: Dictionary) -> void:
	var s: float = o.get("big", 1.5)
	var top: Callable = o["top"]
	var holes := []
	for h: Array in o.get("holes", []):
		holes.append(h.map(func(v: float) -> float: return v / s))
	var line := func(x: float) -> float: return float(top.call(x * s)) / s
	var plain: Callable = o.get("plain", func(_m: Vector2) -> bool: return false)
	for q: Array in DRY.lay(long / s, line, rng, 0.62, holes, 0.95, 0.1):
		var mid := DRY.heart(q) * s
		var at: Transform3D = (o["place"] as Callable).call(mid)
		var tone: Color = (o["tone"] as Callable).call(mid)
		var planes := DRY.planes(q, float(o["deep"]) / s, rng, 0.85)
		if plain.call(mid):
			planes = planes.slice(0, 6)
		laid(at.scaled_local(Vector3.ONE * s), planes, tone, tone.a)


## The colour of a walling stone, `up` the wall 0 to 1: damp and dark at the foot.
func tone(up: float) -> Color:
	var col: Color = d.TOR.lerp(d.TOR_DARK, rng.randf() * 0.62) * rng.randf_range(0.9, 1.14)
	if rng.randf() < 0.14:
		col *= Color(1.1, 0.97, 0.86)
	col *= lerpf(0.72, 1.08, smoothstep(0.0, 0.4, up))
	col.a = 0.0
	return col


# --- plain solids -------------------------------------------------------------


func tri(st: SurfaceTool, p: PackedVector3Array, n: Vector3, col: Color) -> void:
	# Godot's front faces wind clockwise as seen from the front.
	var back := (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0
	for k: int in [0, 2, 1] if back else [0, 1, 2]:
		st.set_normal(n)
		st.set_color(col)
		st.add_vertex(p[k])


func quad(st: SurfaceTool, p: PackedVector3Array, n: Vector3, col: Color) -> void:
	tri(st, [p[0], p[1], p[2]], n, col)
	tri(st, [p[0], p[2], p[3]], n, col)


## A squared solid; `ends` is the colour of the two sides across its length (x).
func bar(st: SurfaceTool, at: Transform3D, size: Vector3, col: Color, ends: Color) -> void:
	var h := size * 0.5
	for k in range(6):
		var axis := k / 2
		var side := 1.0 if k % 2 else -1.0
		var n := Vector3.ZERO
		n[axis] = side
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var p := PackedVector3Array()
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var c := Vector3.ZERO
			c[axis] = side * h[axis]
			c[u] = q.x * h[u]
			c[v] = q.y * h[v]
			p.append(at * c)
		var out := (at.basis * n).normalized()
		var shade := lerpf(0.75, 1.15, smoothstep(-0.5, 1.0, out.y))
		quad(st, p, out, (ends if axis == 0 else col) * shade)
	if st == iron:
		_used["Iron"] = true
	elif st == wood:
		_used["Wood"] = true


func timber(at: Transform3D, size: Vector3, col: Color, ends: Color) -> void:
	bar(wood, at, size, col, ends)


## A round pole or rope through `pts`.
func pole(pts: Array, radii: Array, col: Color, sides := 6) -> void:
	SHORE.tube(wood, pts, radii, col, sides)
	_used["Wood"] = true


func rod(pts: Array, thick: float, col: Color, sides := 4) -> void:
	SHORE.tube(iron, pts, pts.map(func(_p: Vector3) -> float: return thick), col, sides)
	_used["Iron"] = true


## A billet split out of a log, lying along +x with its near end at the origin: `n` corners,
## the first of them on the bark side, a pale split face at each end.
func billet(at: Transform3D, long: float, r: float, bark: Color, split: Color) -> void:
	var n := rng.randi_range(4, 6)
	var turn := rng.randf() * TAU
	var ring := PackedVector2Array()
	for k in range(n):
		var a := turn + TAU * (k + rng.randf_range(-0.25, 0.25)) / n
		ring.append(Vector2(cos(a), sin(a)) * r * rng.randf_range(0.82, 1.1))
	for k in range(n):
		var p := ring[k]
		var q := ring[(k + 1) % n]
		var out := (at.basis * Vector3(0, p.x + q.x, p.y + q.y)).normalized()
		if out.dot(eye) < -0.1:
			continue
		var col := bark if k % 2 == 0 else bark.lerp(split, 0.45)
		quad(
			wood,
			[
				at * Vector3(0, p.x, p.y),
				at * Vector3(0, q.x, q.y),
				at * Vector3(long, q.x, q.y),
				at * Vector3(long, p.x, p.y)
			],
			out,
			col
		)
	for side: float in [0.0, 1.0]:
		var n_end := (at.basis * Vector3(side * 2.0 - 1.0, 0, 0)).normalized()
		if n_end.dot(eye) < 0.0:
			continue
		var hub := at * Vector3(side * long, 0, 0)
		for k in range(n):
			var p := ring[k]
			var q := ring[(k + 1) % n]
			tri(
				wood,
				[hub, at * Vector3(side * long, p.x, p.y), at * Vector3(side * long, q.x, q.y)],
				n_end,
				split * (0.9 + 0.2 * float(k % 2))
			)
	_used["Wood"] = true


# --- cloth --------------------------------------------------------------------


## A sheet of `cells` squares. `place` is (u, v) -> point, v 1 at the hem; `dye` is
## (u, v) -> Color. It is smoothly shaded and faces `out`.
func sheet(cells: Vector2i, place: Callable, dye: Callable, out: Vector3) -> void:
	var at := func(i: int, j: int) -> Vector3:
		return place.call(float(i) / cells.x, float(j) / cells.y)
	var rows := []
	for i in range(cells.x + 1):
		var row := []
		for j in range(cells.y + 1):
			var du: Vector3 = at.call(mini(i + 1, cells.x), j) - at.call(maxi(i - 1, 0), j)
			var dv: Vector3 = at.call(i, mini(j + 1, cells.y)) - at.call(i, maxi(j - 1, 0))
			var n := du.cross(dv).normalized()
			n = n if n.dot(out) > 0.0 else -n
			row.append([at.call(i, j), n, dye.call(float(i) / cells.x, float(j) / cells.y)])
		rows.append(row)
	for i in range(cells.x):
		for j in range(cells.y):
			SHORE.face(cloth, [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]])
	_used["Cloth"] = true


## The court's black cloth, `drop` metres long, hung from spikes at `pegs` on a wall whose
## outside is `out`. It sags between them, its folds run down from them, its hem is torn
## to ribbons and the wind has the far corner of it, off by `blow`.
func black_cloth(pegs: Array[Vector3], drop: float, out: Vector3, blow: Vector3) -> void:
	var cells := Vector2i(30, 18)
	var spans := pegs.size() - 1
	var hem := PackedFloat32Array()
	for i in range(cells.x + 1):
		var u := float(i) / cells.x
		var rag := 0.13 * (0.5 + 0.5 * sin(u * 31.0)) + rng.randf_range(0.0, 0.07)
		for tear: Vector2 in [Vector2(0.27, 0.34), Vector2(0.53, 0.2), Vector2(0.8, 0.42)]:
			rag += tear.y * smoothstep(0.06, 0.0, absf(u - tear.x))
		hem.append(1.0 - rag - 0.14 * smoothstep(0.5, 0.0, u))
	var fold := func(u: float, v: float) -> float:
		var drift := u + 0.05 * sin(v * 2.6 + u * 4.0)
		var broad := sin(drift * 11.0 + 1.4 * sin(drift * 5.0))
		return 0.72 * broad + 0.28 * sin(drift * 31.0 + v) * (1.0 - 0.5 * v)
	var place := func(u: float, v: float) -> Vector3:
		var k := mini(int(u * spans), spans - 1)
		var t := u * spans - k
		var wide := pegs[k].distance_to(pegs[k + 1])
		var p := pegs[k].lerp(pegs[k + 1], t)
		p.y -= wide * 0.34 * 4.0 * t * (1.0 - t) * (1.0 - 0.6 * v)
		p.y -= drop * v * hem[roundi(u * cells.x)]
		var gone := smoothstep(0.5, 1.0, u) * smoothstep(0.35, 1.0, v)
		p += blow * gone * (1.0 + 0.25 * sin(v * 9.0))
		var off := 0.1 + 0.2 * smoothstep(0.0, 0.25, v) + 0.17 * float(fold.call(u, v))
		return p + out * off * lerpf(0.4, 1.0, smoothstep(0.0, 0.2, v))
	var dye := func(u: float, v: float) -> Color:
		var crest := smoothstep(-0.8, 0.9, float(fold.call(u, v)))
		var col := Color(0.012, 0.012, 0.017).lerp(Color(0.1, 0.1, 0.122), crest)
		return col.lerp(Color(0.13, 0.12, 0.115), 0.45 * smoothstep(0.7, 1.0, v))
	sheet(cells, place, dye, out)
	for peg in pegs:
		rod([peg - out * 0.15, peg + out * 0.16], 0.04, d.IRON, 5)
