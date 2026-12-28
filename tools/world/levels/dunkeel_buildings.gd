extends "res://tools/world/levels/dunkeel_piece.gd"
## Dunkeel's buildings (World & Levels tool, not shipped): drystone houses under
## slate with every shutter pulled to, the gate at the bridge's end, the
## constable's tower house, the open forge, the parapet and the ember mine's iron
## door. References: docs/art/inspiration/2026-12-26-act2-dunkeel and
## docs/art/inspiration/reference/act2-slieve-morne.md. Original work.

# --- houses -------------------------------------------------------------------


func house(holder: Node, c: Dictionary) -> void:
	begin(c["pos"], c["face"])
	var a: float = c["size"][0] * 0.5
	var w: float = c["size"][1] * 0.5
	var eaves: float = c["eaves"]
	var warm: bool = c["slits"] > 0
	var tone := vary(RUBBLE, 0.12)
	var tall := eaves > 4.0
	var hatch: bool = c["id"] == "chandlery"
	var win := "slit" if warm else "shut"
	var left := [-a * 0.66, -a * 0.66 + 0.95, [[1.0, 1.85, "hatch" if hatch else win]]]
	if hatch:
		left = [-a * 0.7, -a * 0.7 + 1.7, [[0.95, 1.95, "hatch"]]]
	var door := [-0.1, 0.95, [[-0.6, 1.95, "door" if warm else "cold_door"]]]
	var right := [a * 0.56, a * 0.56 + 0.8, [[1.05, 1.8, win if c["slits"] > 1 else "shut"]]]
	if tall:
		left[2].append([eaves - 1.5, eaves - 0.65, win])
		right[2].append([eaves - 1.5, eaves - 0.65, "slit" if warm else "shut"])
	pierced(-a, a, -1.2, eaves, w, tone, [left, door, right])
	KIT.quad(
		st,
		Vector3(-a, -1.2, -w),
		Vector3(a, -1.2, -w),
		Vector3(a, eaves, -w),
		Vector3(-a, eaves, -w),
		tone,
		Vector3.FORWARD
	)
	var rise := w * 1.02
	for s in [-1.0, 1.0]:
		var x: float = a * s
		var out := Vector3(s, 0, 0)
		KIT.quad(
			st,
			Vector3(x, -1.2, -w),
			Vector3(x, -1.2, w),
			Vector3(x, eaves, w),
			Vector3(x, eaves, -w),
			tone,
			out
		)
		KIT.tri(
			st, Vector3(x, eaves, -w), Vector3(x, eaves, w), Vector3(x, eaves + rise, 0), tone, out
		)
	_roof(a, w, eaves, rise)
	# Big stones at the foot and a long one at each corner.
	for k in range(int(a * 3.4)):
		var x := lerpf(-a, a, (k + 0.5) / int(a * 3.4))
		if absf(x - 0.42) > 0.8:
			KIT.rock(st, on_ground(x, w + 0.08, 0.05), Vector3(0.34, 0.24, 0.24), BLOCK, rng)
	for s in [-1.0, 1.0]:
		for k in range(int(eaves / 0.62)):
			var long := 0.62 if k % 2 else 0.38
			box(
				Vector3(s * (a - long * 0.5 + 0.03), 0.2 + k * 0.62, w - 0.1),
				Vector3(long, 0.3, 0.28),
				vary(BLOCK, 0.15)
			)
	var chimney := -a + 0.55
	KIT.column(
		st,
		Transform3D(),
		chimney - 0.5,
		chimney + 0.4,
		-0.45,
		0.45,
		eaves,
		eaves + rise + 0.9,
		eaves + rise + 0.9,
		tone,
		BLOCK
	)
	box(Vector3(chimney - 0.05, eaves + rise + 0.95, 0), Vector3(1.1, 0.14, 1.1), BLOCK)
	if c["smoke"]:
		source("smoke", Vector3(chimney - 0.05, eaves + rise + 1.2, 0))
	_doorway(w, warm)
	finish(
		holder,
		"House_%s" % c["id"],
		box_shape(Vector3(a * 2.0, 6.0, w * 2.0)),
		Transform3D(Basis(), Vector3(0, 2.4, 0))
	)


