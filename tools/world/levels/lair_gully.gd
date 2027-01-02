extends "res://tools/world/levels/lair_landing.gd"
## What stands along the flooded gully (World & Levels tool, not shipped): a great whale
## she has eaten, its ribs standing up the bank over the lane, the skull at the corpse
## light; and where the gully opens on her ground, a door of wreck she has dragged
## together and hung with the drowned. Called by dress_lair.gd.
## References: fin and right whale skeletons as they lie on a beach (round ribs swept back
## from a line of drum-shaped vertebrae, jaws bowed like tusks); the lair concept packs
## (bare timbers and her raised claw against a pale sky). Original work.

const WHALE := Color(0.5, 0.47, 0.385, 0.0)
## Where weed and wet keep the bone dark, and where it has split and opened.
const WHALE_FOOT := Color(0.15, 0.145, 0.085, 0.0)
const WHALE_PIT := Color(0.035, 0.03, 0.025, 0.0)
## Her backbone on the plan, neck to tail, a stride in from the lane's edge.
const WHALE_BACK := [
	Vector2(217.0, 141.6),
	Vector2(217.7, 139.2),
	Vector2(217.5, 136.0),
	Vector2(216.3, 132.8),
	Vector2(214.6, 130.2),
	Vector2(212.9, 128.5)
]
## Nothing over the lane hangs lower than this.
const HEADROOM := 2.45
const MINE: Array[String] = ["whale", "whale_skull", "rib_stubs", "wreck_door", "wreck_door_low"]
## From the ground to the game camera, and to the dusk light.
const EYE := Vector3(0.579, 0.574, 0.579)
const DUSK := Vector3(-0.684, 0.719, -0.121)
## Timber the weather has had for a winter: the palest wood here, to stand off the rock.
const PALE_TIMBER := Color(0.47, 0.43, 0.365, 0.0)

## The tops of the basalt round the gully, [a, b, c] by square metre of the plan.
var _gully_rock := {}
## True while one of this file's pieces is being made.
var _gully_mine := false

# --- only the sides that show -------------------------------------------------


func prop(holder: Node, p: Array, i: int) -> void:
	_gully_mine = p[0] in MINE
	super(holder, p, i)
	_gully_mine = false


## The camera never turns, so bone that faces away from it is drawn for nothing. What he
## sees and what casts the dusk's shadow go to two meshes, each only the sides it needs.
func finish(holder: Node, id: String, shape: Shape3D = null, shape_xf := Transform3D()) -> Node3D:
	if not _gully_mine:
		return super(holder, id, shape, shape_xf)
	var all := st.commit().surface_get_arrays(0)
	st = _gully_side(all, DUSK, false)
	st.index()
	var shade := st.commit()
	shade.surface_set_material(0, d.call("clachan_mat"))
	b.save_res(shade, "mesh_%s_shade" % id.to_lower())
	st = _gully_side(all, EYE, true)
	var node := super(holder, id, shape, shape_xf)
	(node.get_node("Mesh") as MeshInstance3D).cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	var caster := MeshInstance3D.new()
	caster.mesh = shade
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	b.add(node, caster, "Shade")
	return node


## The triangles of a piece whose front looks toward `to`.
func _gully_side(all: Array, to: Vector3, painted: bool) -> SurfaceTool:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := xf.basis.inverse() * to
	var at: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	for k in range(0, at.size(), 3):
		# Front faces wind clockwise.
		var front := (at[k + 2] - at[k]).cross(at[k + 1] - at[k])
		if front.dot(way) <= -0.03 * front.length() or front.is_zero_approx():
			continue
		for q in range(k, k + 3):
			out.set_normal(all[Mesh.ARRAY_NORMAL][q])
			if painted:
				out.set_color(all[Mesh.ARRAY_COLOR][q])
				out.set_uv(all[Mesh.ARRAY_TEX_UV][q])
			out.add_vertex(at[q])
	return out


# --- finding one's feet on the rock -------------------------------------------


## The piece's own point for a plan point at a height above the sea.
func _gully_at(p: Vector2, h: float) -> Vector3:
	return xf.affine_inverse() * w3(p.x, p.y, h)


func _gully_plan(at: Vector3) -> Vector2:
	var p := xf * at
	return Vector2(p.x, -p.z)


## The top of whatever is underfoot, rock or sand. Props are built after the rock is.
func _gully_top(p: Vector2) -> float:
	if _gully_rock.is_empty():
		_gully_survey()
	var top: float = b.h_at(p.x, p.y)
	for t: Array in _gully_rock.get(Vector2i(p.floor()), []):
		var w: Variant = Geometry3D.ray_intersects_triangle(
			Vector3(p.x, 40.0, -p.y), Vector3.DOWN, t[0], t[1], t[2]
		)
		if w != null:
			top = maxf(top, (w as Vector3).y)
	return top


func _gully_survey() -> void:
	_gully_rock[Vector2i.ZERO] = []
	var area := Rect2(200, 122, 34, 54)
	for n in (b.zroot as Node).get_node("Foliage").get_children():
		if not String(n.name).begins_with("BasaltRock_Shelf"):
			continue
		var mesh := (n as MeshInstance3D).mesh
		var box := mesh.get_aabb()
		if not area.intersects(Rect2(box.position.x, -box.end.z, box.size.x, box.size.z)):
			continue
		var faces := mesh.get_faces()
		for k in range(0, faces.size(), 3):
			var t := [faces[k], faces[k + 1], faces[k + 2]]
			if absf((t[1] - t[0]).cross(t[2] - t[0]).normalized().y) < 0.5:
				continue
			var lo := Vector2(
				minf(t[0].x, minf(t[1].x, t[2].x)), -maxf(t[0].z, maxf(t[1].z, t[2].z))
			)
			var hi := Vector2(
				maxf(t[0].x, maxf(t[1].x, t[2].x)), -minf(t[0].z, minf(t[1].z, t[2].z))
			)
			for x in range(floori(lo.x), floori(hi.x) + 1):
				for y in range(floori(lo.y), floori(hi.y) + 1):
					var key := Vector2i(x, y)
					if not _gully_rock.has(key):
						_gully_rock[key] = []
					_gully_rock[key].append(t)


