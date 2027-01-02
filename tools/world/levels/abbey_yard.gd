extends "res://tools/world/levels/kilfarrow_yard.gd"
## What stands and lies about in the Thorn Abbey (World & Levels tool, not shipped):
## the almonry's laid table, the graves, the choir's stalls and altar, the lavabo,
## the last hearth, the physic garden's skeps, the stew ponds' sluice and the dead
## beacon's fallen cage. Kinds not here come from kilfarrow_yard.gd. Original work.

const SHROUD := Color(0.4, 0.375, 0.32, 0.0)
const WAX := Color(0.5, 0.45, 0.34, 0.0)
const VELLUM := Color(0.46, 0.41, 0.3, 0.0)
const REED := Color(0.32, 0.27, 0.15, 0.0)
const EARTH := Color(0.075, 0.055, 0.04, 0.0)
const GILT := Color(0.42, 0.29, 0.1, 0.0)
const MOSSED := Color(0.27, 0.285, 0.22, 0.25)
## Kinds the hero can bump into, besides BUMPS: half width, height, half depth.
const SOLIDS := {
	"alms_table": Vector3(1.8, 0.9, 0.5),
	"dead_heap": Vector3(0.9, 0.6, 0.6),
	"candle_stand": Vector3(0.22, 1.2, 0.22),
	"table_tomb": Vector3(1.15, 0.9, 0.55),
	"roof_fall": Vector3(1.9, 0.8, 0.8),
	"choir_stalls": Vector3(2.4, 1.3, 0.5),
	"lectern": Vector3(0.3, 1.4, 0.3),
	"high_altar": Vector3(1.5, 1.1, 0.6),
	"hearth": Vector3(1.9, 2.0, 0.7),
	"pallets": Vector3(1.4, 0.35, 0.8),
	"eel_traps": Vector3(0.8, 0.8, 0.6),
	"beacon_wreck": Vector3(1.4, 1.0, 0.8),
	"dip_vat": Vector3(0.38, 0.8, 0.38),
}


func prop(holder: Node, p: Array, i: int) -> void:
	var kind: String = p[0]
	if kind == "gone":
		return  # taken away; its place in the list stays, so the later props keep their names
	if not SOLIDS.has(kind):
		super(holder, p, i)
		return
	begin(p[1], p[2], null, p[3])
	call("_p_" + kind)
	var s: Vector3 = SOLIDS[kind]
	var lift := Transform3D(Basis(), Vector3(0, s.y * 0.5, 0))
	finish(holder, "P%02d_%s" % [i, kind], slab(Vector3(s.x * 2.0, s.y, s.z * 2.0)), lift)


## Leaning grave markers, one mesh for the whole yard: slabs, small crosses, stumps.
func gravestones(holder: Node, stones: Array) -> void:
	begin(103, 68)
	var home := xf
	for q in stones:
		var x: float = q[0] - 103.0
		var z: float = 68.0 - float(q[1])
		var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		lean = lean * Basis(Vector3.BACK, rng.randf_range(-0.16, 0.16))
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])) * lean, on_ground(x, z))
		var tone := vary(MOSSED.lerp(DRESSED, rng.randf()), 0.2)
		var kind := rng.randi_range(0, 4)
		if kind == 0:
			_small_cross(t, tone)
		elif kind == 1:
			box(t, Vector3(0, 0.1, 0), Vector3(0.6, 0.6, 0.16), tone)
		else:
			_headstone(t, rng.randf_range(0.55, 0.75), rng.randf_range(0.8, 1.2), tone)
		if rng.randf() < 0.2:
			_stub_candle(on_ground(x + 0.25, z + 0.3), false)
	xf = home
	finish(holder, "Gravestones")


## Candles burning at the foot of some graves, thick and thin, in the wax of the last
## ones. One mesh for them all; its dice are its own, so nothing else in the yard moves.
func grave_lights(holder: Node, graves: Array) -> void:
	var dice := rng.state
	begin(103, 68)
	var home := xf
	for q in graves:
		rng.seed = hash(Vector2(q[0], q[1]))
		var foot := Vector2(q[0] - 103.0 + 0.3, 68.0 - float(q[1]) + 0.3)
		for k in range(int(q[2])):
			var a := TAU * k / float(q[2]) + rng.randf_range(-0.4, 0.4)
			var out := rng.randf_range(0.08, 0.34)
			var at := on_ground(foot.x + cos(a) * out, foot.y + sin(a) * out * 0.8, -0.02)
			KIT.prism(st, Transform3D(), at, 0.11, 0.05, 0.05, 7, WAX, WAX)
			var tall := rng.randf_range(0.1, 0.34)
			KIT.prism(st, Transform3D(), at, 0.05, 0.04, tall, 6, WAX, WAX)
			KIT.cone(glow(), Transform3D(), at + Vector3(0, tall, 0), 0.034, 0.15, 5, PANE_HOT)
		source("grave_candles", on_ground(foot.x, foot.y, 0.42))
	xf = home
	finish(holder, "GraveCandles")
	rng.state = dice


func _headstone(t: Transform3D, w: float, tall: float, tone: Color) -> void:
	box(t, Vector3(0, tall * 0.5 - 0.3, 0), Vector3(w, tall, 0.17), tone)
	var y := tall - 0.3
	for k in range(6):
		var a := PI * k / 6.0
		var c := PI * (k + 1) / 6.0
		var x0 := cos(c) * w * 0.5
		var x1 := cos(a) * w * 0.5
		KIT.column(
			st,
			t,
			x0,
			x1,
			-0.085,
			0.085,
			y,
			y + sin(c) * w * 0.42,
			y + sin(a) * w * 0.42,
			tone,
			tone
		)


func _small_cross(t: Transform3D, tone: Color) -> void:
	box(t, Vector3(0, 0.45, 0), Vector3(0.24, 1.5, 0.17), tone)
	box(t, Vector3(0, 0.82, 0), Vector3(0.74, 0.22, 0.16), tone)


func _stub_candle(at: Vector3, burning: bool) -> void:
	var tall := rng.randf_range(0.06, 0.16)
	KIT.prism(st, Transform3D(), at, 0.045, 0.035, tall, 6, WAX, WAX)
	if burning:
		KIT.cone(glow(), Transform3D(), at + Vector3(0, tall, 0), 0.024, 0.1, 5, PANE_HOT)