## Slates on both slopes with a thick edge, a stone ridge, snow slipping off the
## eaves and the ice it leaves.
func _roof(a: float, w: float, eaves: float, rise: float) -> void:
	var over := 0.36
	var ax := a + 0.24
	var drop := rise * over / w
	var n := maxi(int(ax * 2.0 / 1.1), 4)
	var sag := func(t: float) -> float: return -0.16 * sin(PI * t) - 0.05 * sin(t * 11.0 + a)
	for s in [-1.0, 1.0]:
		for k in range(n):
			var t0 := float(k) / n
			var t1 := float(k + 1) / n
			var x0 := lerpf(-ax, ax, t0)
			var x1 := lerpf(-ax, ax, t1)
			var e0 := Vector3(x0, eaves - drop + 0.1 + sag.call(t0) * 0.4, s * (w + over))
			var e1 := Vector3(x1, eaves - drop + 0.1 + sag.call(t1) * 0.4, s * (w + over))
			var r0 := Vector3(x0, eaves + rise + 0.12 + sag.call(t0), 0)
			var r1 := Vector3(x1, eaves + rise + 0.12 + sag.call(t1), 0)
			KIT.quad(st, e0, e1, r1, r0, SLATE, Vector3(0, 1, s))
			var under := Vector3(0, -0.14, 0)
			KIT.quad(
				st, e0, e1, e1 + under, e0 + under, SLATE * Color(1, 1, 1, 0), Vector3(0, 0, s)
			)
	for s in [-1.0, 1.0]:
		var x: float = s * ax
		for q in [-1.0, 1.0]:
			KIT.beam(
				st,
				Vector3(x, eaves - drop + 0.02, q * (w + over)),
				Vector3(x, eaves + rise + 0.04, 0),
				0.16,
				GREY_OAK
			)
	for k in range(int(ax * 2.0 / 0.5)):
		var x := -ax + 0.25 + k * 0.5
		box(
			Vector3(x, eaves + rise + 0.16 + sag.call((x + ax) / (ax * 2.0)), 0),
			Vector3(0.48, 0.16, 0.34),
			vary(BLOCK, 0.12)
		)
	var lip := Vector3(0, eaves - drop + 0.1, w + over)
	snow_roll(lip + Vector3(-ax, 0.03, -0.05), lip + Vector3(ax, 0.03, -0.05), 0.2)
	icicles(lip + Vector3(-ax, -0.12, 0), lip + Vector3(ax, -0.12, 0), 5.0, 0.6)
	# Rafter ends under the eaves.
	for k in range(int(ax * 2.0 / 0.8)):
		var x := -a + 0.3 + k * 0.8
		KIT.beam(
			st,
			Vector3(x, eaves + 0.05, w - 0.1),
			Vector3(x, eaves - drop + 0.0, w + over - 0.05),
			0.1,
			OAK
		)


func _doorway(w: float, warm: bool) -> void:
	for k in range(2):
		box(
			on_ground(0.42 + rng.randf_range(-0.1, 0.1), w + 0.35 + k * 0.6, 0.02),
			Vector3(1.4 - k * 0.2, 0.18, 0.62),
			BLOCK,
			rng.randf_range(-0.12, 0.12)
		)
	if warm:
		var hook := Vector3(1.42, 2.3, w + 0.42)
		KIT.beam(st, Vector3(1.42, 2.3, w - 0.05), hook, 0.05, IRON)
		lantern(hook, "door_lamp")
	else:
		# Snow has drifted against a door nobody opens.
		for k in range(5):
			KIT.rock(
				st, on_ground(-0.2 + k * 0.32, w + 0.25, 0.05), Vector3(0.4, 0.3, 0.42), SNOW, rng
			)


# --- the gate -----------------------------------------------------------------


