extends "res://tools/world/levels/strand_wreck.gd"
## The drystone walls and gate piers of Act 1 (World & Levels tool, not shipped), laid a
## stone at a time (drystone.gd): Ballywrack's yards and gate, the same gate seen from the
## Drowned Strand, and the strand's field walls. References: the Ballywrack concept pack
## (01: the drystone wall in the foreground); Aran field walls. Original work.

const SPLIT := preload("res://tools/world/levels/split_stone.gd")
const DRY := preload("res://tools/world/levels/drystone.gd")
## How far a wall's dark heart stays behind the stones at either end, metres.
const HEART_IN := 0.16
## The way to the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)

## The stones on their own: only the sides the camera sees, and they cast no shadow. The
## dark heart behind them does that, for a few triangles instead of thousands a lamp.
var fine: SurfaceTool
var _any_fine := false


func begin(x: float, y: float, face: Variant = null, yaw := 0.0) -> void:
	super(x, y, face, yaw)
	fine = SurfaceTool.new()
	fine.begin(Mesh.PRIMITIVE_TRIANGLES)
	_any_fine = false


func finish(holder: Node, id: String, shape: Shape3D = null, shape_xf := Transform3D()) -> Node3D:
	var node := super(holder, id, shape, shape_xf)
	if _any_fine:
		_leave_out_backs()
		fine.index()
		var mesh := fine.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.surface_set_material(0, d.call("clachan_mat"))
		var stones := MeshInstance3D.new()
		stones.mesh = b.save_res(mesh, "mesh_%s_stones" % id.to_lower())
		stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.call("add", node, stones, "Stones")
		_any_fine = false
	return node


## Leaves out what is turned from the camera: the far sides of the ropes (a stone leaves
## out its own as it is drawn).
func _leave_out_backs() -> void:
	var eye := xf.basis.inverse() * TO_CAMERA
	var arrays := fine.commit_to_arrays()
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var seen := PackedInt32Array()
	for i in range(0, at.size(), 3):
		# A front winds clockwise as seen from the front.
		var out := (at[i + 2] - at[i]).cross(at[i + 1] - at[i]).normalized()
		if out.dot(eye) > -0.05:
			seen.append_array([i, i + 1, i + 2])
	arrays[Mesh.ARRAY_INDEX] = seen
	fine.clear()
	fine.create_from_arrays(arrays)
	fine.deindex()


## A drystone wall between two plan points, laid a stone at a time over a dark heart
## (drystone.gd): big ones low, joints that break everywhere, and stones of every size
## leaned on edge along the top. Here and there the winter has had some of it down.
func wall(holder: Node, w: Array, wrack: bool, i: int) -> void:
	var a := Vector2(w[0], w[1])
	var c := Vector2(w[2], w[3])
	var tall: float = w[4]
	var mid := (a + c) * 0.5
	var len_m := a.distance_to(c)
	begin(mid.x, mid.y, null, rad_to_deg((c - a).angle()))
	var top_at := func(x: float) -> float:
		var lost: float = b.noise2.get_noise_2d((mid.x + x) * 3.0, mid.y * 3.0) + 0.4
		var wave: float = b.noise2.get_noise_2d((mid.x + x) * 17.0, mid.y * 17.0) * 0.12
		return tall * (1.0 - 0.3 * smoothstep(0.35, 0.75, lost) + wave)
	_run(-len_m * 0.5, len_m * 0.5, top_at, 0.62)
	if wrack:
		call("_drying_wrack", len_m, top_at)
	var box := BoxShape3D.new()
	box.size = Vector3(len_m, tall + 1.2, 0.6)
	finish(holder, "Wall_%02d" % i, box, Transform3D(Basis(), Vector3(0, tall * 0.4, 0)))