## Someone under a sheet, along local x. `t` stands on the ground at the middle.
func shrouded(t: Transform3D, tone: Color) -> void:
	var spine := [
		[-0.95, 0.07, 0.1],
		[-0.86, 0.23, 0.13],
		[-0.42, 0.17, 0.17],
		[0.1, 0.23, 0.21],
		[0.42, 0.25, 0.25],
		[0.6, 0.17, 0.14],
		[0.76, 0.26, 0.13],
		[0.94, 0.08, 0.08]
	]
	var ring := func(q: Array) -> Array:
		var out := []
		for k in range(7):
			var a := PI * k / 6.0
			var fold := 1.0 + 0.1 * sin(k * 2.3 + q[0] * 9.0)
			out.append(t * Vector3(q[0], sin(a) * q[1] * fold, cos(a) * (q[2] + 0.07) * fold))
		return out
	for i in range(spine.size() - 1):
		var p: Array = ring.call(spine[i])
		var r: Array = ring.call(spine[i + 1])
		for k in range(6):
			var hub := t * Vector3((spine[i][0] + spine[i + 1][0]) * 0.5, -0.1, 0)
			var mid: Vector3 = (p[k] + r[k + 1]) * 0.5
			KIT.quad(st, p[k], r[k], r[k + 1], p[k + 1], vary(tone, 0.06), mid - hub)
	for x in [-0.6, 0.15, 0.58]:
		KIT.beam(st, t * Vector3(x, 0.02, 0.28), t * Vector3(x, 0.25, 0.0), 0.03, ROPE)
		KIT.beam(st, t * Vector3(x, 0.25, 0.0), t * Vector3(x, 0.02, -0.28), 0.03, ROPE)


# --- the alms court ---------------------------------------------------------------


func _p_alms_table() -> void:
	## Laid each dusk for the poor: bread gone to stone, bowls, a cloth to the ground.
	bench_top(Vector3(3.4, 0.84, 0.9))
	var y := ground(0, 0) + 0.89
	for k in range(17):
		var x0 := -1.72 + k * 0.2
		var hang := rng.randf_range(0.25, 0.62)
		KIT.column(
			st, Transform3D(), x0, x0 + 0.21, -0.48, 0.48, y, y + 0.02, y + 0.02, SHROUD, SHROUD
		)
		KIT.quad(
			st,
			Vector3(x0, y, 0.485),
			Vector3(x0 + 0.21, y, 0.485),
			Vector3(x0 + 0.21, y - hang, 0.52),
			Vector3(x0, y - hang - 0.08, 0.52),
			vary(dim(SHROUD, 0.8), 0.12),
			Vector3.BACK
		)
	for k in range(7):
		var at := Vector3(-1.4 + k * 0.46, y + 0.03, 0.12 * (k % 3 - 1))
		KIT.prism(st, Transform3D(), at, 0.09, 0.15, 0.1, 10, CLAY, DARK)
	for k in range(4):
		var at := Vector3(-1.1 + k * 0.7, y + 0.09, -0.26)
		KIT.rock(st, at, Vector3(0.17, 0.09, 0.12), BREAD, rng)
	KIT.prism(st, Transform3D(), Vector3(0.2, y, 0.0), 0.26, 0.3, 0.32, 12, IRON * 1.7, DARK)
	for x in [-1.5, 1.52]:
		var at := Vector3(x, y, 0.2)
		KIT.prism(st, Transform3D(), at, 0.05, 0.04, 0.22, 7, WAX, WAX)
		KIT.cone(glow(), Transform3D(), at + Vector3(0, 0.22, 0), 0.03, 0.12, 5, PANE_HOT)
	source("candle", Vector3(1.52, y + 0.35, 0.2))


func _p_alms_bowls() -> void:
	## Set down where each one queued.
	for k in range(11):
		var p := on_ground(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.8, 0.8))
		var tip := Basis(Vector3.RIGHT, 1.3 if k % 4 == 0 else 0.0)
		KIT.prism(st, Transform3D(tip, p), Vector3.ZERO, 0.08, 0.15, 0.1, 9, vary(OAK, 0.3), DARK)


func _p_dead_heap() -> void:
	## The ones she kept, laid out decently at first.
	for q in [[-0.05, 0.34, 0.1], [0.1, -0.32, -0.12], [0.05, 0.03, 0.42]]:
		var lift := 0.24 if absf(q[1]) < 0.1 else 0.0
		var t := Transform3D(Basis(Vector3.UP, q[2]), on_ground(q[0], q[1], lift))
		shrouded(t, vary(dim(SHROUD, 0.72), 0.14))


func _p_candle_stand() -> void:
	## An iron pricket stand run over with wax, tended by nobody alive.
	for k in range(3):
		var a := TAU * k / 3.0
		KIT.beam(st, on_ground(cos(a) * 0.3, sin(a) * 0.3), on_ground(0, 0, 0.35), 0.05, IRON * 1.7)
	KIT.beam(st, on_ground(0, 0, 0.3), on_ground(0, 0, 1.1), 0.06, IRON * 1.7)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 1.05), 0.12, 0.3, 0.06, 10, IRON * 1.7, WAX)
	for k in range(6):
		var a := TAU * k / 6.0
		var at := on_ground(cos(a) * 0.2, sin(a) * 0.2, 1.1)
		_stub_candle(at, k % 3 != 1)
		KIT.beam(st, at, at - Vector3(0, rng.randf_range(0.1, 0.4), 0), 0.03, WAX)
	source("prickets", on_ground(0, 0, 1.36))


func _p_lych_gate(span: float) -> void:
	## The dead were set down here for the sisters to carry on: a slate roof on oak.
	for sx in [-1.0, 1.0]:
		var x: float = sx * (span * 0.5 + 0.25)
		for z in [-0.95, 0.95]:
			post(x, z, 2.35, 0.2, OAK)
			KIT.beam(st, on_ground(x, z, 1.7), on_ground(x - sx * 0.7, z, 2.35), 0.12, OAK)
		KIT.beam(st, on_ground(x, -1.1, 2.35), on_ground(x, 1.1, 2.35), 0.2, OAK)
		box(Transform3D(), on_ground(x, 0, 0.3), Vector3(0.4, 0.75, 2.2), WALL)
	opens = true
	var y := ground(0, 0)
	for z in [-0.95, 0.95]:
		KIT.beam(st, Vector3(-span * 0.62, y + 2.4, z), Vector3(span * 0.62, y + 2.4, z), 0.18, OAK)
	roof(Transform3D(Basis(), Vector3(0, y, 0)), span + 1.3, 2.3, 2.45, 1.1, "slate")
	lantern(on_ground(span * 0.5 + 0.05, 1.0, 1.55))