func gatehouse(holder: Node, id: String, pos: Array) -> void:
	## Two drums on the gorge's lip and a timber fighting-gallery between them, the
	## portcullis hauled up. The right-hand drum has lost its top: a whole one would
	## hide the hero for eight metres of the lane behind it. The way through is open
	## to the sky and lies along the camera's line.
	begin_out(pos, 10.0)
	_drum(-4.4, 2.45, 7.6, 3)
	_drum(4.5, 2.3, 2.9, 11)
	for s in [-1.0, 1.0]:
		KIT.beam(st, Vector3(s * 1.95, -0.6, 0.6), Vector3(s * 1.95, 5.0, 0.6), 0.34, OAK)
		KIT.beam(st, Vector3(s * 1.95, -0.6, -0.6), Vector3(s * 1.95, 5.0, -0.6), 0.34, OAK)
		KIT.beam(st, Vector3(s * 1.95, 2.8, 0.6), Vector3(s * 0.9, 4.0, 0.6), 0.2, OAK)
	# The gallery: planked breast, a slit, a snowed pent roof.
	for z in [0.75, -0.75]:
		KIT.beam(st, Vector3(-2.3, 4.05, z), Vector3(2.3, 4.05, z), 0.26, OAK)
	for k in range(13):
		var x := -2.05 + k * 0.342
		var slit: bool = k in [4, 5, 6, 7, 8]
		box(Vector3(x, 4.3, 0.86), Vector3(0.32, 0.5, 0.07), vary(OAK))
		if slit:
			box(Vector3(x, 4.85, 0.86), Vector3(0.32, 0.3, 0.07), vary(OAK))
		else:
			box(Vector3(x, 4.7, 0.86), Vector3(0.32, 0.6, 0.07), vary(OAK))
	KIT.quad(
		glow(),
		Vector3(-0.85, 4.35, 0.78),
		Vector3(0.85, 4.35, 0.78),
		Vector3(0.85, 4.85, 0.78),
		Vector3(-0.85, 4.85, 0.78),
		PANE_HOT,
		Vector3.BACK
	)
	source("slit", Vector3(0, 4.62, 1.0))
	# No roof on it: one would hide the hero stepping into the yard.
	KIT.beam(st, Vector3(-2.3, 5.02, 0.86), Vector3(2.3, 5.02, 0.86), 0.14, OAK)
	KIT.beam(st, Vector3(-2.3, 4.75, -0.75), Vector3(2.3, 4.75, -0.75), 0.1, OAK)
	snow_roll(Vector3(-2.2, 5.1, 0.86), Vector3(2.2, 5.1, 0.86), 0.16)
	icicles(Vector3(-2.3, 3.95, 0.92), Vector3(2.3, 3.95, 0.92), 5.0, 0.4)
	# The portcullis, hauled up under the gallery.
	for k in range(8):
		var x := -1.55 + k * 0.443
		KIT.beam(st, Vector3(x, 3.3, 0.2), Vector3(x, 4.7, 0.2), 0.08, IRON)
		KIT.cone(st, Transform3D(), Vector3(x, 3.3, 0.2), 0.08, -0.24, 4, IRON)
	for y in [3.55, 3.95]:
		KIT.beam(st, Vector3(-1.75, y, 0.2), Vector3(1.75, y, 0.2), 0.09, IRON)
	# On the town side: hung before him it lit the hero as brightly as the ground.
	lantern(Vector3(1.6, 2.66, -1.3), "gate lantern")
	KIT.beam(st, Vector3(1.6, 2.66, -0.6), Vector3(1.6, 2.66, -1.35), 0.06, IRON)
	for s in [-1.0, 1.0]:
		_chain(Vector3(s * 1.8, 4.3, 0.95), Vector3(s * 1.65, 1.05, 5.6), 0.5)
	# The gate's cresset stands on the taller drum.
	_cresset(Vector3(-4.4, 8.0, 0.9))
	source("cresset", Vector3(-4.4, 9.1, 0.9))
	var node := finish(holder, "LM_%s" % id)
	for q in [["Left", -4.4, 2.4], ["Right", 4.5, 2.25]]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(q[1], 2.0, 0)
		b.add(node, body, "%sDrum" % q[0])
		var cs := CollisionShape3D.new()
		cs.shape = b.call("_cyl", q[2], 10.0)
		b.add(body, cs, "Shape")


func _drum(x: float, r: float, tall: float, seed_i: int) -> void:
	var t := Transform3D()
	KIT.prism(st, t, Vector3(x, -7.0, 0), r + 0.3, r + 0.25, 5.8, 18, TOWER, BLOCK)
	KIT.prism(st, t, Vector3(x, -1.2, 0), r + 0.25, r, tall + 1.2, 18, TOWER, BLOCK)
	KIT.prism(st, t, Vector3(x, tall - 0.35, 0), r + 0.02, r + 0.24, 0.35, 18, BLOCK, BLOCK)
	for k in range(18):
		var ang := TAU * (k + 0.5) / 18.0
		var out := Vector3(cos(ang), 0, sin(ang))
		var m := Transform3D(
			Basis(out.cross(Vector3.UP), Vector3.UP, -out), Vector3(x, tall, 0) + out * r
		)
		var tooth := 1.05 if k % 3 else 0.42
		if (k + seed_i) % 7 == 0:
			tooth = 0.55
		KIT.column(st, m, -0.45, 0.45, -0.22, 0.24, -0.02, tooth, tooth, TOWER, BLOCK)
	# Arrow loops with a watcher's light behind, looking down the bridge.
	for q in [[1.15, 1.7 if tall < 4.0 else 2.6, true], [1.75, 4.4, false], [0.75, 0.6, false]]:
		if float(q[1]) > tall - 1.0:
			continue
		var ang: float = q[0] if x < 0 else PI - float(q[0])
		var out := Vector3(cos(ang), 0, sin(ang))
		var m := Transform3D(
			Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(x, q[1], 0) + out * (r + 0.1)
		)
		_loop(m, q[2])