## A length of laid wall along the piece's own x, `thick` at the foot, with its cope on.
## `bow` (x -> z) bends it.
func _run(from: float, to: float, top_at: Callable, thick: float, bow := Callable()) -> void:
	var z_at := func(x: float) -> float: return float(bow.call(x)) if bow.is_valid() else 0.0
	var x := from + HEART_IN
	while x < to - HEART_IN:  # the heart, so that no daylight shows between two stones
		var x1 := minf(x + 0.6, to - HEART_IN)
		var z: float = z_at.call((x + x1) * 0.5)
		var g := minf(ground(x, z), ground(x1, z))
		var h := g + minf(top_at.call(x), top_at.call(x1)) - 0.05
		var half := thick * 0.35
		var tone := BLOCK * 0.42
		KIT.column(st, Transform3D(), x, x1, z - half, z + half, g - 0.3, h, h, tone, tone)
		x = x1
	var tall := 0.1
	for k in range(9):
		tall = maxf(tall, top_at.call(lerpf(from, to, k / 8.0)))
	var laid := DRY.lay(to - from, func(u: float) -> float: return top_at.call(from + u), rng)
	for s: Array in laid:
		var at := DRY.heart(s)
		x = from + at.x
		var up := clampf(at.y / tall, 0.0, 1.0)
		var z: float = z_at.call(x)
		var fall := atan2(ground(x + 0.4, z) - ground(x - 0.4, z), 0.8)
		var bend := atan2(float(z_at.call(x - 0.4)) - float(z_at.call(x + 0.4)), 0.8)
		var deep := thick * lerpf(1.06, 0.8, up) * rng.randf_range(0.93, 1.05)
		var foot := on_ground(x, z + rng.randf_range(-0.02, 0.02), at.y - 0.03)
		var turn := Basis(Vector3.UP, bend) * Basis(Vector3.BACK, fall)
		_laid(Transform3D(turn, foot), DRY.planes(s, deep, rng), up)
	_cope(Vector2(from, to), top_at, thick, z_at)