# --- the graves -------------------------------------------------------------------------


func _p_table_tomb() -> void:
	box(Transform3D(), on_ground(0, 0, 0.36), Vector3(2.0, 0.95, 0.85), dim(DRESSED, 0.8))
	for k in range(5):
		for s in [-1.0, 1.0]:
			var c := on_ground(-0.8 + k * 0.4, s * 0.44, 0.4)
			box(Transform3D(), c, Vector3(0.09, 0.8, 0.09), DRESSED)
	var lid := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), on_ground(0, 0, 0.9))
	box(lid, Vector3.ZERO, Vector3(2.3, 0.17, 1.1), MOSSED)
	box(lid, Vector3(0.1, 0.1, 0), Vector3(1.8, 0.05, 0.12), DRESSED)
	box(lid, Vector3(-0.5, 0.1, 0), Vector3(0.12, 0.05, 0.6), DRESSED)


func _p_open_grave() -> void:
	## Dug from beneath. Dark earth thrown out, a spade, roots where no root should be.
	KIT.quad(
		st,
		on_ground(-1.05, -0.5, 0.03),
		on_ground(1.05, -0.45, 0.03),
		on_ground(1.0, 0.5, 0.03),
		on_ground(-1.0, 0.45, 0.03),
		DARK,
		Vector3.UP
	)
	for k in range(60):
		var a := rng.randf() * TAU
		var p := Vector2(cos(a) * rng.randf_range(1.1, 1.5), sin(a) * rng.randf_range(0.6, 1.0))
		var big := rng.randf_range(0.12, 0.3)
		KIT.rock(st, on_ground(p.x, p.y, 0.04), Vector3(big, big * 0.7, big), EARTH, rng)
	for k in range(7):
		var a := TAU * k / 7.0
		var from := on_ground(cos(a) * 0.5, sin(a) * 0.2, 0.0)
		var up := from + Vector3(cos(a) * 0.5, rng.randf_range(0.3, 0.7), sin(a) * 0.4)
		KIT.beam(st, from, up, 0.07, Color(0.05, 0.035, 0.045, 0))
		KIT.beam(st, up, on_ground(cos(a) * 1.4, sin(a) * 1.0), 0.05, Color(0.05, 0.035, 0.045, 0))
	KIT.beam(st, on_ground(1.3, -0.7), on_ground(1.5, -0.9, 1.15), 0.05, GREY_OAK)


# --- the church ----------------------------------------------------------------------------


func _p_ledger_slabs(long: float) -> void:
	## Grave slabs in the nave floor: tight, worn, cut with crosses and swords.
	var x := -long * 0.5
	while x < long * 0.5:
		for row in range(3):
			var z := (row - 1) * 1.12
			if rng.randf() < 0.18:
				continue
			var turn := Basis(Vector3.UP, rng.randf_range(-0.03, 0.03))
			var tone := vary(dim(DRESSED, 0.58), 0.22)
			var at := Transform3D(turn, on_ground(x + 0.95, z, 0.0))
			box(at, Vector3.ZERO, Vector3(1.85, 0.13, 1.04), tone)
			if rng.randf() < 0.6:
				var cut := dim(tone, 0.55)
				box(at, Vector3(0.05, 0.066, 0), Vector3(1.4, 0.01, 0.07), cut)
				box(at, Vector3(-0.4, 0.066, 0), Vector3(0.07, 0.01, 0.5), cut)
		x += 1.95


func _p_roof_fall() -> void:
	## A pair of rafters and their slates, as they came down.
	for k in range(6):
		# Some lie flat, some stand with one end buried and one against the sky.
		var way := Basis(Vector3.UP, rng.randfn(0.0, 0.42))
		var half := rng.randf_range(0.8, 2.3)
		var middle := on_ground(rng.randfn(0, 0.55), rng.randf_range(-0.6, 0.6), 0.1)
		var p := middle + way * Vector3(-half, -0.16, 0)
		var q := middle + way * Vector3(half, rng.randf_range(-0.05, 0.75), 0)
		var tone := vary(dim(OAK, 0.6), 0.3)
		var wide := rng.randf_range(0.13, 0.2)
		# Snapped along the way: the far half dips and swings off the near one.
		var mid := p.lerp(q, rng.randf_range(0.35, 0.65))
		var kink := Vector3(0, -0.1, rng.randf_range(-0.3, 0.3))
		KIT.beam(st, p, mid, wide, tone)
		KIT.beam(st, mid + Vector3(0.06, 0.03, 0), q + kink, wide * 0.92, dim(tone, 0.85))
		for i in range(5):  # splinters at the break
			var tip := (q - p).normalized() * rng.randf_range(0.12, 0.34)
			var off := Vector3(0, rng.randfn(0, 0.05), rng.randfn(0, 0.05))
			KIT.beam(st, mid + off, mid + off * 1.6 + tip, 0.03, dim(tone, 1.25))
	for k in range(90):
		var p := on_ground(rng.randfn(0, 1.1), rng.randfn(0, 0.65), rng.randf_range(0.02, 0.3))
		var tilt := Basis.from_euler(
			Vector3(rng.randfn(0, 0.3), rng.randf() * TAU, rng.randfn(0, 0.3))
		)
		box(
			Transform3D(tilt, p),
			Vector3.ZERO,
			Vector3(0.36, 0.03, 0.26),
			vary(dim(SLATES, 1.3), 0.3)
		)
	for k in range(22):
		var p := on_ground(rng.randfn(0, 1.2), rng.randfn(0, 0.7), 0.08)
		KIT.rock(st, p, Vector3(0.25, 0.17, 0.2), dim(DRESSED, 0.75), rng)