## The general lie of the rock round a point, without its steps.
func _gully_lie(p: Vector2, r := 0.9) -> float:
	var sum := _gully_top(p) * 2.0
	for k in range(6):
		sum += _gully_top(p + Vector2.from_angle(k * TAU / 6.0) * r)
	return sum / 8.0


## Metres from the lane: under 0 is ground he walks on.
func _gully_off(at: Vector3) -> float:
	var p := _gully_plan(at)
	return b.lerp_field(b.sd_walk, p.x, p.y)


## True where something at `at` would hang in the hero's face.
func _gully_in_his_way(at: Vector3) -> bool:
	var p := _gully_plan(at)
	return _gully_off(at) < 0.35 and (xf * at).y < float(b.h_at(p.x, p.y)) + HEADROOM


# --- bone ---------------------------------------------------------------------


## A round bone through `pts`: green and dark to `wet` above the sea, bleached over it.
func _gully_bone(pts: Array, radii: Array, wet: float, shade := 1.0, sides := 9) -> void:
	var rings := []
	var last := pts.size() - 1
	var s1 := Vector3.ZERO
	for k in range(last + 1):
		var fwd: Vector3 = (pts[mini(k + 1, last)] - pts[maxi(k - 1, 0)]).normalized()
		if s1 == Vector3.ZERO:
			s1 = fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT)
		s1 = (s1 - fwd * s1.dot(fwd)).normalized()
		var s2 := s1.cross(fwd)
		var ring := []
		for j in range(sides + 1):
			var out := s1 * cos(TAU * j / sides) + s2 * sin(TAU * j / sides)
			var at: Vector3 = pts[k] + out * float(radii[k])
			ring.append(
				[
					at,
					(out + Vector3(0, 0.3, 0)).normalized(),
					_gully_tone(at, wet, shade * (0.93 + 0.12 * dice(j % sides, k)))
				]
			)
		rings.append(ring)
	for k in range(last):
		for j in range(sides):
			SHORE.face(st, [rings[k][j], rings[k][j + 1], rings[k + 1][j + 1], rings[k + 1][j]])
	for k: int in [0, last]:
		var out: Vector3 = (pts[0] - pts[1] if k == 0 else pts[k] - pts[k - 1]).normalized()
		for j in range(1, sides - 1):
			var cap := []
			for q: int in [0, j, j + 1, j + 1]:
				cap.append([rings[k][q][0], out, rings[k][q][2] * 0.8])
			SHORE.face(st, cap)


func _gully_tone(at: Vector3, wet: float, shade: float) -> Color:
	var h := (xf * at).y
	var blot: float = b.noise2.get_noise_3d(at.x * 9.0, at.y * 9.0, at.z * 9.0)
	var tone := WHALE_FOOT.lerp(WHALE, smoothstep(wet - 0.35, wet + 0.6, h + blot * 0.6))
	tone *= shade * (1.0 + 0.25 * blot)
	tone.a = SHORE.WORN
	return tone


## The ragged end of a snapped bone: slivers round a dark, spongy middle.
func _gully_snap(at: Vector3, way: Vector3, r: float, shade := 1.0) -> void:
	var s1 := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var s2 := s1.cross(way)
	for k in range(7):
		var a0 := TAU * k / 7.0
		var a1 := TAU * (k + 1) / 7.0
		var p0 := at + (s1 * cos(a0) + s2 * sin(a0)) * r
		var p1 := at + (s1 * cos(a1) + s2 * sin(a1)) * r
		var out := (p0 + p1) * 0.5 - at
		var tip := at + out * 0.7 + way * r * (0.5 + 2.6 * pow(dice(k, r, at.x), 2.0))
		KIT.tri(st, p0, p1, tip, _gully_tone(tip, -9.0, shade * 1.1), out)
		KIT.tri(st, p0, p1, tip, WHALE_PIT * 1.6, -out)
	KIT.cone(
		st, Transform3D(Basis(Quaternion(Vector3.UP, way)), at), Vector3.ZERO, r, 0.02, 7, WHALE_PIT
	)


## One drum of the backbone in frame `at` (x along her, y the way its spine points).
func _gully_vertebra(at: Transform3D, r: float, wet: float, spines: float) -> void:
	var x := at.basis.x
	var o := at.origin
	_gully_bone(
		[o - x * r * 0.62, o - x * r * 0.5, o, o + x * r * 0.5, o + x * r * 0.62],
		[r * 0.8, r, r * 0.84, r, r * 0.8],
		wet,
		rng.randf_range(0.82, 1.05),
		10
	)
	if spines <= 0.0:
		return
	# Blades: one from the top of it and one from each side.
	for q: Array in [[at.basis.y, 1.25], [at.basis.z, 1.0], [-at.basis.z, 1.0]]:
		if rng.randf() < 0.14:
			continue  # broken off
		var out: Vector3 = q[0]
		var reach: float = float(q[1]) * spines * rng.randf_range(0.8, 1.1)
		var a := o + out * r * 0.7
		var c := o + out * (r + reach) - x * reach * 0.35
		var tone := _gully_tone(c, wet, 0.95)
		sweep(
			[a, a.lerp(c, 0.5), c], x, Vector2(r * 0.8, r * 0.34), Vector2(r * 1.05, r * 0.2), tone
		)


## A crust of barnacles round a point, each cup lying on the rock or on `skin`.
func _gully_barnacles(mid: Vector2, count: int, wide: float) -> void:
	for k in range(count):
		var p := mid + Vector2(rng.randfn(), rng.randfn()) * wide
		if b.lerp_field(b.sd_walk, p.x, p.y) < 0.4:
			continue
		var r := rng.randf_range(0.045, 0.1)
		var at := _gully_at(p, _gully_top(p) - 0.02)
		KIT.cone(st, Transform3D(), at, r, r * 1.1, 5, BARNACLE * rng.randf_range(0.75, 1.05))


