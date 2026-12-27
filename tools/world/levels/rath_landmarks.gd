extends "res://tools/world/levels/solasi_landmarks.gd"
## The Queen's Rath outside her hall (World & Levels tool, not shipped): the two
## gates, the Dullahan's coach, the kings' mound, the First Beacon, the glass
## garden, the pentice, the court turned to glass, the stair and the terrace.
## The hall itself is in rath_hall.gd, which extends this. Original work.

const LACQUER := Color(0.1, 0.085, 0.12, 0.0)
const TURF := Color(0.2, 0.2, 0.12, 0.0)
const COURT_GLASS := Color(0.3, 0.0, 0.0, 1.0)


## The Solasi's stills and benches are not here: glass trees and kneeling groups.
func _obstacles(props: Node) -> void:
	var r: Dictionary = b.z["rath"]
	var i := 0
	for q in r["trees"]:
		_begin(Vector2(q[0], q[1]))
		_glass_tree(i)
		_end(props, "tree_%02d" % i, 0.8)
		i += 1
	i = 0
	for q in r["kneelers"]:
		_begin(Vector2(q[0], q[1]))
		var n := int(q[3])
		for k in range(n):
			var a := TAU * k / n + 0.5
			var at := gp(cos(a) * 0.95, sin(a) * 0.95)
			_kneeler(at, deg_to_rad(q[2]) + rng.randf_range(-0.25, 0.25))
		_end(props, "kneelers_%02d" % i, 1.5)
		i += 1
	_verge_court(props, Vector2(r["center"][0], r["center"][1]))


## More of the court beside the way, off the walked ground, all turned to the hall.
func _verge_court(props: Node, crown: Vector2) -> void:
	var made := 0
	var tries := 0
	while made < 16 and tries < 900:
		tries += 1
		var a := rng.randf_range(-1.15, 1.5)
		var p := crown + Vector2.from_angle(a) * rng.randf_range(27.0, 51.0)
		var s: float = b.lerp_field(b.sd_walk, p.x, p.y)
		if s < 1.7 or s > 4.5:
			continue
		_begin(p)
		for k in range(rng.randi_range(2, 5)):
			var q := Vector2(rng.randf_range(-1.1, 1.1), 1.15 * k - 2.0).rotated(a)
			if b.lerp_field(b.sd_walk, p.x + q.x, p.y + q.y) > 0.6:
				_kneeler(gp(q.x, q.y), a + PI)
		_end(props, "court_%02d" % made, 0.0)
		made += 1


# --- shared pieces ------------------------------------------------------------


## Most a round thing of radius r at local (x, z) may rise before it hides floor.
func _cap_ring(x: float, z: float, r: float) -> float:
	var cap := 99.0
	for k in range(9):
		var a := TAU * k / 8.0
		var rr := r if k < 8 else 0.0
		cap = minf(
			cap, d.call("cap_at", origin.x + x + cos(a) * rr, origin.y - z - sin(a) * rr) as float
		)
	return cap


