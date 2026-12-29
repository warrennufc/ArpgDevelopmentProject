extends RefCounted
## The sky stair of the Ember Mines (World & Levels tool, not shipped; called by
## mine_works.gd): the way out, up from the mountain's heart to the snow. Original work.

const STONE := Color(0.31, 0.305, 0.3)
## Steps scuffed pale by the dead going up and down.
const WORN_TREAD := Color(0.6, 0.55, 0.48)
## Metres a step of the sky stair goes in.
const TREAD := 1.05

var d: Object  ## the dresser
var b: Object
var mk: RefCounted


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.b
	mk = dresser.mk


func build(holder: Node) -> void:
	## The sky stair: broad low steps, each a row of stones with its front edge proud,
	## hollowed where the dead have gone up and down. The ground under it is a ramp, so
	## a tread is set by the ground at its back edge and no slope shows through.
	var st: SurfaceTool = d._tool()
	mk.rng.seed = 7600
	var way := {}
	for p: Dictionary in b.z["paths"]:
		if p["name"] == "sky_stair":
			way = p
	var curve := Curve2D.new()
	var widths := []
	for q: Array in way["points"]:
		curve.add_point(Vector2(q[0], q[1]))
		widths.append([curve.get_baked_length(), float(q[3])])
	var at := 0.0
	while at < curve.get_baked_length() - TREAD:
		var q := curve.sample_baked(at + TREAD * 0.5)
		var ahead := curve.sample_baked(at + TREAD * 0.5 + 0.6)
		var behind := curve.sample_baked(maxf(at + TREAD * 0.5 - 0.6, 0.0))
		var dir := (ahead - behind).normalized()
		var side := dir.orthogonal()
		var back := q + dir * TREAD * 0.5
		at += TREAD
		var wide := _wide_at(widths, at) * 0.5 + 0.35
		var x0 := -wide
		while x0 < wide:
			# Cut to end at the stair's side: a stone left out would bare the ramp.
			var w := minf(mk.rng.randf_range(1.5, 2.7) as float, wide - x0)
			var mid := x0 + w * 0.5
			x0 += w + 0.015
			if w < 0.3:
				continue
			var p := q + side * mid
			var top := float(b.h_at(back.x + side.x * mid, back.y + side.y * mid))
			var worn := 1.0 - smoothstep(0.5, 2.0, float(d._off_walked(p.x, p.y)))
			var tone := STONE.lerp(WORN_TREAD, 0.35 + 0.65 * worn)
			_tread(st, Transform3D(_facing(dir), d.w3(p.x, p.y, top + 0.015)), w, tone, worn)
	d._put(holder, "sky_stair", st, d._dry_rock(), Transform3D.IDENTITY)


## A basis whose +x runs along a plan direction.
func _facing(dir: Vector2) -> Basis:
	return Basis(Vector3(dir.x, 0, -dir.y), Vector3.UP, Vector3(dir.y, 0, dir.x))


func _wide_at(widths: Array, at: float) -> float:
	for i in range(widths.size() - 1):
		if at <= widths[i + 1][0]:
			var f := inverse_lerp(widths[i][0], widths[i + 1][0], at)
			return lerpf(widths[i][1], widths[i + 1][1], f)
	return widths[-1][1]


func _tread(st: SurfaceTool, xf: Transform3D, w: float, tone: Color, worn: float) -> void:
	## One stone of a step: a rounded front edge that takes the light, a hollow in the
	## middle of the top, and the riser in its shade. Local +x is up the stair.
	var h := TREAD * 0.5
	var cut := mk.rng.randf_range(-0.02, 0.03) as float
	var tilt := mk.rng.randf_range(-0.012, 0.012) as float
	tone *= 1.95 * mk.rng.randf_range(0.86, 1.12)  # pale spar: he must show on it
	# [along, height, shade] from the back of the top to the foot of the riser.
	var line := [
		[h + 0.03, 0.0, 0.5],
		[h - 0.16, -0.004, 0.86],
		[0.0, -0.012 - 0.018 * worn, 1.0],
		[-h + 0.09 + cut, -0.006, 1.06],
		[-h + 0.0 + cut, -0.04, 1.55],
		[-h + 0.02 + cut, -0.07, 0.3],
		[-h + 0.05 + cut, -0.4, 0.2],
	]
	st.set_smooth_group(-1)
	for k in range(line.size() - 1):
		var a: Array = line[k]
		var c: Array = line[k + 1]
		var z := w * 0.5 - 0.003
		var quad := [
			xf * Vector3(a[0], a[1] - tilt, -z),
			xf * Vector3(a[0], a[1] + tilt, z),
			xf * Vector3(c[0], c[1] + tilt, z),
			xf * Vector3(c[0], c[1] - tilt, -z),
		]
		mk.face(st, quad, tone * lerpf(a[2], c[2], 0.5), xf * Vector3(0.1, -0.4, 0))