func _p_choir_stalls() -> void:
	## A back row of seven under carved gables, tip-up seats, a desk before them.
	var dark := dim(OAK, 0.9)
	box(Transform3D(), on_ground(0, 0.05, 0.06), Vector3(5.2, 0.14, 1.5), dim(OAK, 0.6))
	for k in range(7):
		var x := -2.1 + k * 0.7
		box(Transform3D(), on_ground(x, -0.38, 0.95), Vector3(0.6, 1.7, 0.06), dim(OAK, 0.62))
		for s in [-0.15, 0.15]:
			box(
				Transform3D(),
				on_ground(x + s, -0.33, 1.3),
				Vector3(0.24, 0.8, 0.05),
				vary(dark, 0.2)
			)
		var peak := on_ground(x, -0.36, 2.34)
		for s in [-1.0, 1.0]:
			KIT.beam(st, on_ground(x + s * 0.34, -0.36, 1.84), peak, 0.09, vary(dark, 0.15))
		KIT.tri(
			st,
			on_ground(x - 0.32, -0.36, 1.82),
			on_ground(x + 0.32, -0.36, 1.82),
			peak,
			dim(OAK, 0.7),
			Vector3.BACK
		)
		KIT.prism(st, Transform3D(), peak, 0.07, 0.02, 0.2, 6, dark, dark)
		if k in [1, 4, 5]:  # tipped up
			box(Transform3D(), on_ground(x, -0.24, 0.78), Vector3(0.56, 0.44, 0.07), vary(OAK, 0.2))
			KIT.prism(st, Transform3D(), on_ground(x, -0.17, 0.72), 0.1, 0.13, 0.12, 7, dark, OAK)
		else:
			box(Transform3D(), on_ground(x, -0.05, 0.56), Vector3(0.58, 0.07, 0.44), vary(OAK, 0.2))
	for k in range(8):
		var x := -2.45 + k * 0.7
		box(Transform3D(), on_ground(x, -0.12, 0.62), Vector3(0.08, 1.0, 0.56), vary(dark, 0.15))
		box(Transform3D(), on_ground(x, -0.04, 1.12), Vector3(0.12, 0.07, 0.74), OAK)
		KIT.prism(st, Transform3D(), on_ground(x, 0.3, 1.12), 0.07, 0.05, 0.11, 7, OAK, OAK)
		KIT.prism(st, Transform3D(), on_ground(x, -0.33, 1.1), 0.05, 0.045, 0.78, 6, dark, dark)
	# One sister never left her seat.
	var t := Transform3D(
		Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, 1.15), on_ground(0.72, 0.1, 0.85)
	)
	shrouded(t, dim(SHROUD, 0.4))


func _p_lectern() -> void:
	KIT.prism(st, Transform3D(), on_ground(0, 0), 0.32, 0.12, 0.2, 8, BRASS, BRASS)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.2), 0.06, 0.06, 0.95, 8, BRASS * 1.3, BRASS)
	var t := Transform3D(Basis(Vector3.RIGHT, 0.55), on_ground(0, 0, 1.25))
	box(t, Vector3.ZERO, Vector3(0.7, 0.05, 0.5), BRASS * 1.3)
	for s in [-1.0, 1.0]:
		box(t, Vector3(s * 0.16, 0.06, 0), Vector3(0.31, 0.06, 0.42), VELLUM)


func _p_high_altar() -> void:
	## Where the binding was blessed. Her cloth, her candles, her flowers.
	for q in [[4.2, 2.4, 0.5, 0.0], [3.5, 1.7, 0.32, 0.17]]:  # two worn steps, laid in blocks
		for i in range(int(q[0] / 0.7)):
			for j in range(int(q[1] / 0.6)):
				var at := on_ground(
					(i + 0.5) * 0.7 - q[0] * 0.5, (j + 0.5) * 0.6 - q[1] * 0.5 + q[2], q[3]
				)
				_sett(
					Transform3D(Basis(), at),
					Vector3(0.72, 0.3, 0.64),
					vary(dim(DRESSED, 0.6), 0.14)
				)
	box(Transform3D(), on_ground(0, 0, 0.62), Vector3(2.4, 0.9, 0.82), dim(DRESSED, 0.5))
	for s in [-1.0, 1.0]:
		for k in range(5):
			var x := lerpf(-1.18, 1.18, k / 4.0)
			box(
				Transform3D(),
				on_ground(x, s * 0.42, 0.62),
				Vector3(0.16, 0.92, 0.16),
				dim(DRESSED, 0.85)
			)
		box(Transform3D(), on_ground(0, s * 0.42, 0.3), Vector3(2.5, 0.14, 0.2), dim(DRESSED, 0.8))
		box(Transform3D(), on_ground(0, s * 0.42, 1.0), Vector3(2.5, 0.12, 0.18), dim(DRESSED, 0.8))
	box(Transform3D(), on_ground(0, 0, 1.13), Vector3(2.9, 0.14, 1.2), dim(DRESSED, 0.92))
	# Her frontal, gone in holes along its hem.
	box(Transform3D(), on_ground(0, 0, 1.215), Vector3(1.5, 0.03, 1.24), dim(SHROUD, 0.8))
	for k in range(15):
		var x := -0.7 + k * 0.1
		var hang := 0.52 + 0.1 * sin(k * 1.9) - (0.22 if k in [4, 5, 11] else 0.0)
		var fold := 0.635 + 0.02 * (k % 2)
		box(
			Transform3D(),
			on_ground(x, fold, 1.22 - hang * 0.5),
			Vector3(0.102, hang, 0.03),
			vary(dim(SHROUD, 0.72), 0.12)
		)
	box(Transform3D(), on_ground(0, 0.665, 1.05), Vector3(1.5, 0.05, 0.03), GILT)
	KIT.prism(st, Transform3D(), on_ground(0, -0.1, 1.23), 0.08, 0.03, 0.12, 8, GILT, GILT)
	KIT.prism(st, Transform3D(), on_ground(0, -0.1, 1.35), 0.04, 0.12, 0.16, 9, GILT, DARK)
	for x in [-1.2, -0.95, 0.95, 1.2]:
		var at := on_ground(x, 0.1, 1.2)
		KIT.prism(st, Transform3D(), at, 0.09, 0.03, 0.22, 7, GILT, GILT)
		_stub_candle(at + Vector3(0, 0.22, 0), true)
	source("prickets", on_ground(1.1, 0.3, 1.6))