## Weed caught on a bone: a few limp straps hanging from `from`.
func _gully_weed(from: Vector3, drop: float, straps: int) -> void:
	var ahead := Vector3(0.7071, 0, 0.7071)  # to the camera; these pieces are never turned
	for k in range(straps):
		var p := from + Vector3(rng.randf_range(-0.16, 0.16), 0.05, rng.randf_range(-0.16, 0.16))
		var fall := drop * rng.randf_range(0.5, 1.0)
		if _gully_in_his_way(p - Vector3(0, fall, 0)):
			continue
		var drift := Vector3(rng.randfn(0.0, 0.12), 0, rng.randfn(0.0, 0.12))
		var pts := []
		var lay := []
		for j in range(6):
			var t := j / 5.0
			pts.append(p + drift * t * t * 2.0 - Vector3(0, fall * t, 0))
			lay.append((ahead + drift * sin(t * 4.0) * 2.0).normalized())
		var tone := KELP_DARK.lerp(KELP, 0.3 + rng.randf() * 0.7)
		SHORE.strap(st, pts, rng.randf_range(0.14, 0.24), tone, tone * 0.7, lay)


# --- the whale ----------------------------------------------------------------


## Where her backbone runs at `t` (0 neck, 1 tail): [point, way to the head, to the lane].
func _whale_back(t: float) -> Array:
	var on := func(u: float) -> Vector2:
		var f := clampf(u, 0.0, 1.0) * (WHALE_BACK.size() - 1)
		var i := mini(int(f), WHALE_BACK.size() - 2)
		return (WHALE_BACK[i] as Vector2).cubic_interpolate(
			WHALE_BACK[i + 1],
			WHALE_BACK[maxi(i - 1, 0)],
			WHALE_BACK[mini(i + 2, WHALE_BACK.size() - 1)],
			f - i
		)
	var p: Vector2 = on.call(t)
	var way: Vector2 = ((on.call(t - 0.03) as Vector2) - on.call(t + 0.03)).normalized()
	var girth := _whale_girth(t)
	var at := _gully_at(p, _gully_lie(p, 1.2) + girth * 0.45)
	return [at, Vector3(way.x, 0, -way.y), Vector3(way.y, 0, way.x)]


func _whale_girth(t: float) -> float:
	return 0.36 * (0.35 + 0.65 * sin(PI * clampf(t * 0.62 + 0.3, 0.0, 1.0)))


## One rib off the backbone at `t`, `side` 1 on the lane's side. `q`: how far round it
## still goes (radians), its roll, how far its tip is swept back.
func _whale_rib(t: float, side: float, q: Array, tuck := 1.0) -> Array:
	var back := _whale_back(t)
	var big := 0.62 + 0.38 * sin(PI * clampf(t / 0.62 * 0.85 + 0.12, 0.0, 1.0))
	var wide := 1.95 * big
	var tall := 2.6 * big
	var pts := []
	for k in range(13):
		var a: float = lerpf(0.12, float(q[0]), k / 12.0)
		var out := side * wide * sin(a)
		var up := tall * (1.0 - cos(a))
		var roll: float = q[1]
		var x := (out * cos(roll) + up * sin(roll)) * tuck
		var y := up * cos(roll) - out * sin(roll)
		var swept := -float(q[2]) * pow(a / 2.6, 2.0)
		pts.append((back[0] as Vector3) + back[2] * x + back[1] * swept + Vector3(0, y, 0))
	return pts


func _l_whale(_size: float) -> void:
	## Stranded on her back along the bank and sunk in it: the cage of her ribs stands
	## open over the edge of the lane, gapped and leaning.
	var drums := 24
	for k in range(drums):
		var t := pow(k / (drums - 1.0), 0.94)
		var back := _whale_back(t)
		var girth := _whale_girth(t)
		# Belly up at the chest; the tail has rolled over and shows its spines.
		var roll := lerpf(-2.7, -0.5, smoothstep(0.5, 0.85, t)) + rng.randfn(0.0, 0.08)
		var up := Vector3.UP.rotated(back[1], roll)
		var turn := Basis(back[1], up, (back[1] as Vector3).cross(up))
		turn = turn.rotated(Vector3.UP, rng.randfn(0.0, 0.09))
		if k in [17, 21]:
			continue  # dragged off
		var wet := (xf * (back[0] as Vector3)).y - 0.05
		_gully_vertebra(Transform3D(turn, back[0]), girth, wet, 0.5 if t > 0.5 else 0.3)
	# [place, to the lane?, how far round, roll, sweep, snapped]
	var cage := []
	for q: Array in [
		[0.085, 1.0, 2.2, 0.16, 0.5, false],
		[0.15, 1.0, 2.55, 0.2, 0.8, false],
		[0.22, 1.0, 1.2, 0.05, 0.3, true],
		[0.28, 1.0, 2.6, 0.26, 1.1, false],
		[0.345, 1.0, 2.45, 0.2, 0.7, false],
		[0.475, 1.0, 2.5, 0.3, 1.5, false],
		[0.535, 1.0, 0.95, 0.1, 0.2, true],
		[0.6, 1.0, 2.1, 0.12, 0.9, false],
		[0.07, -1.0, 2.1, 0.05, 0.4, false],
		[0.125, -1.0, 2.35, 0.16, 0.6, false],
		[0.18, -1.0, 2.5, 0.08, 1.0, false],
		[0.245, -1.0, 2.55, 0.14, 0.8, false],
		[0.38, -1.0, 2.4, 0.02, 1.0, false],
		[0.44, -1.0, 1.5, 0.1, 0.5, true],
		[0.505, -1.0, 2.35, 0.2, 1.2, false],
		[0.57, -1.0, 2.0, 0.0, 0.8, false],
	]:
		var tuck := 1.0
		var pts := _whale_rib(q[0], q[1], q.slice(2))
		while tuck > 0.5 and pts.any(_gully_in_his_way):
			tuck -= 0.06  # bent in until it clears his head
			pts = _whale_rib(q[0], q[1], q.slice(2), tuck)
		cage.append(pts)
		var low := (xf * (pts[0] as Vector3)).y + 0.35
		var radii := []
		for k in range(pts.size()):
			var u: float = k / 12.0 * (float(q[2]) / 2.5)
			radii.append(0.19 * (1.0 + 0.3 * exp(-u * 14.0)) * lerpf(1.0, 0.42, pow(u, 1.8)))
		_gully_bone(pts, radii, low, rng.randf_range(0.86, 1.06))
		if q[5]:
			_gully_snap(pts[12], (pts[12] - pts[11]).normalized(), radii[12])
		elif rng.randf() < 0.45:
			_gully_weed(pts[rng.randi_range(4, 8)], rng.randf_range(1.2, 2.2), 3)
	_whale_net(cage[9], cage[10], 0.35, 11)
	_whale_net(cage[10], cage[11], 0.5, 12)
	for k in range(9):
		var back := _whale_back(k / 9.0)
		var p := _gully_plan(back[0] + back[2] * rng.randf_range(0.5, 1.3))
		_gully_barnacles(p, 12, 0.3)