## The top of a wall: stones stood on edge and leaned against each other so that the wind
## and the sheep find nothing loose, a flat one where there was one, and what has fallen.
func _cope(span: Vector2, top_at: Callable, thick: float, z_at: Callable) -> void:
	var x := span.x + 0.1
	var lean := rng.randf_range(0.15, 0.45) * (1.0 if rng.randf() < 0.5 else -1.0)
	while x < span.y - 0.08:
		var z: float = z_at.call(x)
		var half := Vector3(0, 0, thick * rng.randf_range(0.26, 0.52))
		var turn := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4))
		var lift := float(top_at.call(x))
		if rng.randf() < 0.24:
			half.x = rng.randf_range(0.2, 0.36)
			half.y = rng.randf_range(0.05, 0.085)
			turn *= Basis(Vector3.BACK, rng.randf_range(-0.16, 0.16))
		else:
			half.x = 0.045 + 0.13 * pow(rng.randf(), 1.6)
			half.y = rng.randf_range(0.08, 0.22)
			turn *= Basis(Vector3.BACK, lean + rng.randf_range(-0.25, 0.25))
		half.x = minf(half.x, (span.y - x) * 0.5)  # none hangs over the wall's end
		if rng.randf() < 0.13:  # gone, and it lies at the foot
			var off := rng.randf_range(0.5, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			_gathered(on_ground(x, z + off * thick * 1.6, 0.04), rng.randf_range(0.12, 0.2))
		else:
			var at := on_ground(x + half.x, z + rng.randf_range(-0.07, 0.07), lift + half.y * 0.7)
			_laid(Transform3D(turn, at), SPLIT.block(half, rng, 0.15, 5, 0.4), 1.0)
		x += half.x * 2.0 * rng.randf_range(0.9, 1.15)


## The town gate's piers from inside, and from the strand's side the wall and piers it
## shows there: the same stone.
func _pier(cx: float) -> void:
	_laid_pier(cx, 0.86)


func _gate_pier(cx: float) -> void:
	_laid_pier(cx, 0.7)


func _gate_wall(s: float) -> void:
	var top_at := func(x: float) -> float:
		var gap := 0.8 * smoothstep(0.9, 0.3, absf(x + 8.2))  # some of it is down
		return 2.05 + 0.13 * sin(x * 2.1 + s) + 0.07 * sin(x * 5.3) - gap
	var bow := func(x: float) -> float: return -0.011 * x * x
	_run(minf(s * 2.5, s * 13.3), maxf(s * 2.5, s * 13.3), top_at, 0.82, bow)


## A round pier `wide` metres in radius at the foot, laid as the walls are.
func _laid_pier(cx: float, wide: float) -> void:
	const TALL := 2.55
	var foot := on_ground(cx, 0)
	var dark := BLOCK * 0.4
	KIT.prism(
		st, Transform3D(), foot - Vector3(0, 0.8, 0), wide - 0.14, wide - 0.24, 3.2, 9, dark, BLOCK
	)
	var laid := DRY.lay(TAU * wide, func(_u: float) -> float: return TALL, rng, 0.46)
	for s: Array in laid:
		var at := DRY.heart(s)
		var up := at.y / TALL
		var turn := Basis(Vector3.UP, at.x / wide + PI)  # its one seam is at the back
		var out := turn * Vector3(0, 0, lerpf(wide + 0.03, wide - 0.14, up) - 0.17)
		var tall := on_ground(cx + out.x, out.z).y + at.y
		_laid(Transform3D(turn, Vector3(cx + out.x, tall, out.z)), DRY.planes(s, 0.36, rng), up)
	for k in range(9):  # capped with the flattest there were
		var ang := TAU * (k + rng.randf_range(-0.3, 0.3)) / 9.0
		var off := (
			Vector3(cos(ang), 0, sin(ang)) * wide * (rng.randf_range(0.45, 0.6) if k else 0.0)
		)
		var half := Vector3(0.3, 0.08, 0.22) * rng.randf_range(0.8, 1.3)
		half.x = minf(half.x, wide + 0.03 - Vector2(off.x, off.z).length())
		var tip := Vector2(rng.randf_range(-0.09, 0.09), rng.randf_range(-0.09, 0.09))
		var turn := Basis.from_euler(Vector3(tip.x, -ang, tip.y))
		var at := foot + off + Vector3(0, TALL + 0.01 + 0.05 * (k % 3), 0)
		_laid(Transform3D(turn, at), SPLIT.block(half, rng, 0.12, 5, 0.4), 1.0)


func _wall_tone(up: float) -> Color:
	var tone := FIELD.lerp(BLOCK, rng.randf()) * rng.randf_range(0.66, 1.12)
	if rng.randf() < 0.16:
		tone = tone * Color(1.12, 0.97, 0.8)
	elif rng.randf() < 0.12:
		tone = tone.lerp(SHORE.LICHEN, 0.5)
	tone *= lerpf(0.78, 1.04, up)  # damp and green at the foot
	tone.a = SHORE.WORN
	return tone


## A walling stone: gathered, not cut, so no side is square and every corner is off it.
func _laid(at: Transform3D, planes: Array[Plane], up: float) -> void:
	var tone := _wall_tone(up)
	var skin := func(_p: Vector3, n: Vector3, _i: int) -> Color:
		var lit := tone * lerpf(0.72, 1.12, smoothstep(-0.4, 0.9, n.y))
		lit.a = tone.a
		return lit
	_draw_fine(at, planes, skin)


func _draw_fine(at: Transform3D, planes: Array[Plane], skin: Callable) -> void:
	SPLIT.draw(fine, at, planes, skin, 0.0, 0.3, xf.basis.inverse() * TO_CAMERA)
	_any_fine = true


## A stone picked off the field, `thin` along the wall and `deep` across it.
func _gathered(at: Vector3, thin: float, deep := 0.0) -> void:
	var r := Vector3(thin, thin * rng.randf_range(0.7, 1.0), deep if deep > 0.0 else thin * 0.9)
	SHORE.stone(st, at, r, FIELD.lerp(BLOCK, rng.randf() * 0.7), rng, 2, 0.6)