# --- the cloister and the warming house ---------------------------------------------------------


func _p_lavabo() -> void:
	## The washing place at the garth's edge, its basin run dry into the black water.
	KIT.prism(st, Transform3D(), on_ground(0, 0, -0.2), 0.8, 0.8, 0.5, 8, DRESSED, DRESSED)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.3), 0.3, 0.3, 0.5, 8, DRESSED, DRESSED)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.75), 0.4, 0.75, 0.25, 8, DRESSED, DARK)


func _p_book_drift() -> void:
	## The library, thrown down for the damp to read.
	for k in range(34):
		var p := on_ground(rng.randfn(0, 0.6), rng.randfn(0, 0.4), 0.04 + 0.1 * rng.randf())
		var tilt := Basis.from_euler(
			Vector3(rng.randfn(0, 0.2), rng.randf() * TAU, rng.randfn(0, 0.25))
		)
		var t := Transform3D(tilt, p)
		if k % 2:
			box(
				t,
				Vector3.ZERO,
				Vector3(0.26, 0.07, 0.34),
				vary([OAK, CLAY * 0.6, DYES[1] * 0.6][k % 3])
			)
			box(t, Vector3(0.01, 0.0, 0), Vector3(0.265, 0.045, 0.32), VELLUM)
		else:
			box(t, Vector3.ZERO, Vector3(0.24, 0.008, 0.32), vary(VELLUM))


func _p_hearth() -> void:
	## The last fire the living keep, in the one room the rule allowed one.
	for s in [-1.0, 1.0]:
		box(Transform3D(), on_ground(s * 1.55, -0.35, 0.95), Vector3(0.6, 2.0, 1.2), WALL)
		box(Transform3D(), on_ground(s * 1.55, 0.27, 0.95), Vector3(0.36, 1.9, 0.12), DRESSED)
	box(Transform3D(), on_ground(0, -0.2, 2.1), Vector3(3.9, 0.36, 1.2), DRESSED)
	KIT.quad(
		st,
		on_ground(-1.8, 0.35, 2.28),
		on_ground(1.8, 0.35, 2.28),
		on_ground(1.0, -0.8, 4.3),
		on_ground(-1.0, -0.8, 4.3),
		WALL,
		Vector3(0, 0.4, 1)
	)
	box(
		Transform3D(), on_ground(0, -0.8, 1.0), Vector3(2.6, 2.2, 0.2), Color(0.05, 0.045, 0.045, 1)
	)
	box(Transform3D(), on_ground(0, 0.2, 0.02), Vector3(3.0, 0.2, 1.6), dim(DRESSED, 0.7))
	for k in range(5):
		var p := on_ground(-0.7 + rng.randf() * 0.3, -0.45 + k * 0.13, 0.22 + 0.07 * (k % 2))
		KIT.beam(st, p, p + Vector3(1.3, rng.randf_range(-0.05, 0.12), 0.05), 0.14, CHAR * 1.6)
	for k in range(30):
		var p := on_ground(rng.randf_range(-0.75, 0.75), rng.randf_range(-0.5, 0.2), 0.2)
		KIT.rock(glow(), p, Vector3(0.13, 0.07, 0.1), COAL * rng.randf_range(0.5, 1.1), rng)
	KIT.prism(st, Transform3D(), on_ground(1.1, 0.7), 0.2, 0.26, 0.32, 10, IRON * 1.7, DARK)
	source("hearth", on_ground(0, -0.15, 0.25))


func _p_pallets() -> void:
	for k in range(2):
		var c := on_ground(0, -0.6 + k * 1.15, 0.1)
		box(Transform3D(), c, Vector3(2.0, 0.2, 0.85), STRAW * 0.75)
		if k == 0:  # left empty: the wool thrown back off it, the hollow of a sleeper
			var wool := dim(DYES[1], 0.42)
			box(
				Transform3D(Basis(Vector3.UP, 0.09), c),
				Vector3(-0.42, 0.13, 0),
				Vector3(1.0, 0.1, 0.92),
				wool
			)
			var fold := Transform3D(Basis(Vector3.UP, 0.2), c + Vector3(0.14, 0.18, 0.03))
			box(fold, Vector3.ZERO, Vector3(0.34, 0.13, 0.9), dim(wool, 1.25))
			box(fold, Vector3(0.18, -0.02, 0), Vector3(0.07, 0.08, 0.86), dim(LINEN, 0.7))
		else:
			box(Transform3D(), c + Vector3(-0.3, 0.1, 0), Vector3(1.35, 0.05, 0.84), DYES[4] * 0.6)
		KIT.rock(st, c + Vector3(0.78, 0.16, 0), Vector3(0.2, 0.09, 0.3), LINEN, rng)


# --- the garden and the ponds -------------------------------------------------------------------


func _p_skeps() -> void:
	## Straw hives on a bench; what flies from them now is pale and does not sting.
	box(Transform3D(), on_ground(0, 0, 0.4), Vector3(4.2, 0.1, 0.6), GREY_OAK)
	for x in [-1.9, 0.0, 1.9]:
		box(Transform3D(), on_ground(x, 0, 0.18), Vector3(0.16, 0.45, 0.5), DRESSED)
	for k in range(4):
		var stand := Transform3D(Basis(), on_ground(-1.5 + k, 0, 0.45))
		if k == 2:  # knocked off the bench, its mouth to the camera
			var tip := Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -1.75)
			stand = Transform3D(tip, on_ground(0.7, 1.05, 0.3))
		_skep(stand, rng.randf_range(0.88, 1.08))


func _skep(t: Transform3D, size: float) -> void:
	## Ropes of straw coiled up into a dome, each a little proud of the last.
	var n := 9
	for i in range(n):
		var u := float(i) / n
		var r := 0.33 * size * sqrt(maxf(1.0 - pow(u, 2.3), 0.04))
		var up := 0.52 * size * u
		var tone := vary(dim(STRAW, 0.62), 0.16)
		for k in range(16):
			var a := TAU * k / 16.0
			var c := TAU * (k + 1) / 16.0
			KIT.beam(
				st,
				t * Vector3(cos(a) * r, up, sin(a) * r),
				t * Vector3(cos(c) * r, up, sin(c) * r),
				0.07,
				vary(tone, 0.08)
			)
	KIT.prism(st, t, Vector3(0, 0, 0), 0.3 * size, 0.3 * size, 0.02, 16, DARK, DARK)
	KIT.prism(st, t, Vector3(0, 0.5 * size, 0), 0.08, 0.03, 0.08, 8, STRAW, dim(STRAW, 0.7))
	box(t, Vector3(0, 0.06, 0.31 * size), Vector3(0.12, 0.08, 0.1), DARK)