## A herring net caught between two ribs, slack and holed.
func _whale_net(one: Array, two: Array, slack: float, rows: int) -> void:
	var cols := 5
	var knot := func(i: int, j: int) -> Vector3:
		var v := lerpf(3.0, 12.0, float(j) / rows)
		var k := mini(int(v), 11)
		var a: Vector3 = (one[k] as Vector3).lerp(one[k + 1], v - k)
		var c: Vector3 = (two[k] as Vector3).lerp(two[k + 1], v - k)
		var u := float(i) / cols
		return a.lerp(c, u) - Vector3(0, slack * 4.0 * u * (1.0 - u) * (1.2 - 0.05 * j), 0)
	for i in range(cols + 1):
		for j in range(rows):
			for s: int in [-1, 1]:
				if i + s < 0 or i + s > cols or (i + j) % 2:
					continue
				if b.noise2.get_noise_2d(i * 17.0 + slack * 90.0, j * 13.0) < -0.22:
					continue
				var a: Vector3 = knot.call(i, j)
				var c: Vector3 = knot.call(i + s, j + 1)
				SHORE.tube(st, [a, c], [0.034, 0.034], ROPE * 1.3, 3)


func _solids_whale(node: Node3D) -> void:
	for q: Vector2 in [Vector2(0.04, 0.24), Vector2(0.24, 0.44), Vector2(0.44, 0.62)]:
		var a: Vector3 = _whale_back(q.x)[0]
		var c: Vector3 = _whale_back(q.y)[0]
		var box := BoxShape3D.new()
		box.size = Vector3(a.distance_to(c), 2.0, 1.3)
		var way := (a - c).normalized()
		var turn := Basis(Vector3.UP, atan2(-way.z, way.x))
		_solid(node, box, Transform3D(turn, (a + c) * 0.5 + Vector3(0, 0.3, 0)))


## Her skull: a wide, flat cranium with two great holes behind the eyes and a beak three
## times as long, one jaw under it and the other flung up on the rocks behind.
func _l_whale_skull(_size: float) -> void:
	var lie := _whale_skull_lie()
	# Along it: [x, half width, top, foot].
	var cuts := [
		[-1.0, 0.26, 0.62, 0.3],
		[-0.88, 0.7, 0.84, 0.12],
		[-0.55, 1.12, 1.0, 0.0],
		[-0.2, 1.22, 1.04, 0.0],
		[0.1, 1.1, 1.0, 0.05],
		[0.4, 1.16, 0.94, 0.05],
		[0.75, 0.98, 0.86, 0.05],
		[1.2, 0.76, 0.84, 0.05],
		[2.0, 0.64, 0.8, 0.05],
		[3.0, 0.5, 0.68, 0.04],
		[4.0, 0.34, 0.48, 0.02],
		[4.7, 0.19, 0.28, 0.0],
		[4.95, 0.06, 0.12, 0.0]
	]
	var nu := 52
	var nv := 26
	var skin := func(fu: float, v: float) -> Array:
		var f := clampf(fu, 0.0, 1.0) * (cuts.size() - 1)
		var i := mini(int(f), cuts.size() - 2)
		var cut := []
		for k in range(4):
			cut.append(
				lerpf(cuts[i][k], cuts[i + 1][k], smoothstep(0.0, 1.0, f - i) if k else f - i)
			)
		var x: float = cut[0]
		var u := absf(v)
		var beak := smoothstep(0.6, 1.3, x)
		var body := pow(maxf(1.0 - pow(u, lerpf(3.2, 1.7, beak)), 0.0), lerpf(0.55, 0.9, beak))
		var y: float = lerpf(cut[3], cut[2], body)
		var dark := 0.0
		# The holes the jaw's muscles ran through, and the blowhole's long slot.
		var hole := exp(-pow((x + 0.06) / 0.2, 4.0) - pow((u - 0.66) / 0.15, 4.0))
		y -= 0.45 * hole
		dark = maxf(dark, smoothstep(0.25, 0.7, hole))
		var nose := exp(-pow((x - 1.25) / 0.5, 4.0) - pow(u / 0.24, 4.0))
		y -= 0.22 * nose
		dark = maxf(dark, smoothstep(0.3, 0.75, nose))
		# The eye, under the edge of its shelf.
		var eye := exp(-pow((x - 0.48) / 0.2, 4.0) - pow((u - 0.99) / 0.07, 4.0))
		dark = maxf(dark, smoothstep(0.3, 0.7, eye))
		# Seams down the beak, opened by the weather.
		dark = maxf(dark, 0.6 * beak * exp(-pow((u - 0.42) / 0.045, 2.0)))
		return [lie * Vector3(x, y, v * float(cut[1])), dark]
	var grid := []
	var wet := (xf * lie.origin).y - 0.9
	for i in range(nu + 1):
		var row := []
		for j in range(nv + 1):
			var u := float(i) / nu
			var v := sin((float(j) / nv - 0.5) * PI)
			var q: Array = skin.call(u, v)
			var du: Vector3 = skin.call(u + 0.01, v)[0] - skin.call(u - 0.01, v)[0]
			var dv: Vector3 = skin.call(u, v + 0.03)[0] - skin.call(u, v - 0.03)[0]
			var n := dv.cross(du).normalized()
			if n.dot(lie.basis.y) < 0.0:
				n = -n
			var tone := _gully_tone(q[0], wet, 1.0).lerp(WHALE_PIT, q[1] * 0.92)
			tone.a = SHORE.WORN
			row.append([q[0], n, tone])
		grid.append(row)
	for i in range(nu):
		for j in range(nv):
			SHORE.face(st, [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]])
	_whale_jaws(lie, wet)
	for q: Vector2 in [Vector2(217.9, 148.3), Vector2(217.9, 143.2), Vector2(215.2, 148.0)]:
		_gully_barnacles(q, 26, 0.5)
	_gully_weed(lie * Vector3(0.2, 0.9, 1.0), 0.9, 4)
	for k in range(12):
		var p := _gully_plan(
			lie * Vector3(rng.randf_range(-1.2, 3.6), 0, rng.randf_range(0.6, 1.9))
		)
		var at := _gully_at(p, _gully_top(p) + 0.05)
		if _gully_off(at) > 0.3:
			_strap(at, rng.randf_range(0.7, 1.1))