## A narrow loop with dressed stones round it.
func _loop(m: Transform3D, hot: bool) -> void:
	var pale := BLOCK * Color(1.2, 1.2, 1.2, 1)
	for e in [-0.25, 0.25]:
		KIT.box(st, m, Vector3(e, 0, 0), Vector3(0.24, 1.35, 0.2), pale)
	KIT.box(st, m, Vector3(0, 0.76, 0), Vector3(0.74, 0.2, 0.22), pale)
	KIT.box(st, m, Vector3(0, -0.76, 0), Vector3(0.84, 0.17, 0.28), pale)
	KIT.box(
		glow() if hot else st,
		m,
		Vector3(0, 0, 0.0),
		Vector3(0.27, 1.32, 0.1),
		PANE_HOT if hot else DARK
	)
	if hot:
		source("loop", m * Vector3(0, 0, 0.25))


func _chain(a: Vector3, c: Vector3, sag: float) -> void:
	var prev := a
	for k in range(1, 25):
		var t := k / 24.0
		var p := a.lerp(c, t) - Vector3(0, sin(PI * t) * sag, 0)
		KIT.beam(st, prev, p, 0.1 if k % 2 else 0.05, RUST)
		prev = p


func _cresset(at: Vector3) -> void:
	KIT.beam(st, at - Vector3(0, 1.0, 0), at + Vector3(0, 0.55, 0), 0.1, IRON)
	for k in range(8):
		var ang := TAU * k / 8.0
		var o := Vector3(cos(ang), 0, sin(ang))
		KIT.beam(
			st, at + o * 0.18 + Vector3(0, 0.5, 0), at + o * 0.42 + Vector3(0, 1.15, 0), 0.045, IRON
		)
		var o2 := Vector3(cos(ang + TAU / 8.0), 0, sin(ang + TAU / 8.0))
		KIT.beam(
			st,
			at + o * 0.34 + Vector3(0, 0.92, 0),
			at + o2 * 0.34 + Vector3(0, 0.92, 0),
			0.04,
			IRON
		)
	for k in range(9):
		KIT.rock(
			glow(),
			(
				at
				+ Vector3(
					rng.randf_range(-0.2, 0.2), 0.75 + rng.randf() * 0.2, rng.randf_range(-0.2, 0.2)
				)
			),
			Vector3(0.12, 0.09, 0.11),
			PANE,
			rng
		)


# --- the constable's tower ----------------------------------------------------