func _p_herb_beds() -> void:
	## The physic garden let go: no two beds alike. Boards sprung, one bed bare, one
	## run to seed, one with a cane of hers through it.
	var soil := Color(0.07, 0.052, 0.038, 0.0)
	var first := rng.randi_range(0, 3)
	for n in range(4):
		var way: Array = [[-1.5, -0.9], [0.6, -0.9], [-1.5, 0.9], [0.6, 0.9]][n]
		var kind := (n + first) % 4
		var c := on_ground(way[0], way[1], 0.06)
		for k in range(9):  # earth slumped out of true, not a brick of it
			var at := c + Vector3(rng.randfn(0, 0.45), -0.03, rng.randfn(0, 0.26))
			KIT.rock(st, at, Vector3(0.52, 0.13, 0.42), vary(soil, 0.25), rng)
		for e in range(4):
			var s := -1.0 if e % 2 else 1.0
			var long := e < 2
			if kind == 1 and e == 2:
				continue  # rotted away
			var mid := c + (Vector3(0, 0.05, s * 0.62) if long else Vector3(s * 0.92, 0.05, 0))
			var sprung := rng.randfn(0.0, 0.05) + (0.32 if kind == 2 and e == 0 else 0.0)
			var turn := Basis(Vector3.UP, sprung) * Basis(Vector3.RIGHT, rng.randfn(0, 0.12))
			var size := Vector3(1.86, 0.22, 0.05) if long else Vector3(0.05, 0.22, 1.2)
			box(Transform3D(turn, mid), Vector3.ZERO, size, vary(dim(GREY_OAK, 0.8), 0.2))
		var plants: int = [13, 2, 9, 22][kind]
		for k in range(plants):
			var p := c + Vector3(rng.randf_range(-0.78, 0.78), 0.06, rng.randf_range(-0.46, 0.46))
			var tone := vary(KALE.lerp(STRAW * 0.55, rng.randf()), 0.2)
			tone.a = 0.0
			var tall := rng.randf_range(0.12, 0.26) * (2.6 if kind == 3 else 1.0)
			for i in range(6):
				var a := TAU * i / 6.0 + rng.randf()
				var out := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.06, 0.2)
				KIT.beam(st, p, p + out + Vector3(0, tall * rng.randf_range(0.5, 1), 0), 0.03, tone)
		if kind == 2:
			var from := c + Vector3(-1.2, -0.1, 0.5)
			for k in range(8):
				var u := (k + 1) / 8.0
				var to := c + Vector3(lerpf(-1.2, 1.1, u), 0.75 * sin(PI * u) - 0.1, 0.5 - 0.8 * u)
				KIT.beam(st, from, to, 0.075 - 0.04 * u, dim(OAK, 0.3))
				KIT.beam(st, to, to + Vector3(0.05, 0.16, 0.06), 0.02, dim(OAK, 0.3))
				from = to


func _p_dip_vat() -> void:
	## The chandler's coopered vat of tallow, kept soft over a pan of coals.
	for a in [0.4, 2.5, 4.6]:
		var foot := on_ground(cos(a) * 0.26, sin(a) * 0.26)
		KIT.beam(st, foot, foot + Vector3(0, 0.24, 0), 0.05, IRON)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.02), 0.2, 0.24, 0.08, 10, IRON * 1.4, DARK)
	for k in range(9):
		var p := on_ground(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.14, 0.14), 0.1)
		KIT.rock(glow(), p, Vector3(0.05, 0.035, 0.05), COAL * rng.randf_range(0.4, 0.9), rng)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.24), 0.3, 0.35, 0.52, 14, OAK, OAK)
	for y in [0.32, 0.64]:
		var r: float = 0.31 + y * 0.06
		KIT.prism(st, Transform3D(), on_ground(0, 0, y), r, r + 0.004, 0.045, 14, IRON * 1.5, OAK)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.76), 0.35, 0.35, 0.015, 14, OAK, OAK)
	KIT.prism(st, Transform3D(), on_ground(0, 0, 0.77), 0.3, 0.3, 0.008, 14, WAX, dim(WAX, 0.8))


func _p_wattle(long: float) -> void:
	## A woven hurdle fence, knee to waist, leaning where the boar went through.
	var n := int(long / 0.42)
	for k in range(n + 1):
		post(lerpf(-long * 0.5, long * 0.5, float(k) / n), 0, rng.randf_range(0.75, 1.0), 0.06, OAK)
	for row in range(8):
		for k in range(n):
			if row > 4 and rng.randf() < 0.35:
				continue
			var z := 0.05 if (k + row) % 2 else -0.05
			var x0 := lerpf(-long * 0.5, long * 0.5, float(k) / n)
			var x1 := lerpf(-long * 0.5, long * 0.5, float(k + 1) / n)
			KIT.beam(
				st,
				on_ground(x0, -z, 0.1 + row * 0.095),
				on_ground(x1, z, 0.1 + row * 0.095),
				0.05,
				vary(GREY_OAK.lerp(OAK, 0.5), 0.3)
			)


func _p_sluice() -> void:
	## The gate between the ponds, jammed open; the causeway runs over its sill.
	for s in [-1.0, 1.0]:
		var x: float = s * 3.1
		post(x, 0, 1.5, 0.22, TAR * 2.0)
		post(x + s * 0.9, 0, 1.5, 0.22, TAR * 2.0)
		KIT.beam(st, on_ground(x - 0.1, 0, 1.4), on_ground(x + s * 1.1, 0, 1.4), 0.18, TAR * 2.0)
		for k in range(3):
			var c := on_ground(x + s * 0.45, 0, 0.5 + k * 0.24)
			box(Transform3D(), c, Vector3(0.8, 0.22, 0.07), vary(GREY_OAK, 0.3))
	for k in range(9):
		box(
			Transform3D(),
			on_ground(-2.4 + k * 0.6, 0.0, 0.0),
			Vector3(0.56, 0.12, 1.1),
			vary(dim(DRESSED, 0.72), 0.2)
		)