func _whale_skull_lie() -> Transform3D:
	var nape := Vector2(216.9, 143.7)
	var nose := Vector2(216.45, 148.6)
	# High enough that no column comes up through it; the nose rests on the next ledge.
	var high := -9.0
	for k in range(7):
		high = maxf(high, _gully_lie(nape.lerp(nose, k / 6.0), 0.5) - 0.1)
	var a := _gully_at(nape, high)
	var c := _gully_at(nose, high - 0.25)
	var way := (c - a).normalized()
	var side := way.cross(Vector3.UP).normalized()
	# Rolled to the lane, so the holes in it look at whoever comes.
	return Transform3D(Basis(way, side.cross(way), side).rotated(way, 0.42), a)


func _whale_jaws(lie: Transform3D, wet: float) -> void:
	# The near one where it dropped, bowed out along the lane's edge, longer than the beak.
	var near := []
	var far := []
	var thick := []
	for k in range(15):
		var u := k / 14.0
		thick.append(lerpf(0.25, 0.11, pow(u, 1.3)) + 0.08 * exp(-pow((u - 0.14) / 0.06, 2.0)))
		var at := lie * Vector3(lerpf(-0.35, 5.3, u), 0.0, 1.2 + 0.6 * sin(u * 3.0) - 0.45 * u)
		var p := _gully_plan(at)
		near.append(_gully_at(p, maxf(_gully_lie(p, 0.5), _gully_top(p) - 0.1) + 0.2))
		# The far one lies flung over the ledges behind her, its heel by her cheek.
		at = lie * Vector3(lerpf(0.3, 4.3, u), 0.0, -1.5 - 0.95 * sin(u * 2.7))
		far.append(_gully_plan(at))
	thick[0] *= 0.6  # the knuckle
	# The heel third is sunk between the columns; from there it lies up the slope.
	var heel := _gully_lie(far[0], 0.5) - 0.35
	var climb := 0.3
	for k in range(5, 15):
		var top := maxf(_gully_top(far[k]), _gully_top(far[k] + Vector2(0.6, -0.6)) - 0.5)
		climb = maxf(climb, minf((top + 0.06 - heel) / (k / 14.0), 2.6))
	var out_at := 3  # where it comes up out of the rock
	for k in range(3, 9):
		if heel + climb * k / 14.0 < _gully_top(far[k]) + 0.05:
			out_at = k
	var held := rng.state
	for k in range(out_at - 1, out_at + 3):
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = far[k] + Vector2(side, -side) * rng.randf_range(0.3, 0.55)
			var big := rng.randf_range(0.2, 0.4)
			var top := _gully_top(p)
			if absf(top - heel - climb * k / 14.0) > 0.45:
				continue  # on another ledge: it would hold nothing
			var at := _gully_at(p, top + big * 0.1)
			SHORE.stone(st, at, Vector3(big * 1.2, big * 0.7, big), BOULDER * 0.95, rng, 3)
	rng.state = held  # or the weed on the rest of her moves
	for k in range(15):
		far[k] = _gully_at(far[k], heel + climb * k / 14.0)
	_gully_bone(near, thick, wet, 0.98, 10)
	var bare := out_at - 1
	_gully_bone(far.slice(bare), thick.slice(bare), wet + 0.6, 0.96, 10)
	_gully_weed(far[11], 1.5, 4)


func _solids_whale_skull(node: Node3D) -> void:
	var lie := _whale_skull_lie()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.6, 2.3)
	_solid(node, box, lie.translated_local(Vector3(-0.1, 0.5, 0)))
	var beak := BoxShape3D.new()
	beak.size = Vector3(3.8, 1.0, 1.1)
	_solid(node, beak, lie.translated_local(Vector3(2.9, 0.3, 0)))


## Across the lane from her: what is left of her other side, snapped off short, none of it
## over his knee beside the way.
func _l_rib_stubs(_size: float) -> void:
	# [x, y, height, lean to the lane, along it, girth]
	for q: Array in [
		[227.1, 133.8, 0.6, 0.2, 0.25, 0.2],
		[227.4, 136.0, 1.05, 0.5, -0.3, 0.23],
		[227.5, 138.1, 0.5, 0.15, 0.3, 0.22],
		[227.7, 140.3, 1.1, 0.6, 0.4, 0.23],
		[227.9, 143.2, 0.9, 0.4, 0.2, 0.2],
	]:
		var p := Vector2(q[0], q[1])
		var foot := _gully_at(p, _gully_top(p) - 0.15)
		var pts := []
		for k in range(6):
			var u := k / 5.0
			var out := Vector3(-float(q[3]) * u * u + 0.25 * sin(u * PI), 0, -float(q[4]) * u)
			pts.append(foot + out + Vector3(0, (float(q[2]) + 0.15) * u, 0))
		var r: float = q[5]
		_gully_bone(pts, range(6).map(func(_k: int) -> float: return r), (xf * foot).y + 0.3)
		_gully_snap(pts[5], (pts[5] - pts[4]).normalized(), r)
		_gully_barnacles(p, 6, 0.3)
	# Two lie whole where they fell.
	for q: Array in [[228.9, 136.0, 1.9, 3.4], [229.4, 141.8, 1.2, 3.0]]:
		var pts := []
		var thick := []
		for k in range(11):
			var u := k / 10.0
			var a := float(q[2]) + 1.5 * (u - 0.5)
			var p := Vector2(q[0], q[1]) + Vector2(cos(a), sin(a)) * float(q[3]) * 0.72
			p -= Vector2.from_angle(q[2]) * float(q[3]) * 0.72
			pts.append(_gully_at(p, _gully_lie(p, 0.5) + 0.12))
			thick.append(lerpf(0.2, 0.09, u * u))
		_gully_bone(pts, thick, -9.0, 0.9)
	for q: Vector3 in [Vector3(228.4, 138.6, 0.33), Vector3(227.6, 145.6, 0.27)]:
		var p := Vector2(q.x, q.y)
		var turn := Basis.from_euler(Vector3(0.5, q.x * 3.0, 0.9))
		var at := Transform3D(turn, _gully_at(p, _gully_top(p) + q.z * 0.6))
		_gully_vertebra(at, q.z * 1.2, -9.0, 0.0)