## A gate drum at local (x, z): whole with a parapet when the camera rule lets it
## stand, else thrown down to a jagged stump.
func _drum(x: float, z: float, r: float, full: float) -> float:
	var foot := gp(x, -z)
	var cap := _cap_ring(x, z, r)
	var h := clampf(cap, 1.2, full)
	var o := Transform3D(Basis(), foot)
	KIT.prism(st, o, Vector3(0, -1.5, 0), r + 0.3, r + 0.05, 2.4, 18, STONE_DARK, STONE_DARK)
	if h > full - 0.3:
		KIT.prism(st, o, Vector3(0, 0.8, 0), r, r * 0.93, h - 0.8, 18, STONE, STONE_DARK)
		KIT.prism(st, o, Vector3(0, h - 0.5, 0), r * 0.94, r * 1.05, 0.5, 18, KERB, PAVING)
		for k in range(9):
			var turn := Transform3D(Basis(Vector3.UP, TAU * k / 9.0), foot)
			KIT.box(st, turn, Vector3(r * 0.92, h + 0.45, 0), Vector3(0.45, 0.95, 0.9), STONE)
	else:
		var tops := []
		for k in range(18):
			tops.append(maxf(h - 0.8 - rng.randf() * minf(h * 0.4, 1.6), 0.2))
		KIT.prism(st, o, Vector3(0, 0.8, 0), r, r * 0.95, h - 0.8, 18, STONE, STONE_DARK, tops)
		KIT.prism(st, o, Vector3(0, 0.0, 0), r * 0.8, r * 0.8, h * 0.62, 14, STONE_DARK, PAVING)
		for k in range(22):
			var a := rng.randf() * TAU
			var rr := r + rng.randf_range(-0.6, 1.4)
			var at := gp(x + cos(a) * rr, -z + sin(a) * rr, 0.15)
			if b.lerp_field(b.sd_walk, origin.x + at.x, origin.y - at.z) > 0.3:
				var s := rng.randf_range(0.25, 0.6)
				KIT.rubble(st, at, Vector3(s, s * 0.6, s * 0.8), STONE, rng)
	return h


## A dressed lamp pillar with star-glass grown where its globe was.
func _lamp_pillar(at: Vector3, h: float, lit: bool) -> void:
	KIT.box(st, Transform3D(), at + Vector3(0, 0.45, 0), Vector3(0.95, 1.1, 0.95), ASHLAR)
	KIT.box(st, Transform3D(), at + Vector3(0, 1.05, 0), Vector3(1.1, 0.14, 1.1), KERB)
	KIT.prism(st, Transform3D(), at + Vector3(0, 1.1, 0), 0.3, 0.24, h - 1.1, 8, ASHLAR, ASHLAR)
	KIT.box(st, Transform3D(), at + Vector3(0, h + 0.05, 0), Vector3(0.78, 0.16, 0.78), KERB)
	var vein := GLASS_VEIN if lit else COURT_GLASS
	for k in range(3):
		var a := TAU * k / 3.0 + at.x
		var dir := Vector3(cos(a) * 0.4, 1.0, sin(a) * 0.4) if k > 0 else Vector3.UP
		var l := 0.95 if k == 0 else 0.6
		KIT.crystal(_glass(), at + Vector3(0, h + 0.12, 0), dir, l, l * 0.22, vein, a)


## One of the Queen's people, turned to dark glass on their knees. They face
## along `yaw`, in plan radians anticlockwise from east.
func _kneeler(at: Vector3, yaw: float) -> void:
	var g := _glass()
	var s := rng.randf_range(0.92, 1.1)
	var o := Transform3D(Basis(Vector3.UP, yaw - PI * 0.5).scaled(Vector3.ONE * s), at)
	# Skirts spread on the floor behind, body, shoulders; -Z is the way they face.
	KIT.prism(g, o, Vector3(0, -0.05, 0.16), 0.52, 0.4, 0.22, 9, COURT_GLASS, COURT_GLASS)
	KIT.prism(g, o, Vector3(0, 0.15, 0.05), 0.4, 0.25, 0.5, 9, COURT_GLASS, COURT_GLASS)
	KIT.prism(g, o, Vector3(0, 0.63, 0.0), 0.25, 0.3, 0.28, 9, COURT_GLASS, COURT_GLASS)
	KIT.prism(g, o, Vector3(0, 0.9, -0.02), 0.3, 0.12, 0.14, 9, COURT_GLASS, COURT_GLASS)
	var bow := Vector3(0, 1.02, -0.09)
	KIT.prism(g, o, bow, 0.13, 0.17, 0.15, 8, COURT_GLASS, COURT_GLASS)
	KIT.prism(g, o, bow + Vector3(0, 0.15, 0.01), 0.17, 0.05, 0.16, 8, COURT_GLASS, COURT_GLASS)
	for sx in [-1.0, 1.0]:
		var elbow := Vector3(sx * 0.27, 0.58, -0.2)
		KIT.beam(g, o * Vector3(sx * 0.27, 0.86, 0.0), o * elbow, 0.13, COURT_GLASS)
		KIT.beam(g, o * elbow, o * Vector3(sx * 0.03, 0.78, -0.4), 0.1, COURT_GLASS)
	if rng.randf() < 0.45:
		# The glass kept growing: splinters out through the back.
		for k in range(rng.randi_range(2, 4)):
			var out := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.4, 1.0), 0.8)
			var l := rng.randf_range(0.35, 0.95)
			KIT.crystal(
				g, o * Vector3(0, 0.7, 0.12), o.basis * out, l, l * 0.13, GLASS_VEIN, k * 1.3
			)