func _p_eel_traps() -> void:
	for q in [[-0.4, 0.0, 0.2], [0.35, 0.2, 0.9], [0.0, -0.25, 0.5]]:
		var lift: float = 0.18 if q[1] >= 0.0 else 0.5
		var t := Transform3D(
			Basis(Vector3.UP, q[2]) * Basis(Vector3.BACK, PI * 0.5), on_ground(q[0], q[1], lift)
		)
		for k in range(10):
			var a := TAU * k / 10.0
			var rim := Vector3(cos(a) * 0.2, 0.6, sin(a) * 0.2)
			var tail := Vector3(cos(a) * 0.06, -0.6, sin(a) * 0.06)
			KIT.beam(st, t * rim, t * tail, 0.025, vary(REED, 0.2))
		for y in [0.58, 0.25, -0.1, -0.45]:
			KIT.prism(st, t, Vector3(0, y, 0), 0.13 + y * 0.1, 0.13 + y * 0.1, 0.04, 10, REED, DARK)


func _p_drowned_cell() -> void:
	## A nun's cell to its window sill in the pond: thick rubble walls, the gables still
	## up, half the thatch slid off its rafters into the water.
	var y := ground(0, 0)
	var walls := [
		[Vector3(0, 0, 1.6), Vector3.BACK, 4.0, 1.75, 0.0],
		[Vector3(2.0, 0, 0), Vector3.RIGHT, 3.2, 1.7, 1.55],
		[Vector3(-2.0, 0, 0), Vector3.LEFT, 3.2, 1.7, 1.75],
		[Vector3(0, 0, -1.6), Vector3.FORWARD, 4.0, 1.5, 0.0]
	]
	for q in walls:
		_cell_wall(frame(q[0], q[1]), q[2], [y, q[3], q[4]], q[1] == Vector3.BACK)
	for k in range(7):
		var x := lerpf(-1.75, 1.75, k / 6.0)
		KIT.beam(st, Vector3(x, y + 1.85, -1.75), Vector3(x, y + 3.35, 0), 0.1, vary(OAK, 0.3))
		if k == 4:
			# One rafter snapped, its foot in the pond.
			KIT.beam(st, Vector3(x, y + 0.05, 2.7), Vector3(x + 0.3, y + 2.3, 1.1), 0.1, OAK)
		else:
			KIT.beam(st, Vector3(x, y + 1.85, 1.75), Vector3(x, y + 3.35, 0), 0.1, vary(OAK, 0.3))
	for s in [-1.0, 1.0]:
		for h in [0.28, 0.62]:
			var at := Vector3(0, y + lerpf(1.85, 3.35, h) + 0.07, s * 1.75 * (1.0 - h))
			KIT.beam(st, at - Vector3(1.9, 0, 0), at + Vector3(1.9, 0, 0), 0.055, GREY_OAK)
	KIT.beam(st, Vector3(-2.0, y + 3.36, 0), Vector3(2.05, y + 3.3, 0), 0.13, OAK)
	_torn_thatch(y, -1.0, 0.2)
	_torn_thatch(y, 1.0, 0.62)
	# What slid off floats against the wall, sodden.
	for k in range(26):
		var at := Vector3(rng.randf_range(-1.9, 2.2), y + 0.02, 1.75 + absf(rng.randfn(0.0, 0.42)))
		var out := Vector3(rng.randfn(0, 0.5), 0.02, 1.0).normalized() * rng.randf_range(0.2, 0.5)
		KIT.beam(st, at, at + out, 0.06, vary(dim(STRAW, 0.5), 0.3))
	# A light still burns in it, violet now.
	var pane := frame(Vector3(0.6, 0, 1.62), Vector3.BACK)
	opening(
		pane * Transform3D(Basis(), Vector3(0, y, 0.3)), [-0.3, 0.3, 0.75, 1.45], DRESSED, "violet"
	)
	source("violet_pane", pane * Vector3(0, y + 1.0, 0.8))


func _cell_wall(t: Transform3D, long: float, q: Array, whole: bool) -> void:
	## Half a metre of rubble. q: the ground, the height at the eaves, how far the gable
	## rises over that. A `whole` wall keeps its height; others lost stones off the top.
	var n := int(long / 0.4)
	var tops := []
	for k in range(n + 1):
		var u := absf(2.0 * k / n - 1.0)
		var h: float = q[1] + q[2] * (1.0 - u)
		if not whole:
			h -= snappedf(rng.randf() * (0.5 if q[2] > 0.0 else 0.35), 0.15)
		tops.append(q[0] + maxf(h, 1.2))
	var tone: Color = WASH["rubble"]
	for k in range(n):
		var x0 := lerpf(-long * 0.5, long * 0.5, float(k) / n)
		var x1 := lerpf(-long * 0.5, long * 0.5, float(k + 1) / n)
		KIT.column(
			st, t, x0, x1, -0.5, 0.0, q[0] - 1.0, tops[k], tops[k + 1], tone, dim(DRESSED, 0.4)
		)
		if whole:
			continue
		var lean := Basis(Vector3.BACK, atan2(tops[k + 1] - tops[k], x1 - x0) * 0.7)
		for z in [-0.36, -0.12]:
			var high := rng.randf_range(0.1, 0.22)
			var at := Vector3((x0 + x1) * 0.5, (tops[k] + tops[k + 1]) * 0.5 + high * 0.3, z)
			var size := Vector3((x1 - x0) * rng.randf_range(0.7, 1.05), high, 0.27)
			_sett(t * Transform3D(lean, at), size, vary(dim(DRESSED, 0.62), 0.24))


