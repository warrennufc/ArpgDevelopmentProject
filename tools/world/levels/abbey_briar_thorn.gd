extends RefCounted
## Thorn as thick as a man (World & Levels tool, not shipped): trunks plaited from several
## canes, with hooked thorns, roots and stray canes, for the briar way and the thorn gate
## (abbey_briar_way.gd). Everything here keeps out of a standing hero: what hangs over the
## walk hangs above OVERHEAD. Original work.

## Nothing over ground he can stand on is lower than this, in metres.
const OVERHEAD := 2.4
## Half the opening round the hero, across and up the screen.
const OPEN := Vector2(4.2, 2.7)

var d: Object
var b: Object
var kit: Object
var rng := RandomNumberGenerator.new()


func _init(dresser: Object) -> void:
	d = dresser
	b = d.b
	kit = d.kit


func wood_mat() -> Material:
	return _opens("briar_trunk_material", "briar_trunk")


func bloom_mats() -> Array:
	var hearts := _opens("briar_hearts_material", "abbess_petal_open")
	hearts.set_shader_parameter("hearts", true)
	b.save_res(hearts, "briar_hearts_material")
	return [hearts, _opens("briar_petal_material", "abbess_petal_open")]


func _opens(key: String, shader: String) -> ShaderMaterial:
	## Opens close round the hero with a short edge: an arch a few steps off stays whole.
	var m: ShaderMaterial = d._shader_mat(key, shader)
	m.set_shader_parameter("open_radius", OPEN)
	m.set_shader_parameter("cutaway_soft", 0.7)
	m.set_shader_parameter("cutaway_strength", 1.0)
	return b.save_res(m, key)


func clears(pts: Array, foot: Vector3, room: float) -> bool:
	## Whether a limb along pts, `room` metres thick all round, leaves him alone.
	for k in range(pts.size()):
		for t: float in [0.0, 0.5] if k < pts.size() - 1 else [0.0]:
			var p: Vector3 = foot + (pts[k] as Vector3).lerp(pts[mini(k + 1, pts.size() - 1)], t)
			if d._floor_sd(p.x, -p.z) > room + 0.1:
				continue
			var high: float = p.y - b.h_at(p.x, -p.z)
			if high < OVERHEAD + room and high > -room:
				return false
	return true


## Points through `knots`, rounded (Catmull-Rom), `per` to each stretch.
static func smooth(knots: Array, per := 7) -> Array:
	var out := []
	for i in range(knots.size() - 1):
		var a: Vector3 = knots[maxi(i - 1, 0)]
		var p: Vector3 = knots[i]
		var q: Vector3 = knots[i + 1]
		var c: Vector3 = knots[mini(i + 2, knots.size() - 1)]
		for k in range(per + (1 if i == knots.size() - 2 else 0)):
			out.append(p.cubic_interpolate(q, a, c, k / float(per)))
	return out


func plait(st: SurfaceTool, core: Array, q: Dictionary) -> void:
	## Canes wound round each other along `core`. q: thick, tip (thickness at the end),
	## canes, twist (turns), flare (how much wider it stands at its foot), hooks (a metre),
	## light (how much paler than the rest).
	var n := core.size()
	var side := Vector3.RIGHT
	var frames := []
	for i in range(n):
		var fwd := (core[mini(i + 1, n - 1)] as Vector3) - (core[maxi(i - 1, 0)] as Vector3)
		fwd = fwd.normalized()
		side = (side - fwd * side.dot(fwd)).normalized()
		frames.append([side, fwd.cross(side)])
	var thick: float = q["thick"]
	var canes: int = q["canes"]
	var light: float = q.get("light", 1.0)
	for c in range(canes):
		var phase := TAU * c / canes + rng.randf_range(-0.25, 0.25)
		var own := rng.randf_range(0.78, 1.2)
		var turns: float = float(q["twist"]) * rng.randf_range(0.85, 1.15)
		var fray := rng.randf_range(0.8, 2.6)
		var pts := []
		var radii := []
		for i in range(n):
			var t := i / (n - 1.0)
			var th := lerpf(thick, q["tip"], pow(t, 0.8))
			var foot: float = float(q.get("flare", 0.7)) * smoothstep(0.16, 0.0, t)
			var a := phase + turns * TAU * t + 0.35 * sin(t * 9.0 + c * 2.0)
			var off := th * 0.6 * (1.0 + foot + fray * smoothstep(0.72, 1.0, t))
			off *= 1.0 + 0.16 * sin(t * 23.0 + c * 1.7)
			var out: Vector3 = frames[i][0] * cos(a) + frames[i][1] * sin(a)
			pts.append((core[i] as Vector3) + out * off)
			var r := th * 0.54 * own * (1.0 + foot * 0.5) * (1.0 - 0.8 * smoothstep(0.84, 1.0, t))
			radii.append(r * (1.0 + 0.1 * sin(t * 41.0 + c * 3.0)))
		# Each cane a little lighter or darker than the next, so the plait reads.
		kit.tube(
			st, pts, radii, {"sides": 6, "shade": light * [1.0, 0.72, 1.18, 0.85, 1.08][c % 5]}
		)
	var long := 0.0
	for i in range(n - 1):
		long += (core[i] as Vector3).distance_to(core[i + 1])
	for k in range(int(long * float(q.get("hooks", 5.5)))):
		var t := rng.randf_range(0.03, 0.97)
		var i := int(t * (n - 1))
		var a := rng.randf() * TAU
		var out: Vector3 = frames[i][0] * cos(a) + frames[i][1] * sin(a)
		var th := lerpf(thick, q["tip"], pow(t, 0.8))
		var size := maxf(th * rng.randf_range(0.75, 1.5), 0.14)
		hook(st, (core[i] as Vector3) + out * th * 0.95, out, size)