func tower_house(holder: Node, id: String, pos: Array) -> void:
	## A gallowglass constable's tower house, backed against the cliff: battered
	## foot, few and narrow loops, a box over the door to drop stones from,
	## stepped battlements. Turned a little, so its corner leads.
	var a := 4.3
	var c := 4.2
	var top := 13.2
	begin(pos, _swing(pos, 17.0))
	var levels := [[-1.2, 0.85], [2.6, 0.22], [7.6, 0.08], [top, 0.0]]
	for k in range(levels.size() - 1):
		var l0: Array = levels[k]
		var l1: Array = levels[k + 1]
		for f in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var out := Vector3(f[0], 0, f[1])
			var side := Vector3(-f[1], 0, f[0])
			var ext: float = a if f[0] != 0 else c
			var wide: float = c if f[0] != 0 else a
			var p := func(s: float, l: Array) -> Vector3:
				return out * (ext + l[1]) + side * s * (wide + l[1]) + Vector3(0, l[0], 0)
			KIT.quad(
				st, p.call(-1.0, l0), p.call(1.0, l0), p.call(1.0, l1), p.call(-1.0, l1), TOWER, out
			)
	for s in [-1.0, 1.0]:
		for k in range(20):
			var y := 0.2 + k * 0.62
			var grow: float = lerpf(0.72, 0.2, clampf(y / 2.6, 0.0, 1.0)) if y < 2.6 else 0.12
			var long := 0.8 if k % 2 else 0.46
			box(
				Vector3(s * (a + grow - long * 0.5 + 0.03), y, c + grow - 0.16),
				Vector3(long, 0.36, 0.4),
				vary(BLOCK * Color(1.1, 1.1, 1.1, 1), 0.12)
			)
	for q in [
		[-2.5, 3.9, true], [2.3, 4.6, true], [-0.2, 7.4, true], [2.4, 9.4, false], [-2.6, 9.0, true]
	]:
		_loop(Transform3D(Basis(), Vector3(q[0], q[1], c + 0.17)), q[2])
	for q in [[1.4, 5.2, true], [-1.6, 8.6, false]]:
		var m := Transform3D(
			Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), Vector3(a + 0.17, q[1], q[0])
		)
		_loop(m, q[2])
	_tower_door(c)
	KIT.quad(
		st,
		Vector3(-a, top, -c),
		Vector3(a, top, -c),
		Vector3(a, top, c),
		Vector3(-a, top, c),
		BLOCK,
		Vector3.UP
	)
	_battlements(a, c, top)
	# The gallowglass's cloth still hangs, faded woad over undyed.
	for s in [-1.0, 1.0]:
		_banner(Vector3(s * 1.55 - 0.1, 5.4, c + 0.34), 0.95, 2.7, s)
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(a * 2.2, 14.0, c * 2.2)),
		Transform3D(Basis(), Vector3(0, 6.5, 0))
	)


func _swing(pos: Array, deg: float) -> Array:
	var to: Vector2 = (d.OUT as Vector2).rotated(-deg_to_rad(deg))
	return [pos[0] + to.x * 8.0, pos[1] + to.y * 8.0]


func _tower_door(c: float) -> void:
	var z := c + 0.55
	steps(-0.1, 2.6, z + 1.9, z - 0.2, 1.0)
	# A pointed arch of dressed stone round an oak door.
	var spring := 2.5
	for s in [-1.0, 1.0]:
		for k in range(4):
			box(
				Vector3(-0.1 + s * 0.92, 1.18 + k * 0.38, z),
				Vector3(0.42, 0.34, 0.6),
				vary(BLOCK, 0.12)
			)
		for k in range(5):
			var t := (k + 0.5) / 5.0
			var x: float = -0.1 + s * lerpf(0.92, 0.12, t * t)
			var y := spring + 1.05 * sin(t * PI * 0.5)
			box(Vector3(x, y, z), Vector3(0.46, 0.32, 0.6), vary(BLOCK, 0.12))
	KIT.quad(
		st,
		Vector3(-0.95, 0.9, z - 0.12),
		Vector3(0.75, 0.9, z - 0.12),
		Vector3(0.55, 3.3, z - 0.12),
		Vector3(-0.75, 3.3, z - 0.12),
		DARK,
		Vector3.BACK
	)
	for k in range(5):
		var x := -0.74 + k * 0.32
		box(
			Vector3(x, 1.95, z),
			Vector3(0.3, 1.95 + 0.4 * sin(PI * (k + 0.5) / 5.0), 0.08),
			vary(OAK)
		)
	for y in [1.35, 2.3]:
		box(Vector3(-0.1, y, z + 0.06), Vector3(1.6, 0.11, 0.04), IRON)
	for s in [-1.0, 1.0]:
		var hook := Vector3(-0.1 + s * 1.75, 3.05, z + 0.5)
		KIT.beam(st, hook - Vector3(0, 0, 0.7), hook, 0.06, IRON)
		lantern(hook, "tower_lamp" if s > 0 else "small_lamp")
	# The box on corbels above the door.
	for e in [-1.0, -0.33, 0.33, 1.0]:
		KIT.column(
			st, Transform3D(), e - 0.25, e + 0.05, c, c + 0.95, 10.0, 10.8, 10.8, BLOCK, BLOCK
		)
	box(Vector3(-0.1, 11.7, c + 0.5), Vector3(2.7, 1.9, 1.0), TOWER)