# --- the way in ---------------------------------------------------------------


func _lm_stair_head() -> void:
	## The hero comes up from the quarter between two pillars and a low parapet.
	for sx in [-1.0, 1.0]:
		_lamp_pillar(gp(sx * 4.2, 3.0), 2.6, sx < 0.0)
		for k in range(4):
			var at := gp(sx * (4.2 + k * 1.3), -0.6 + k * 0.1, 0.25)
			KIT.box(st, Transform3D(), at, Vector3(1.26, 1.0 - 0.1 * k, 0.6), ASHLAR)
	for k in range(5):
		KIT.box(
			st,
			Transform3D(),
			gp(0, -0.4 - k * 0.42, -0.42 - k * 0.1),
			Vector3(6.4, 1.0, 0.45),
			PAVING
		)


func _lm_rath_gate() -> void:
	## Both drums came down when the star broke; the arch lies in pieces.
	for sx in [-1.0, 1.0]:
		var h := _drum(sx * 5.6, 0.0, 2.9, 11.0)
		if h > 5.0:
			_banner(gp(sx * 5.6, 0) + Vector3(0, h - 0.8, 2.85), 1.5, 4.2)
	for k in range(7):
		# Portcullis bars, thrown clear and half buried.
		var a := gp(-6.4 + k * 0.42, 6.5 + 0.12 * k, 0.12)
		KIT.beam(st, a, a + Vector3(0.7, 0.5, -2.2), 0.13, IRON)
	KIT.beam(st, gp(-6.8, 7.2, 0.35), gp(-3.4, 7.9, 0.3), 0.14, IRON)
	# The causeway's kerbs over the fosse.
	for sx in [-1.0, 1.0]:
		var y := -13.0
		while y < -4.0:
			if rng.randf() > 0.15:
				KIT.box(st, Transform3D(), gp(sx * 2.75, y, 0.2), Vector3(0.42, 0.75, 1.24), ASHLAR)
			y += 1.3


func _lm_kings_gate() -> void:
	## Set across the ring wall: the way through runs toward the crown.
	var c: Array = b.z["rath"]["center"]
	var into := (Vector2(c[0], c[1]) - origin).normalized()
	var side := Vector2(-into.y, into.x)
	for s in [-1.0, 1.0]:
		var p: Vector2 = side * s * 5.0
		var h := _drum(p.x, -p.y, 2.5, 10.0)
		if h > 5.0:
			_banner(gp(p.x, p.y) + Vector3(0.3, h - 0.9, 2.45), 1.4, 4.0)
		# The springers of the lost arch.
		if h > 3.2:
			var from := gp(p.x * 0.55, p.y * 0.55, minf(h, 4.6) - 1.0)
			KIT.beam(st, gp(p.x * 0.8, p.y * 0.8, minf(h, 4.6) - 1.8), from, 0.7, ASHLAR)


# --- the outer ward -----------------------------------------------------------


func _wheel(xf: Transform3D, r: float) -> void:
	_hoop(xf, r, 0.11, 18, LACQUER)
	for k in range(9):
		var a := TAU * k / 9.0
		KIT.beam(st, xf * Vector3.ZERO, xf * Vector3(cos(a) * r, sin(a) * r, 0), 0.06, LACQUER)
	KIT.box(st, xf, Vector3.ZERO, Vector3(0.26, 0.26, 0.3), GILT)