func hook(st: SurfaceTool, at: Vector3, out: Vector3, size: float) -> void:
	## One thorn: broad at its foot, bent over at the tip.
	var bend := out.cross(Vector3(0.3, 0.2, 0.9)).normalized() * size * 0.34
	var pts := [
		at - out * size * 0.15, at + out * size * 0.55 + bend * 0.25, at + out * size + bend
	]
	kit.tube(st, pts, [size * 0.24, size * 0.13, 0.004], {"sides": 3, "shade": 1.25})


func cane(st: SurfaceTool, pts: Array, r0: float, r1: float) -> void:
	var radii := []
	for i in range(pts.size()):
		radii.append(lerpf(r0, r1, i / (pts.size() - 1.0)))
	kit.tube(st, pts, radii, {"sides": 5})
	for i in range(1, pts.size() - 1):
		var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 1), rng.randf_range(-1, 1))
		hook(st, pts[i], out.normalized(), rng.randf_range(0.11, 0.2))


func strays(st: SurfaceTool, core: Array, foot: Vector3, across: Vector3, count: int) -> void:
	## Single canes that leave the plait, heave up and hang over: never down to his head.
	for k in range(count):
		for tries in range(12):
			var i := int(rng.randf_range(0.25, 0.95) * (core.size() - 1))
			# Along the arch rather than out of it: end on to the camera they stand as sticks.
			var way := across.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
			way *= 1.0 if rng.randf() < 0.5 else -1.0
			var long := rng.randf_range(1.6, 3.4)
			var rise := rng.randf_range(0.35, 0.8)
			var pts := []
			for j in range(9):
				var t := j / 8.0
				var up := long * (rise * t * 1.9 - 1.25 * t * t)
				pts.append((core[i] as Vector3) + way * long * t + Vector3.UP * up)
			if clears(pts, foot, 0.1):
				cane(st, pts, rng.randf_range(0.045, 0.08), 0.012)
				break


func roots(st: SurfaceTool, foot: Vector3, at: Vector3, away: Vector3, thick: float) -> void:
	## Knuckles of root gripping the bank, away from the walk.
	for k in range(6):
		var way := away.rotated(Vector3.UP, lerpf(-1.7, 1.7, k / 5.0) + rng.randf_range(-0.2, 0.2))
		var long := rng.randf_range(0.9, 2.1) + thick * 2.0
		var pts := []
		var radii := []
		for j in range(8):
			var t := j / 7.0
			var p := at + way * long * t + way.cross(Vector3.UP) * 0.25 * sin(t * 5.0 + k)
			var r := thick * lerpf(0.55, 0.1, t)
			p.y = b.h_at(foot.x + p.x, -(foot.z + p.z)) - foot.y + r * 0.3
			p.y += thick * 1.6 * smoothstep(0.35, 0.0, t) - (r + 0.08) * smoothstep(0.75, 1.0, t)
			pts.append(p)
			radii.append(r)
		if clears(pts, foot, thick * 0.3):
			kit.tube(st, pts, radii, {"sides": 6, "shade": 0.9})


func shade(holder: Node, cores: Array, at: Vector3, id: String, thick: float) -> void:
	## A plain limb that only throws the arch's shadow, at a tenth of the cost of its thorns.
	var st: SurfaceTool = kit.begin()
	for core: Array in cores:
		var radii := []
		for i in range(core.size()):
			radii.append(thick * lerpf(1.0, 0.4, i / (core.size() - 1.0)))
		kit.tube(st, core, radii, {"sides": 4})
	var piece := save(holder, id, [[st, wood_mat()]], Transform3D(Basis(), at))
	var drawn := piece.get_node("Mesh") as MeshInstance3D
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func save(holder: Node, id: String, parts: Array, at: Transform3D) -> Node3D:
	return b.call("_prop_body", holder, id, kit.save(parts, id.to_lower()), at)