func _banner(top: Vector3, wide: float, tall: float, sway: float) -> void:
	KIT.beam(
		st, top + Vector3(-wide * 0.65, 0.05, 0), top + Vector3(wide * 0.65, 0.05, 0), 0.07, OAK
	)
	var rows := 9
	var cols := 5
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / cols
		var v := float(j) / rows
		var ragged := 0.22 * sin(i * 2.4 + sway) if j == rows else 0.0
		return (
			top
			+ Vector3(
				(u - 0.5) * wide + 0.05 * sin(v * 4.0 + sway),
				-tall * v + ragged,
				0.07 * sin(u * 7.0 + v * 3.0 + sway) * (0.4 + v)
			)
		)
	for j in range(rows):
		for i in range(cols):
			var edge: bool = i == 0 or i == cols - 1
			var col := Color(0.3, 0.275, 0.23, 0.1) if edge else Color(0.075, 0.115, 0.2, 0.1)
			KIT.quad(
				st,
				at.call(i, j),
				at.call(i + 1, j),
				at.call(i + 1, j + 1),
				at.call(i, j + 1),
				vary(col, 0.1),
				Vector3.BACK
			)


## Irish battlements: each merlon steps up in the middle.
func _battlements(a: float, c: float, top: float) -> void:
	for f in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		var out := Vector3(f[0], 0, f[1])
		var side := Vector3(-f[1], 0, f[0])
		var ext: float = a if f[0] != 0 else c
		var wide: float = c if f[0] != 0 else a
		var m := Transform3D(Basis(side, Vector3.UP, out), out * ext + Vector3(0, top, 0))
		KIT.column(st, m, -wide, wide, -0.42, 0.06, -0.1, 0.62, 0.62, TOWER, BLOCK)
		for k in range(3):
			var u := lerpf(-wide, wide, (k + 0.5) / 3.0)
			KIT.column(st, m, u - 0.8, u + 0.8, -0.42, 0.06, 0.6, 1.15, 1.15, TOWER, BLOCK)
			if rng.randf() > 0.15:
				KIT.column(st, m, u - 0.38, u + 0.38, -0.42, 0.06, 1.1, 1.72, 1.72, TOWER, BLOCK)


# --- the forge ----------------------------------------------------------------


func forge(holder: Node, id: String, pos: Array) -> void:
	## An open-fronted smithy under a slate lean-to, its back to the cliff.
	begin(pos, _swing(pos, -14.0))
	var a := 2.9
	var z0 := -1.9
	var z1 := 1.7
	KIT.column(st, Transform3D(), -a, a, z0 - 0.5, z0, -1.0, 4.1, 4.1, RUBBLE, BLOCK)
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(s * a, 0, 0)),
			z0,
			0.4,
			-0.25,
			0.25,
			-1.0,
			3.9,
			3.0,
			RUBBLE,
			BLOCK
		)
		KIT.beam(
			st, on_ground(s * (a - 0.1), z1, -0.3), Vector3(s * (a - 0.1), 2.55, z1), 0.24, OAK
		)
	KIT.beam(st, Vector3(-a - 0.2, 2.6, z1), Vector3(a + 0.2, 2.6, z1), 0.24, OAK)
	# The roof stops short, so the camera sees the hearth.
	var e := [Vector3(-a - 0.3, 3.75, -0.5), Vector3(a + 0.3, 3.75, -0.5)]
	var r := [Vector3(-a - 0.3, 4.5, z0 - 0.6), Vector3(a + 0.3, 4.5, z0 - 0.6)]
	KIT.quad(st, e[0], e[1], r[1], r[0], SLATE, Vector3(0, 1, 0.3))
	KIT.quad(
		st, e[0], e[1], e[1] - Vector3(0, 0.14, 0), e[0] - Vector3(0, 0.14, 0), OAK, Vector3.BACK
	)
	for k in range(7):
		var x := lerpf(-a, a, k / 6.0)
		KIT.beam(st, Vector3(x, 2.65, z1 + 0.15), Vector3(x, 3.75, -0.55), 0.11, vary(GREY_OAK))
	icicles(e[0] - Vector3(0, 0.1, 0), e[1] - Vector3(0, 0.1, 0), 4.0, 0.5)
	# Hearth: a stone bed of coals under a hood, bellows beside it.
	KIT.column(st, Transform3D(), -1.0, 1.0, z0, z0 + 1.3, -0.4, 0.85, 0.85, RUBBLE, BLOCK)
	for k in range(26):
		KIT.rock(
			glow(),
			Vector3(
				rng.randf_range(-0.6, 0.6),
				0.9 + rng.randf() * 0.12,
				z0 + rng.randf_range(0.35, 1.0)
			),
			Vector3(0.13, 0.09, 0.12),
			PANE if k % 3 else PANE_HOT,
			rng
		)
	KIT.quad(
		st,
		Vector3(-1.1, 2.3, z0 + 1.1),
		Vector3(1.1, 2.3, z0 + 1.1),
		Vector3(0.45, 3.8, z0 + 0.3),
		Vector3(-0.45, 3.8, z0 + 0.3),
		RUBBLE,
		Vector3(0, 0.3, 1)
	)
	KIT.beam(st, Vector3(-1.15, 2.26, z0 + 1.1), Vector3(1.15, 2.26, z0 + 1.1), 0.2, OAK)
	box(Vector3(1.8, 0.75, z0 + 0.8), Vector3(0.75, 0.4, 1.1), swept(OAK), 0.3)
	KIT.beam(st, Vector3(1.55, 0.8, z0 + 0.6), Vector3(0.9, 0.9, z0 + 0.6), 0.1, IRON)
	for k in range(6):
		var x := -2.6 + k * 0.24
		KIT.beam(
			st,
			Vector3(x, 0.0, z0 + 0.5),
			Vector3(x, 1.5 + 0.1 * (k % 3), z0 + 0.1),
			0.05,
			swept(OAK)
		)
		KIT.beam(
			st,
			Vector3(x - 0.16, 1.45 + 0.1 * (k % 3), z0 + 0.14),
			Vector3(x + 0.16, 1.4 + 0.1 * (k % 3), z0 + 0.16),
			0.06,
			swept(IRON)
		)
	KIT.column(st, Transform3D(), -0.55, 0.55, z0 - 0.7, z0, 3.6, 6.0, 6.0, RUBBLE, BLOCK)
	source("forge", Vector3(0, 0.95, z0 + 0.7))
	source("smoke", Vector3(0, 6.2, z0 - 0.35))
	finish(
		holder,
		"LM_%s" % id,
		box_shape(Vector3(a * 2.0, 4.0, 2.4)),
		Transform3D(Basis(), Vector3(0, 1.8, -1.2))
	)