func _lm_death_coach() -> void:
	## A cóiste bodhar, broadside to the camera: a black lacquered body slung
	## between tall wheels, its curtains rotted, its two lamps out.
	var o := Transform3D(Basis(Vector3.UP, 0.25), gp(0, 0))
	for k in range(6):
		# The body swells at the waist: five slices with a curved belly.
		var x := -1.35 + k * 0.45
		var belly := 0.72 + 0.16 * absf(k - 2.5) / 2.5
		var top := 2.45 + 0.14 * (1.0 - absf(k - 2.5) / 2.5)
		KIT.column(st, o, x, x + 0.45, -0.72, 0.72, belly, top, top, LACQUER, LACQUER)
	KIT.box(st, o, Vector3(0, 2.62, 0), Vector3(2.95, 0.1, 1.7), LACQUER)
	for x in [-1.38, 0.0, 1.38]:
		for z in [-0.74, 0.74]:
			KIT.box(st, o, Vector3(x, 1.65, z), Vector3(0.08, 1.75, 0.06), GILT)
	for x in [-0.68, 0.7]:
		KIT.box(st, o, Vector3(x, 1.95, 0.73), Vector3(0.85, 0.72, 0.03), OPENING)
		for k in range(4):
			var l := rng.randf_range(0.3, 0.7)
			KIT.box(
				st,
				o,
				Vector3(x - 0.33 + k * 0.22, 2.3 - l * 0.5, 0.77),
				Vector3(0.17, l, 0.03),
				NIGHT_BLUE
			)
	for sx in [-1.0, 1.0]:
		var r := 0.98 if sx < 0.0 else 0.72
		for sz in [-1.0, 1.0]:
			_wheel(o * Transform3D(Basis(), Vector3(sx * 1.75, r, sz * 0.92)), r)
		KIT.beam(st, o * Vector3(sx * 1.75, r, -0.92), o * Vector3(sx * 1.75, r, 0.92), 0.13, IRON)
		KIT.beam(st, o * Vector3(sx * 1.75, r, 0.5), o * Vector3(sx * 1.2, 1.0, 0.5), 0.12, IRON)
		KIT.crystal(
			_glass(), o * Vector3(1.55, 2.0, sx * 0.86), Vector3.UP, 0.34, 0.09, COURT_GLASS, 0.0
		)
		KIT.box(st, o, Vector3(1.55, 1.95, sx * 0.86), Vector3(0.24, 0.06, 0.24), GILT)
	# The box seat, and the pole on the ground where the horses were cut loose.
	KIT.box(st, o, Vector3(1.75, 1.7, 0), Vector3(0.6, 0.12, 1.3), LACQUER)
	KIT.beam(st, o * Vector3(1.9, 0.7, 0), o * Vector3(4.9, 0.08, 0.5), 0.13, TIMBER)
	KIT.beam(st, o * Vector3(4.2, 0.2, -0.5), o * Vector3(4.4, 0.18, 1.2), 0.09, TIMBER)
	for k in range(6):
		# Skulls along the roof rail.
		var at := o * Vector3(-1.2 + k * 0.48, 2.76, 0.6)
		KIT.rubble(st, at, Vector3(0.12, 0.11, 0.13), Color(0.55, 0.52, 0.45, 0.0), rng)