# --- the door -----------------------------------------------------------------


## She has hauled ships' timbers up the banks for a door: two great posts leaned in over
## the way out, each with a stump of the lintel that broke, and wreck stacked behind them.
func _l_wreck_door(_size: float) -> void:
	# From the lane outward: [metres out, height, lean, section, foot along the lane]
	_wreck_wing(
		Vector2(-0.7071, -0.7071),
		[
			[0.0, 8.3, 2.3, 0.86, 0.0],
			[1.3, 4.6, 0.9, 0.4, 0.15],
			[2.4, 3.1, 0.1, 0.36, -0.1],
			[3.5, 3.7, 0.5, 0.34, 0.1]
		],
		4
	)


func _l_wreck_door_low(_size: float) -> void:
	_wreck_wing(
		Vector2(0.7071, 0.7071),
		[[0.0, 6.9, 2.3, 0.8, 0.0], [1.3, 3.0, 0.2, 0.36, 0.1], [2.5, 3.9, 0.9, 0.34, -0.1]],
		3
	)


## One side of it. `out` is the way from the lane on the plan; each frame of `frames`
## stands a stride further off, bent as ship's frames are, with `strakes` of her planking
## still across them.
func _wreck_wing(out: Vector2, frames: Array, strakes: int) -> void:
	var here := _gully_plan(Vector3.ZERO)
	var side := Vector3(out.x, 0, -out.y)
	var ahead := Vector3(0.7071, 0, 0.7071)
	var base := _gully_lie(here, 0.8)
	var standing := []
	for q: Array in frames:
		var p := here + out * float(q[0]) + Vector2(-0.7071, 0.7071) * float(q[4])
		var foot := _gully_at(p, maxf(_gully_lie(p, 0.5), base) - 0.1)
		var pts := []
		for k in range(9):
			var u := k / 8.0
			# Out from the turn of the bilge, then in again toward the head.
			var x := 0.55 * sin(u * PI * 0.9) - float(q[2]) * u * u
			pts.append(foot + side * x + Vector3(0, float(q[1]) * u - 0.35, 0) + ahead * 0.25 * u)
		standing.append(pts)
		var size := Vector2(q[3], float(q[3]) * 0.85)
		sweep(pts, side, size, size * 0.72, PALE_TIMBER * lerpf(0.84, 1.04, dice(q[0], q[1])))
		_snapped(pts[8], (pts[8] - pts[7]).normalized(), float(q[3]) * 0.34, 0.5)
		for k in range(5):
			var at := p + Vector2(rng.randfn(0.0, 0.35), rng.randfn(0.0, 0.35))
			if b.lerp_field(b.sd_walk, at.x, at.y) > 0.7:
				var big := rng.randf_range(0.22, 0.42)
				var stone := Vector3(big, big * 0.7, big * 0.85)
				SHORE.stone(st, _gully_at(at, _gully_top(at)), stone, BOULDER, rng, 3)
	_wreck_stack(standing, out, ahead)
	for row in range(strakes):
		_wreck_strake(standing, row, strakes, ahead)
	_wreck_lintel(standing[0], side, ahead)
	_wreck_trophies(standing, out, ahead)


## Balks, a yard and deck planks thrown against the back of the post to hold it up.
func _wreck_stack(standing: Array, out: Vector2, ahead: Vector3) -> void:
	var here := _gully_plan(Vector3.ZERO)
	# [metres out, height it leans at, thickness, how far it runs on past, along the lane]
	for q: Array in [
		[4.3, 5.1, 0.34, 0.9, 0.9],
		[3.4, 5.9, 0.26, 0.5, 1.3],
		[2.6, 4.1, 0.38, 0.7, 0.7],
		[3.9, 3.3, 0.3, 1.3, 1.1],
		[1.7, 4.9, 0.24, 0.4, 1.5]
	]:
		var p := here + out * float(q[0]) + Vector2(-0.7071, 0.7071) * float(q[4])
		var foot := _gully_at(p, _gully_top(p) - 0.2)
		var on := _wreck_on(standing[0], q[1]) - ahead * 0.55
		var way := (on - foot).normalized()
		var tip := on + way * float(q[3])
		var tone := PALE_TIMBER * lerpf(0.62, 0.92, dice(q[0], q[2]))
		var size := Vector2(q[2], float(q[2]) * 0.8)
		sweep([foot, foot.lerp(tip, 0.5) - Vector3(0, 0.08, 0), tip], ahead, size, size * 0.9, tone)
		_snapped(tip, way, float(q[2]) * 0.4, 0.35)