# --- walls --------------------------------------------------------------------


## The parapet on the gorge's lip: a rubble wall with a cope of flat stones, a
## little tumbled, following the ground.
func parapet(holder: Node, w: Array, i: int) -> void:
	var a := Vector2(w[0], w[1])
	var c := Vector2(w[2], w[3])
	var tall: float = w[4]
	var mid := (a + c) * 0.5
	var len_m := a.distance_to(c)
	var out := Vector2((c - a).y, -(c - a).x).normalized()
	begin([mid.x, mid.y], [mid.x + out.x, mid.y + out.y])
	var n := maxi(int(len_m / 0.8), 2)
	for k in range(n):
		var x0 := lerpf(-len_m * 0.5, len_m * 0.5, float(k) / n)
		var x1 := lerpf(-len_m * 0.5, len_m * 0.5, float(k + 1) / n)
		var dip := (
			1.0
			- (
				0.3
				* smoothstep(
					0.5, 0.8, float(b.noise2.get_noise_2d((mid.x + x0) * 3.0, mid.y * 3.0)) + 0.4
				)
			)
		)
		var y0 := ground(x0, 0)
		var y1 := ground(x1, 0)
		KIT.column(
			st,
			Transform3D(),
			x0,
			x1 + 0.02,
			-0.3,
			0.3,
			minf(y0, y1) - 0.6,
			y0 + tall * dip,
			y1 + tall * dip,
			RUBBLE,
			BLOCK
		)
		if rng.randf() < 0.9:
			box(
				Vector3(
					(x0 + x1) * 0.5,
					(y0 + y1) * 0.5 + tall * dip + 0.07,
					rng.randf_range(-0.05, 0.05)
				),
				Vector3((x1 - x0) * rng.randf_range(0.8, 0.98), 0.16, 0.78),
				vary(BLOCK, 0.15),
				rng.randf_range(-0.06, 0.06)
			)
	finish(
		holder,
		"Wall_%02d" % i,
		box_shape(Vector3(len_m, tall + 1.2, 0.6)),
		Transform3D(Basis(), Vector3(0, tall * 0.4, 0))
	)


# --- the mine door ------------------------------------------------------------