func _lm_kings_seat() -> void:
	## The mound the old kings were named on, older than the walls.
	var y := -0.4
	for s in [[4.5, 3.9, 0.85], [3.9, 3.3, 0.45], [3.3, 3.1, 0.3]]:
		KIT.prism(st, Transform3D(), Vector3(0, y, 0), s[0], s[1], s[2], 22, TURF, TURF)
		y += s[2]
	var turn := Basis(Vector3.UP, PI * 0.25)
	for k in range(5):
		# Worn steps up the camera's side.
		var at := turn * Vector3(0, 0.02 + 0.24 * k, 4.5 - 0.36 * k)
		KIT.box(st, Transform3D(turn, at), Vector3.ZERO, Vector3(1.9, 0.26, 0.42), PAVING)
	for k in range(9):
		var a := TAU * k / 9.0 + PI * 0.25 + 0.35
		var p := Vector3(cos(a) * 2.75, y - 0.1, sin(a) * 2.75)
		var tall := 1.9 if p.x + p.z < 0.0 else 0.75
		var lean := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, rng.randf_range(-0.14, 0.14))
		var h := tall * rng.randf_range(0.8, 1.2)
		KIT.prism(st, Transform3D(lean, p), Vector3.ZERO, 0.34, 0.2, h, 5, STONE, STONE)
	var seat := Transform3D(turn, Vector3(0, y, 0))
	KIT.box(st, seat, Vector3(0, 0.32, -0.3), Vector3(1.5, 0.64, 1.1), CROSS_STONE)
	KIT.box(st, seat, Vector3(0, 1.0, -0.85), Vector3(1.5, 2.0, 0.3), CROSS_STONE)
	for sx in [-0.68, 0.68]:
		KIT.box(st, seat, Vector3(sx, 0.75, -0.35), Vector3(0.22, 0.5, 1.0), CROSS_STONE)
	for k in range(9):
		# Star-glass has split the seat.
		var out := seat.basis * Vector3(rng.randf_range(-0.8, 0.8), 1.0, rng.randf_range(-0.6, 0.2))
		var l := rng.randf_range(0.8, 2.3)
		var foot := seat * Vector3(rng.randf_range(-0.5, 0.5), 0.5, -0.6)
		KIT.crystal(_glass(), foot, out, l, l * 0.13, GLASS_VEIN, k)


func _lm_first_beacon() -> void:
	## Broad, not tall, so its basket stays on screen from the court.
	KIT.prism(st, Transform3D(), Vector3(0, -1.2, 0), 3.9, 3.5, 2.0, 20, STONE_DARK, PAVING)
	KIT.prism(st, Transform3D(), Vector3(0, 0.8, 0), 3.35, 3.1, 3.2, 20, STONE, STONE_DARK)
	KIT.prism(st, Transform3D(), Vector3(0, 3.7, 0), 3.15, 3.35, 0.4, 20, KERB, PAVING)
	for k in range(18):
		# A low parapet, gapped where the star's blast went over it.
		if k % 7 == 3:
			continue
		var turn := Basis(Vector3.UP, TAU * k / 18.0)
		KIT.box(st, Transform3D(turn), Vector3(3.1, 4.35, 0), Vector3(0.45, 0.62, 0.95), ASHLAR)
	var door := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	d.call(
		"_opening", st, null, door, Vector3(-0.6, 0.0, 3.55), 1.2, 2.2, true, door.basis.z, false
	)
	for k in range(12):
		# The keeper's stair climbs round the drum to the basket.
		var a := PI * 0.42 - k * 0.13
		var at := Vector3(cos(a) * 3.75, 0.2 + k * 0.3, sin(a) * 3.75)
		KIT.box(
			st,
			Transform3D(Basis(Vector3.UP, -a), at),
			Vector3.ZERO,
			Vector3(0.95, 0.26, 0.62),
			ASHLAR
		)
	var c := Vector3(0, 4.2, 0)
	for k in range(14):
		var a := TAU * k / 14.0
		var out := Vector3(cos(a), 0, sin(a))
		var bent := rng.randf_range(-0.1, 0.25)
		KIT.beam(st, c + out * 1.35, c + out * (1.8 + bent) + Vector3(0, 1.2, 0), 0.12, IRON)
		KIT.beam(
			st,
			c + out * (1.8 + bent) + Vector3(0, 1.2, 0),
			c + out * (2.35 + bent) + Vector3(0, 2.2 - bent, 0),
			0.11,
			IRON
		)
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	for q in [[1.4, 0.05], [1.85, 1.15], [2.3, 1.95]]:
		_hoop(Transform3D(flat, c + Vector3(0, q[1], 0)), q[0], 0.13, 28, IRON)
	for k in range(26):
		KIT.rubble(
			st,
			c + Vector3(rng.randf_range(-1.1, 1.1), 0.15, rng.randf_range(-1.1, 1.1)),
			Vector3(0.36, 0.16, 0.2),
			CHAR,
			rng
		)
	for k in range(15):
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var l := rng.randf_range(1.0, 3.0)
		KIT.crystal(
			_glass(),
			c + out * rng.randf_range(0.1, 0.9),
			out * 0.55 + Vector3.UP,
			l,
			l * 0.15,
			GLASS_VEIN,
			a
		)