## What is left of the beam that lay across: a stump lashed under the post's head, broken
## off over the lane high above him, its ropes swinging.
func _wreck_lintel(post: Array, side: Vector3, ahead: Vector3) -> void:
	var high: float = (post[8].y - post[0].y) * 0.89
	var seat := _wreck_on(post, high) + ahead * 0.55
	var inner := seat - side * 1.9 - Vector3(0, 0.42, 0)
	var outer := seat + side * 0.34 + Vector3(0, 0.07, 0)
	var size := Vector2(0.5, 0.44)
	sweep([outer, seat, inner], ahead, size, size, PALE_TIMBER * 0.97)
	_snapped(inner, (inner - seat).normalized(), 0.2, 0.75)
	for k in range(4):
		_loop_round(seat + Vector3(0, 0.1 * k - 0.16, 0) - ahead * 0.25, Vector2(0.4, 0.5), 0.05)
	# Two ropes' ends, one with a pair threaded on it, both clear of his head.
	for q: Array in [[0.42, 2.7], [0.85, 1.3]]:
		var from := seat.lerp(inner, q[0]) + Vector3(0, 0.2, 0) + ahead * 0.27
		var floor_y := (_gully_at(_gully_plan(from), b.h_at(210.0, 162.0))).y + HEADROOM + 0.15
		var low := maxf(from.y - float(q[1]), floor_y)
		var end := Vector3(from.x, low, from.z) + side * 0.12
		SHORE.tube(st, [from, from.lerp(end, 0.5), end], [0.05, 0.05, 0.065], ROPE * 1.25, 6)
		if q[0] < 0.5:
			_gully_skull(from.lerp(end, 0.55), 1.9, 0.25, 0.3, true)
			_gully_skull(from.lerp(end, 0.93), 1.45, -0.5, -0.45, false)


## Where a frame is at a height over its foot.
func _wreck_on(pts: Array, h: float) -> Vector3:
	for k in range(pts.size() - 1):
		var lo: float = pts[k].y - pts[0].y - 0.35
		var hi: float = pts[k + 1].y - pts[0].y - 0.35
		if h <= hi:
			return (pts[k] as Vector3).lerp(pts[k + 1], clampf((h - lo) / (hi - lo), 0.0, 1.0))
	return pts[-1]


## One plank of her side, lapped on the one under it, torn off short of the frames' ends.
func _wreck_strake(standing: Array, row: int, strakes: int, ahead: Vector3) -> void:
	var h := 0.2 + 0.3 * row
	var run := []
	for k in range(standing.size()):
		run.append(_wreck_on(standing[k], h) + ahead * (0.22 + 0.012 * row))
	# The upper ones have gone furthest at the outer end.
	var luck := dice(row, strakes, 4.0)
	var reach := (run.size() - 1) * clampf(1.05 - 0.55 * pow(float(row) / strakes, 1.5), 0.3, 1.0)
	reach = clampf(reach + luck - 0.5, 1.2, run.size() - 1.0)
	var line := []
	for k in range(7):
		var f := reach * k / 6.0
		var i := mini(int(f), run.size() - 2)
		line.append((run[i] as Vector3).lerp(run[i + 1], f - i))
	line[0] += (line[0] - line[1]) * 0.35 * luck
	var tone := WET_OAK.lerp(PALE_TIMBER, 0.6 + 0.4 * dice(row, 3.0))
	if row == 2:
		tone = _painted(tone, MADDER * 1.3, 0.13 * row, 1.0, row * 0.09)
	var size := Vector2(0.325, 0.06)
	sweep(line, Vector3.UP, size, size, tone)
	var half := Vector3(0, 0.15, 0)
	for q: Array in [[line[6], line[5]], [line[0], line[1]]]:
		var way: Vector3 = (q[0] - q[1]).normalized()
		_tear(q[0] - half, q[0] + half, way, ahead, 0.55, tone)


## What she has set there: the drowned on pegs driven into the post, on the heads of the
## frames and dropped at the foot, a crab's shell and weed.
func _wreck_trophies(standing: Array, out: Vector2, ahead: Vector3) -> void:
	var side := Vector3(out.x, 0, -out.y)
	# [height up the post, out from it, peg, size, turned, tipped, jaw on]
	for q: Array in [
		[2.35, 0.3, 0.5, 2.0, 0.15, -0.2, true],
		[2.95, 0.75, 0.75, 1.5, 0.5, 0.35, false],
		[3.3, -0.1, 0.45, 1.7, -0.35, 0.15, false]
	]:
		var root := _wreck_on(standing[0], q[0]) + ahead * 0.3 + side * 0.15
		var end := root + ahead * float(q[2]) + side * float(q[1]) + Vector3(0, 0.34, 0)
		round_wood([root, root.lerp(end, 0.6), end], [0.1, 0.08, 0.06], PALE_TIMBER * 0.8, 6)
		var at := end + Vector3(0, 0.06 * float(q[3]), 0)
		_gully_skull(at, q[3], q[4], q[5], q[6])
	# Jammed down on a broken frame.
	_gully_skull(standing[2][8] + Vector3(0, 0.26, 0) + ahead * 0.08, 1.85, 0.3, 0.22, true)
	# Fallen: these lie where they rolled.
	var here := _gully_plan(Vector3.ZERO) + Vector2(0.7071, -0.7071) * 1.0
	for q: Array in [[0.5, 0.2, 1.6, 0.9], [0.95, 0.35, 1.3, -0.6], [2.5, 0.1, 1.75, 1.2]]:
		var p := here + out * float(q[0]) + Vector2(0.7071, -0.7071) * float(q[1])
		var at := _gully_at(p, _gully_top(p) + 0.09 * float(q[2]))
		_gully_skull(at, q[2], 0.4 - float(q[0]) * 0.5, q[3], false)
	_gully_weed(_wreck_on(standing[1], 2.6) + ahead * 0.3, 1.7, 6)
	if standing.size() > 3:
		var hung := _wreck_on(standing[1], 1.35).lerp(_wreck_on(standing[2], 1.35), 0.45)
		var turn := Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.BACK, 0.18)
		turn = turn * Basis(Vector3.RIGHT, 1.1)
		_gully_shell(Transform3D(turn, hung + ahead * 0.34), 0.9)


