extends RefCounted
## The sky stair of the Ember Mines (World & Levels tool, not shipped; called by
## mine_works.gd): the way out, up from the mountain's heart to the snow. Original work.

const STONE := Color(0.31, 0.305, 0.3)
## Steps scuffed pale by the dead going up and down.
const WORN_TREAD := Color(0.6, 0.55, 0.48)
## How high one step rises, in metres. He walks on the ramp under the stone, so this is
## how deep his boots go in at a step's front edge: a sole's height, not a boot's.
const RISE := 0.055
## The shortest and the longest a step goes in; the steeper the ramp, the shorter.
const TREAD := Vector2(0.36, 0.95)
## The foot of the stair, metres: the hall's light is behind him there, so it is paler.
const PALE_FOOT := 13.0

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
	while at < curve.get_baked_length() - TREAD.x:
		var deep := _depth(curve, at)
		var q := curve.sample_baked(at + deep * 0.5)
		var ahead := curve.sample_baked(at + deep * 0.5 + 0.6)
		var behind := curve.sample_baked(maxf(at + deep * 0.5 - 0.6, 0.0))
		var dir := (ahead - behind).normalized()
		var side := dir.orthogonal()
		var back := q + dir * deep * 0.5
		at += deep
		var wide := _wide_at(widths, at) * 0.5 + 0.35
		var x0 := -wide
		while x0 < wide:
			# Cut to end at the stair's side: a stone left out would bare the ramp.
			var w := minf(mk.rng.randf_range(0.9, 1.7) as float, wide - x0)
			var mid := x0 + w * 0.5
			x0 += w + 0.015
			if w < 0.3:
				continue
			var p := q + side * mid
			# The ramp also falls a little from side to side, and the stone goes with it.
			var end_a := back + side * (mid - w * 0.5)
			var end_b := back + side * (mid + w * 0.5)
			var low := float(b.h_at(end_a.x, end_a.y))
			var high := float(b.h_at(end_b.x, end_b.y))
			var top := (low + high) * 0.5 + 0.022
			# Where the ramp bends, one stone could still stand too high over its front.
			var front := q - dir * deep * 0.5 + side * mid
			top = minf(top, float(b.h_at(front.x, front.y)) + RISE * 1.6)
			var worn := 1.0 - smoothstep(0.5, 2.0, float(d._off_walked(p.x, p.y)))
			var tone := STONE.lerp(WORN_TREAD, 0.35 + 0.65 * worn)
			tone *= lerpf(1.14, 1.0, smoothstep(PALE_FOOT - 3.0, PALE_FOOT, at))
			var xf := Transform3D(_facing(dir), d.w3(p.x, p.y, top))
			_tread(st, xf, Vector2(deep, w), tone, worn, (high - low) * 0.5)
	d._put(holder, "sky_stair", st, d._dry_rock(), Transform3D.IDENTITY)


func _depth(curve: Curve2D, at: float) -> float:
	## How far in the next step goes, so that it rises by RISE.
	var foot := curve.sample_baked(at)
	var deep := TREAD.x
	while deep < TREAD.y:
		var p := curve.sample_baked(at + deep + 0.03)
		if float(b.h_at(p.x, p.y)) - float(b.h_at(foot.x, foot.y)) > RISE:
			break
		deep += 0.03
	return deep


## A basis whose +x runs along a plan direction.
func _facing(dir: Vector2) -> Basis:
	return Basis(Vector3(dir.x, 0, -dir.y), Vector3.UP, Vector3(dir.y, 0, dir.x))


func _wide_at(widths: Array, at: float) -> float:
	for i in range(widths.size() - 1):
		if at <= widths[i + 1][0]:
			var f := inverse_lerp(widths[i][0], widths[i + 1][0], at)
			return lerpf(widths[i][1], widths[i + 1][1], f)
	return widths[-1][1]


func _tread(
	st: SurfaceTool, xf: Transform3D, size: Vector2, tone: Color, worn: float, lean: float
) -> void:
	## One stone of a step: a rounded front edge that takes the light, a hollow in the
	## middle of the top, and the riser in its shade. Local +x is up the stair; size is
	## how far it goes in and how wide it is, lean how much higher its +z end lies.
	var h := size.x * 0.5
	var cut := mk.rng.randf_range(-0.012, 0.018) as float
	var tilt := lean + mk.rng.randf_range(-0.005, 0.005) as float
	tone *= 1.95 * mk.rng.randf_range(0.86, 1.12)  # pale spar: he must show on it
	# [along, height, shade] from the back of the top to the foot of the riser.
	var line := [
		[h + 0.03, 0.0, 0.5],
		[h * 0.6, -0.003, 0.86],
		[0.0, -0.005 - 0.007 * worn, 1.0],
		[-h + 0.07 + cut, -0.004, 1.06],
		[-h + 0.0 + cut, -0.022, 1.55],
		[-h + 0.012 + cut, -0.036, 0.3],
		[-h + 0.03 + cut, -0.3, 0.2],
	]
	st.set_smooth_group(-1)
	for k in range(line.size() - 1):
		var a: Array = line[k]
		var c: Array = line[k + 1]
		var z := size.y * 0.5 - 0.003
		var quad := [
			xf * Vector3(a[0], a[1] - tilt, -z),
			xf * Vector3(a[0], a[1] + tilt, z),
			xf * Vector3(c[0], c[1] + tilt, z),
			xf * Vector3(c[0], c[1] - tilt, -z),
		]
		mk.face(st, quad, tone * lerpf(a[2], c[2], 0.5), xf * Vector3(0.1, -0.4, 0))