# --- the inner ward -----------------------------------------------------------


func _glass_tree(i: int) -> void:
	## The Queen's garden: bronze trees that bore emberlight for fruit.
	KIT.prism(st, Transform3D(), Vector3(0, -0.2, 0), 0.8, 0.72, 0.55, 8, ASHLAR, PAVING)
	var lean := Vector3(sin(i * 2.1) * 0.25, 0, cos(i * 1.7) * 0.25)
	var crotch := Vector3(0, 1.7, 0) + lean
	KIT.beam(st, Vector3(0, 0.3, 0), crotch, 0.34, BRONZE)
	for k in range(8):
		var a := TAU * k / 8.0 + i
		var out := Vector3(cos(a), 0, sin(a))
		var elbow := (
			crotch + out * rng.randf_range(0.5, 0.8) + Vector3(0, rng.randf_range(0.4, 0.9), 0)
		)
		var tip := (
			elbow + out * rng.randf_range(0.4, 0.8) + Vector3(0, rng.randf_range(-0.1, 0.6), 0)
		)
		KIT.beam(st, crotch - Vector3(0, 0.1 * k, 0), elbow, 0.17, BRONZE)
		KIT.beam(st, elbow, tip, 0.1, BRONZE)
		for p: Vector3 in [tip, elbow]:
			if rng.randf() < 0.1:
				continue
			var vein := Color(0.955, 0.0, 0.0, 1.0)  # still a little light in it
			var c := p - Vector3(0, 0.42, 0)
			KIT.beam(st, p, c + Vector3(0, 0.26, 0), 0.025, IRON)
			KIT.prism(_glass(), Transform3D(), c, 0.08, 0.2, 0.17, 7, vein, vein)
			KIT.prism(
				_glass(), Transform3D(), c + Vector3(0, 0.17, 0), 0.2, 0.05, 0.2, 7, vein, vein
			)


func _lm_pentice() -> void:
	## A covered walk against the inside of the ring wall, north of the lane.
	var c := Vector2(b.z["rath"]["center"][0], b.z["rath"]["center"][1])
	var wall_r: float = b.z["rath"]["inner_wall"] - 1.2
	var a := deg_to_rad(62.0)
	var step := deg_to_rad(3.2)
	var i := 0
	while a < deg_to_rad(92.0):
		var pts := []
		for q in [[a, 0.0], [a + step, 0.0], [a, 3.4], [a + step, 3.4]]:
			pts.append(c + Vector2.from_angle(q[0]) * (wall_r - q[1]) - origin)
		a += step
		i += 1
		var post: Vector2 = origin + pts[2]
		if b.lerp_field(b.sd_walk, post.x, post.y) < 0.5:
			continue
		var foot := gp(pts[2].x, pts[2].y)
		KIT.box(st, Transform3D(), foot + Vector3(0, 0.2, 0), Vector3(0.55, 0.6, 0.55), ASHLAR)
		KIT.prism(st, Transform3D(), foot + Vector3(0, 0.4, 0), 0.17, 0.15, 2.1, 8, ASHLAR, ASHLAR)
		KIT.box(st, Transform3D(), foot + Vector3(0, 2.55, 0), Vector3(0.5, 0.16, 0.5), KERB)
		var eave := [gp(pts[2].x, pts[2].y, 2.7), gp(pts[3].x, pts[3].y, 2.7)]
		var head := [gp(pts[0].x, pts[0].y, 4.1), gp(pts[1].x, pts[1].y, 4.1)]
		KIT.beam(st, eave[0], eave[1], 0.2, TIMBER)
		KIT.beam(st, eave[0], head[0], 0.15, TIMBER)
		if i % 4 == 3:
			continue  # this bay's slates are down
		var lift := Vector3(0, 0.1, 0)
		KIT.quad(
			st, eave[0] + lift, eave[1] + lift, head[1] + lift, head[0] + lift, SLATE, Vector3.UP
		)