## One of the drowned, his face tipped up to the camera: a brow over two black sockets,
## the nose gone, and the jaw too unless `jaw`. `at` is the middle of it, `size` 1 a man's own.
func _gully_skull(at: Vector3, size: float, turned: float, tipped: float, jaw: bool) -> void:
	var turn := Basis(Vector3.UP, PI * 0.25 + turned) * Basis(Vector3.BACK, tipped)
	turn = turn * Basis(Vector3.RIGHT, -0.35)
	var round_it := [-3.14, -2.2, -1.55, -1.15, -0.85, -0.62, -0.4, -0.2, 0.0]
	for k in range(7, -1, -1):
		round_it.append(-round_it[k])
	var shade := rng.randf_range(0.72, 0.98)
	var grid := []
	for i in range(13):
		var h := lerpf(0.155, -0.145, i / 12.0)
		var row := []
		for a: float in round_it:
			# Round above, drawn in under the cheeks to the chin.
			var r := 0.125 * sqrt(maxf(1.0 - pow(maxf(h - 0.02, 0.0) / 0.137, 2.0), 0.0))
			r *= 1.0 - 0.38 * smoothstep(0.0, -0.1, h) * (1.0 if absf(a) < 1.7 else 1.6)
			var socket := exp(-pow((absf(a) - 0.44) / 0.27, 4.0) - pow((h - 0.015) / 0.036, 4.0))
			var nose := exp(-pow(a / 0.17, 2.0) - pow((h + 0.045) / 0.02, 2.0))
			var bite := exp(-pow((h + 0.098) / 0.009, 2.0)) * smoothstep(0.9, 0.6, absf(a))
			var dark := clampf(socket * 1.3 + nose + bite * 0.8, 0.0, 1.0)
			var deep := r - 0.035 * socket
			var out := Vector3(sin(a) * 0.92, 0, cos(a) * (1.15 if absf(a) > 1.5 else 1.0))
			var tone := (WHALE * shade * (1.0 + 1.1 * minf(h, 0.0))).lerp(WHALE_PIT * 0.5, dark)
			tone.a = SHORE.WORN
			var n := (out + Vector3(0, h * 7.0, 0)).normalized()
			row.append([at + turn * (out * deep + Vector3(0, h, 0)) * size, turn * n, tone])
		grid.append(row)
	for i in range(12 if jaw else 9):
		for k in range(round_it.size() - 1):
			if not jaw and i == 8 and k % 3 == 1:
				continue  # teeth gone
			SHORE.face(st, [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]])


## A crab's empty back, `r` across its half, its dome along local y and its face along
## -z: a shield broadest in front, notched there, a groove down each side of the back,
## and the stubs its legs and claws came off.
func _gully_shell(at: Transform3D, r: float) -> void:
	var around := 80
	var skin := func(v: float, a: float) -> Vector3:
		var front := maxf(-sin(a), 0.0)
		var edge := 1.0 + 0.1 * pow(absf(cos(a)), 3.0)
		if sin(a) < 0.25 and absf(cos(a)) > 0.2:
			edge += 0.11 * smoothstep(0.93, 1.0, v) * sin(a * 20.0)  # its teeth
		if front > 0.0 and absf(cos(a)) < 0.2:
			edge -= 0.1 * pow(v, 6.0)
		var x := cos(a) * v * 1.25 * edge
		var z := sin(a) * v * (0.72 if sin(a) < 0.0 else 0.92) * edge
		var dome := 0.5 * pow(maxf(0.0, 1.0 - pow(v, 2.6)), 0.6)
		dome -= 0.1 * exp(-pow((absf(x) - 0.36 - 0.18 * z) * 10.0, 2.0)) * (1.0 - v)
		return at * (Vector3(x, dome, z) * r)
	var grid := []
	for i in range(8):
		var row := []
		for k in range(around + 1):
			var v: float = [0.02, 0.2, 0.4, 0.58, 0.74, 0.86, 0.94, 1.0][i]
			var a := TAU * k / around
			var du: Vector3 = skin.call(minf(v + 0.03, 1.0), a) - skin.call(v - 0.03, a)
			var dv: Vector3 = skin.call(v, a + 0.04) - skin.call(v, a - 0.04)
			var n := du.cross(dv).normalized()
			if n.dot(at.basis.y) < 0.0:
				n = -n
			var groove := exp(-pow((absf(cos(a) * v * 1.25) - 0.36) * 9.0, 2.0)) * (1.0 - v)
			var tone := Color(0.27, 0.155, 0.095).lerp(Color(0.46, 0.37, 0.25), pow(v, 7.0))
			tone = tone.lerp(Color(0.06, 0.03, 0.025), 0.8 * groove)
			tone.a = SHORE.WORN
			row.append([skin.call(v, a), n, tone])
		grid.append(row)
	for i in range(7):
		for k in range(around):
			SHORE.face(st, [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]])
	for s: float in [-1.0, 1.0]:
		# [angle round it, length, thickness, droop]: a claw's arm and four legs.
		for q: Array in [
			[-0.75, 0.55, 0.17, 0.3],
			[-0.05, 0.75, 0.11, 0.5],
			[0.28, 0.62, 0.11, 0.6],
			[0.6, 0.7, 0.1, 0.7],
			[0.95, 0.42, 0.09, 0.8]
		]:
			var way := Vector3(s * cos(q[0]), 0.0, sin(q[0]))
			var root := Vector3(way.x * 1.1, -0.04, way.z * 0.8)
			var knee := root + way * float(q[1]) * 0.6 + Vector3(0, 0.12, 0)
			var end := knee + way * float(q[1]) * 0.5 + Vector3(0, -0.1, float(q[3]) * 0.3)
			SHORE.tube(
				st,
				[at * (root * r), at * (knee * r), at * (end * r)],
				[float(q[2]) * r, float(q[2]) * r * 1.1, float(q[2]) * r * 0.5],
				Color(0.3, 0.2, 0.125, SHORE.WORN),
				7
			)


func _solids_wreck_door(node: Node3D) -> void:
	_wreck_solid(node, Vector2(-0.7071, -0.7071), 4.6)


func _solids_wreck_door_low(node: Node3D) -> void:
	_wreck_solid(node, Vector2(0.7071, 0.7071), 3.7)


func _wreck_solid(node: Node3D, out: Vector2, long: float) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(long, 2.6, 0.7)
	var mid := _gully_plan(Vector3.ZERO) + out * (long * 0.5 - 0.1)
	var at := _gully_at(mid, _gully_lie(mid) + 1.1)
	_solid(node, box, Transform3D(Basis(Vector3.UP, PI * 0.25), at))