func adit(holder: Node, id: String, pos: Array) -> void:
	## The way into the ember mine: a stone portal in the cliff, one leaf of the
	## iron door standing open on the dark. The bars are on this side.
	begin_out(pos)
	var z := 0.4
	for s in [-1.0, 1.0]:
		KIT.column(
			st,
			Transform3D(),
			minf(s * 1.75, s * 3.1),
			maxf(s * 1.75, s * 3.1),
			z - 3.4,
			z,
			-1.0,
			4.3,
			4.3,
			TOWER,
			BLOCK
		)
		for k in range(8):
			var long := 0.75 if k % 2 else 0.45
			box(
				Vector3(s * (1.75 + long * 0.5 - 0.06), 0.2 + k * 0.5, z + 0.04),
				Vector3(long, 0.42, 0.3),
				vary(BLOCK * Color(1.15, 1.15, 1.15, 1), 0.12)
			)
		KIT.beam(st, Vector3(s * 1.55, -0.2, z - 0.7), Vector3(s * 1.4, 3.1, z - 0.7), 0.34, OAK)
	KIT.column(st, Transform3D(), -3.1, 3.1, z - 3.4, z, 3.3, 4.7, 4.7, TOWER, BLOCK)
	box(Vector3(0, 3.42, z + 0.05), Vector3(4.4, 0.55, 0.35), BLOCK * Color(1.15, 1.15, 1.15, 1))
	KIT.beam(st, Vector3(-1.75, 3.1, z - 0.7), Vector3(1.75, 3.1, z - 0.7), 0.36, OAK)
	# Fallen rock lies on the portal, so it sits in the cliff and not against it.
	for k in range(15):
		boulder(
			Vector3(rng.randf_range(-3.0, 3.0), 4.75, z - rng.randf_range(0.5, 3.4)),
			Vector3(0.8, 0.6, 0.7) * rng.randf_range(0.6, 1.4),
			ROCK
		)
	icicles(Vector3(-2.0, 3.15, z + 0.2), Vector3(2.0, 3.15, z + 0.2), 5.0, 0.7)
	# The dark behind.
	KIT.quad(
		st,
		Vector3(-1.75, -0.2, z - 3.0),
		Vector3(1.75, -0.2, z - 3.0),
		Vector3(1.75, 3.4, z - 3.0),
		Vector3(-1.75, 3.4, z - 3.0),
		DARK,
		Vector3.BACK
	)
	# Door leaves: riveted iron on oak, one shut, one thrown back.
	_leaf(Transform3D(Basis(), Vector3(-1.7, 0, z - 0.35)), 1.7)
	_leaf(Transform3D(Basis(Vector3.UP, deg_to_rad(-62.0)), Vector3(1.7, 0, z - 0.2)), -1.7)
	for s in [-1.0, 1.0]:
		var hook := Vector3(s * 2.4, 3.0, z + 0.75)
		KIT.beam(st, hook - Vector3(0, 0, 0.8), hook, 0.07, IRON)
		lantern(hook, "adit lamp" if s < 0 else "small_lamp")
	# The great bar that holds it shut at night leans by the jamb.
	KIT.beam(st, on_ground(2.7, z + 0.5), Vector3(2.35, 3.0, z + 0.12), 0.2, GREY_OAK)
	var node := finish(holder, "LM_%s" % id)
	for s in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(s * 2.45, 2.0, z - 1.6)
		b.add(node, body, "Jamb%s" % ("Left" if s < 0 else "Right"))
		var cs := CollisionShape3D.new()
		cs.shape = box_shape(Vector3(1.4, 5.0, 3.4))
		b.add(body, cs, "Shape")


## Iron worn grey by hands and rime: black iron swallowed the hero on the threshold.
func _leaf(m: Transform3D, wide: float) -> void:
	var c := wide * 0.5
	var w := absf(wide)
	KIT.box(st, m, Vector3(c, 1.5, 0), Vector3(w, 3.1, 0.12), vary(Color(0.26, 0.235, 0.23, 0.0)))
	for y in [0.35, 1.5, 2.65]:
		KIT.box(st, m, Vector3(c, y, 0.08), Vector3(w, 0.18, 0.06), RUST)
		for k in range(5):
			KIT.box(
				st,
				m,
				Vector3(lerpf(0.12, w - 0.12, k / 4.0) * signf(wide), y, 0.12),
				Vector3(0.08, 0.08, 0.05),
				IRON * Color(1.8, 1.7, 1.7, 1)
			)
	KIT.box(st, m, Vector3(c, 2.1, 0.08), Vector3(0.5, 0.35, 0.05), DARK)
	for k in range(3):
		KIT.box(st, m, Vector3(c - 0.14 + k * 0.14, 2.1, 0.11), Vector3(0.04, 0.35, 0.04), IRON)