func _torn_thatch(y: float, s: float, gone: float) -> void:
	## One slope of old straw a hand and a half thick, torn away over a share of it.
	var nx := 14
	var nz := 8
	var off := rng.randf() * 90.0
	var at := func(i: int, j: int) -> Vector3:
		var v := float(j) / nz
		var x := lerpf(-2.1, 2.1, float(i) / nx)
		if i > 0 and i < nx:  # no two torn edges run square
			x += b.noise.get_noise_2d(i * 31.0 + off, j * 47.0) * 0.26
			v += b.noise.get_noise_2d(j * 53.0, i * 29.0 + off) * 0.09 * float(j > 0)
		var sag: float = b.noise2.get_noise_2d(x * 5.0 + off, v * 9.0) * 0.12
		var drop := 0.14 * sin(PI * float(i) / nx) * (1.0 - v)
		return Vector3(x, y + lerpf(3.58, 1.86, v) + sag - drop, s * (2.12 * v + 0.02))
	var stays := func(i: int, j: int) -> bool:
		if i < 0 or j < 0 or i >= nx or j >= nz:
			return false
		var n: float = b.noise.get_noise_2d(i * 7.0 + off * 3.0, j * 5.0) * 0.5 + 0.5
		# It slid from the eaves up, so the ridge keeps its coat longest.
		return n + 0.5 * (1.0 - float(j) / nz) > gone + 0.24
	for i in range(nx):
		for j in range(nz):
			if not stays.call(i, j):
				continue
			var p := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			var up := Vector3(0, 1.0, s * 0.8)
			var straw := vary(dim(STRAW_ROOF, 0.4).lerp(MOSSED * 0.35, rng.randf() * 0.4), 0.2)
			straw.a = 0.0
			for k in range(5):  # rotted straw, laid down the slope
				var u := rng.randf()
				var from: Vector3 = (p[0] as Vector3).lerp(p[1], u)
				var to: Vector3 = (p[3] as Vector3).lerp(p[2], u + rng.randfn(0.0, 0.12))
				var lift := Vector3(0, rng.randf_range(0.0, 0.035), 0)
				var on := (to - from) * rng.randf_range(0.0, 0.35)
				var wisp := vary(straw.lerp(dim(STRAW, 0.42), rng.randf() * 0.7), 0.3)
				wisp.a = 0.0
				KIT.beam(st, from + lift, to + on + lift, 0.035, wisp)
			KIT.quad(st, p[0], p[1], p[2], p[3], straw, up)
			var deep := Vector3(0, -0.24, 0)
			for e in [[0, -1, 0, 1], [1, 0, 1, 2], [0, 1, 2, 3], [-1, 0, 3, 0]]:
				if stays.call(i + e[0], j + e[1]):
					continue
				var a: Vector3 = p[e[2]]
				var c: Vector3 = p[e[3]]
				var out := Vector3(e[0], 0.1, s * float(e[1]))
				KIT.quad(st, a, c, c + deep, a + deep, dim(straw, 0.55), out)
				# Loose ends hang over every torn edge.
				for k in range(2):
					var from := a.lerp(c, rng.randf()) + deep * rng.randf()
					var to := from + (out * 0.7 + Vector3(0, -0.9, 0)) * rng.randf_range(0.1, 0.3)
					KIT.beam(st, from, to, 0.035, vary(dim(STRAW, 0.6), 0.25))


func _p_currach_wreck() -> void:
	var ribs := 9
	for k in range(ribs):
		var u := float(k) / (ribs - 1) * 2.0 - 1.0
		var wide := 0.75 * (1.0 - 0.7 * u * u)
		var last := Vector3.ZERO
		for j in range(9):
			var a := PI * j / 8.0
			var p := on_ground(u * 2.4, 0) + Vector3(0, 0.75 - sin(a) * 0.7, cos(a) * wide)
			if j > 0 and not (k in [5, 6] and j < 4):
				KIT.beam(st, last, p, 0.045, GREY_OAK)
			last = p
	for z in [-1.0, 1.0]:
		for k in range(8):
			var u0 := k / 8.0 * 2.0 - 1.0
			var u1 := (k + 1) / 8.0 * 2.0 - 1.0
			var p := on_ground(u0 * 2.4, 0) + Vector3(0, 0.77, z * 0.75 * (1.0 - 0.7 * u0 * u0))
			var q := on_ground(u1 * 2.4, 0) + Vector3(0, 0.77, z * 0.75 * (1.0 - 0.7 * u1 * u1))
			KIT.beam(st, p, q, 0.07, OAK)
			if k in [1, 2, 3] or z < 0.0:
				var low := on_ground(u0 * 2.4, 0) + Vector3(0, 0.2, z * 0.4)
				var low2 := on_ground(u1 * 2.4, 0) + Vector3(0, 0.2, z * 0.4)
				KIT.quad(st, p, q, low2, low, TAR * 1.6, Vector3(0, 0.2, z))
				KIT.quad(st, p, q, low2, low, TAR * 1.2, Vector3(0, 0.2, -z))


# --- the tower's garth ----------------------------------------------------------------------------


func _p_beacon_wreck() -> void:
	## The fire basket off the tower's head, thrown down when she took the flame.
	var t := Transform3D(Basis(Vector3.BACK, 1.05), on_ground(-0.1, 0, 0.62))
	for k in range(12):
		var a := TAU * k / 12.0
		var out := Vector3(cos(a), 0, sin(a))
		KIT.beam(
			st,
			t * (out * 0.45 - Vector3(0, 0.6, 0)),
			t * (out * 0.85 + Vector3(0, 0.6, 0)),
			0.06,
			IRON * 2.0
		)
	for q in [[-0.6, 0.45], [0.0, 0.65], [0.6, 0.87]]:
		for k in range(16):
			var a := TAU * k / 16.0
			var c := TAU * (k + 1) / 16.0
			KIT.beam(
				st,
				t * Vector3(cos(a) * q[1], q[0], sin(a) * q[1]),
				t * Vector3(cos(c) * q[1], q[0], sin(c) * q[1]),
				0.07,
				IRON * 2.0
			)
	for k in range(40):
		var p := on_ground(1.0 + rng.randfn(0, 0.6), rng.randfn(0, 0.6), 0.04)
		KIT.rock(st, p, Vector3(0.16, 0.1, 0.13), CHAR * 1.3, rng)
	for k in range(4):
		var p := on_ground(1.0 + rng.randfn(0, 0.3), rng.randfn(0, 0.3), 0.1)
		KIT.rock(glow(), p, Vector3(0.09, 0.05, 0.07), COAL * 0.4, rng)
	source("last_ember", on_ground(1.0, 0.1, 0.4))