func _lm_throne_stair() -> void:
	## Broad worn steps laid up the slope, four lamp pillars beside them.
	var pts: Array = []
	for p in b.z["paths"]:
		if p["name"] == "throne_stair":
			pts = p["points"]
	var line: Array[Vector2] = []
	for i in range(pts.size() - 1):
		var a := Vector2(pts[i][0], pts[i][1])
		var e := Vector2(pts[i + 1][0], pts[i + 1][1])
		var n := int(a.distance_to(e) / 0.75)
		for k in range(n):
			line.append(a.lerp(e, float(k) / n))
	for i in range(line.size() - 1):
		var dir := (line[i + 1] - line[i]).normalized()
		var p := line[i] - origin
		var turn := Basis(Vector3.UP, atan2(dir.y, dir.x))
		var at := gp(p.x, p.y, -0.17)
		var z := -2.25
		while z < 2.2:
			# Three or four stones to a step, each worn down its own way.
			var w := minf(rng.randf_range(0.9, 1.7), 2.25 - z)
			if 2.25 - z - w < 0.4:
				w = 2.25 - z
			var tone := PAVING.lerp(STONE_DARK, rng.randf_range(0.2, 0.85))
			tone.a = 0.0
			var drop := rng.randf_range(-0.035, 0.0)
			KIT.box(
				st,
				Transform3D(turn, at),
				Vector3(0, drop, z + w * 0.5),
				Vector3(0.98, 0.46, w - 0.03),
				tone
			)
			z += w
		if i in [6, 13]:
			for s in [-1.0, 1.0]:
				var q: Vector2 = p + Vector2(-dir.y, dir.x) * s * 3.2
				var h := clampf(_cap_ring(q.x, -q.y, 0.4), 1.3, 3.2)
				_lamp_pillar(gp(q.x, q.y), h, true)


func _lm_dawn_terrace() -> void:
	## A low broken balustrade round the west edge, a bench, and the stone the
	## Beacon Road was measured from.
	for k in range(26):
		var a := deg_to_rad(95.0 + k * 7.0)
		var p := Vector2.from_angle(a) * 8.9
		if b.lerp_field(b.sd_walk, origin.x + p.x, origin.y + p.y) < 0.25 or rng.randf() < 0.12:
			continue
		var turn := Transform3D(Basis(Vector3.UP, a + PI * 0.5), gp(p.x, p.y))
		KIT.box(st, turn, Vector3(0, 0.1, 0), Vector3(1.05, 0.5, 0.5), ASHLAR)
		for x in [-0.3, 0.3]:
			KIT.prism(st, turn, Vector3(x, 0.35, 0), 0.12, 0.1, 0.5, 6, ASHLAR, ASHLAR)
		KIT.box(st, turn, Vector3(0, 0.92, 0), Vector3(1.1, 0.16, 0.5), KERB)
	var stone := Transform3D(Basis(Vector3.UP, PI * 0.25), gp(-7.6, 6.6))
	KIT.prism(st, stone, Vector3(0, -0.3, 0), 0.62, 0.42, 2.9, 5, CROSS_STONE, CROSS_STONE)
	for k in range(8):
		var a := TAU * k / 8.0
		var c := stone * Vector3(0, 1.75, 0.5)
		var out := stone.basis * Vector3(cos(a), sin(a), 0)
		KIT.beam(st, c + out * 0.08, c + out * (0.36 if k % 2 == 0 else 0.22), 0.05, GILT)
