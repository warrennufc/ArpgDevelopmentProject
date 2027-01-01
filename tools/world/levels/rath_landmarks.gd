extends "res://tools/world/levels/solasi_landmarks.gd"
## The Queen's Rath outside her hall (World & Levels tool, not shipped): the two
## gates, the Dullahan's coach, the First Beacon, the glass garden, the pentice, the
## court turned to glass and the terrace. The hall is in rath_hall.gd, which extends
## this; the mound, the stair and the Heart in rath_heart.gd, which extends that.
## Original work.

const COURT := preload("res://tools/world/levels/glass_court.gd")
const GARDEN := preload("res://tools/world/levels/rath_garden.gd")
const LACQUER := Color(0.1, 0.085, 0.12, 0.0)
const COURT_GLASS := Color(0.3, 0.0, 0.0, 1.0)
## Where the garden's rose beds lie round its edge, in degrees from east.
const BEDS := [97.0, 118.0]
## Where the hall's bronze ray to the west door runs out, from the terrace's centre.
const ROAD_END := Vector2(6.27, -0.9)
## The piers of the terrace's balustrade; the road stone stands between the two nearest 135.
const TERRACE_PIERS := [70.0, 97.0, 124.0, 146.0, 176.0, 208.0, 238.0, 262.0]

var people: SurfaceTool
var shade: SurfaceTool


## The Solasi's stills and benches are not here: glass trees and kneeling groups.
func _obstacles(props: Node) -> void:
	var r: Dictionary = b.z["rath"]
	var i := 0
	for q in r["trees"]:
		_begin(Vector2(q[0], q[1]))
		_glass_tree(i)
		_end(props, "tree_%02d" % i, 0.8)
		i += 1
	_rose_beds(props)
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
			var away: float = b.lerp_field(b.sd_walk, p.x + q.x, p.y + q.y)
			if away > 0.6:
				_kneeler(gp(q.x, q.y), a + PI, away > 1.4)
		_end(props, "court_%02d" % made, 0.0)
		made += 1


# --- shared pieces ------------------------------------------------------------


## The courtiers of a landmark are a mesh of their own that casts no shadow: a plain
## body stands in each of them for that (every light draws its shadows again, and a
## hall of finely cut people cost more there than the rest of the rath together).
func _end(props: Node, name: String, block: float) -> void:
	super(props, name, block)
	if people == null:
		return
	var at := props.get_node("LM_%s" % name)
	for part: Array in [[people, "Court"], [shade, "CourtShade"]]:
		var mesh := (part[0] as SurfaceTool).commit()
		mesh.surface_set_material(0, mats["glass"])
		b.save_res(mesh, "mesh_lm_%s_%s" % [name, String(part[1]).to_snake_case()])
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part[1] == "Court"
			else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		)
		b.add(at, mi, part[1])
	people = null
	shade = null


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
	var whole := h > full - 0.3
	var walls: RefCounted = d.call("masons")
	walls.call("drum", st, o, origin + Vector2(x, -z), r, 1.0, h, whole)
	if not whole:
		for k in range(18):
			rng.randf()  # the old drum's draws, so what follows stays as it was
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
func _kneeler(at: Vector3, yaw: float, may_bow := false) -> void:
	if people == null:
		people = SurfaceTool.new()
		people.begin(Mesh.PRIMITIVE_TRIANGLES)
		shade = SurfaceTool.new()
		shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := _glass()
	var s := rng.randf_range(0.92, 1.1)
	var o := Transform3D(Basis(Vector3.UP, yaw - PI * 0.5).scaled(Vector3.ONE * s), at)
	var who := hash((origin + Vector2(at.x, -at.z)).snappedf(0.05))
	COURT.courtier(people, o, who, may_bow)
	COURT.shade(shade, o, who, may_bow)
	COURT.pool(g, o, who)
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
			_banner(gp(sx * 5.6, 0) + Vector3(0, h - 0.8, 2.98), 1.5, 4.2)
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
			_banner(gp(p.x, p.y) + Vector3(0.3, h - 0.9, 2.58), 1.4, 4.0)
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
	## The Queen's garden: bronze trees that bore emberlight for fruit (rath_garden.gd).
	var garden: RefCounted = GARDEN.new(st, _glass(), rng)
	# Two stand between the camera and the fight: their crowns are thinner.
	garden.call("tree", [1, 2, 0, 3][i % 4], [1.0, 0.45, 1.0, 0.6][i % 4])
	garden.call("litter", func(x: float, z: float) -> float: return gp(x, -z).y, 0.95, 2.6, 26)


## Rose beds along the garden's edge, off the walked ground.
func _rose_beds(props: Node) -> void:
	var c := Vector2.ZERO
	var r := Vector2.ONE
	for cl: Dictionary in b.z["clearings"]:
		if cl["name"] == "glass_garden":
			c = Vector2(cl["center"][0], cl["center"][1])
			r = Vector2(cl["radii"][0], cl["radii"][1])
	for k in range(BEDS.size()):
		var a := deg_to_rad(BEDS[k])
		var p := c + Vector2(cos(a) * r.x, sin(a) * r.y)
		var out := Vector2(cos(a) / r.x, sin(a) / r.y).normalized()
		while b.lerp_field(b.sd_walk, p.x, p.y) < 1.1:
			p += out * 0.1
		_begin(p)
		var high: float = d.call("cap_at", p.x, p.y)
		var o := Transform3D(Basis(Vector3.UP, out.angle() + PI * 0.5), gp(0, 0))
		var garden: RefCounted = GARDEN.new(st, null, rng)
		garden.call("rose_bed", o, 3.0 if k % 2 else 2.3, high)
		_end(props, "rose_bed_%d" % k, 0.0)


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


func _lm_dawn_terrace() -> void:
	## The balustrade round the west edge, the stone the Beacon Road was measured from
	## in the middle of it, and the road itself drawn in bronze in the floor.
	var garden: RefCounted = GARDEN.new(st, null, rng)
	var floor_y := gp(0, 0).y
	var o := Transform3D(Basis(), Vector3(0, floor_y, 0))
	var r := 8.9
	for k in range(TERRACE_PIERS.size()):
		var a := deg_to_rad(TERRACE_PIERS[k])
		var at := Vector3(cos(a), 0, -sin(a)) * r + Vector3(0, floor_y, 0)
		garden.call("pier", Transform3D(Basis(Vector3.UP, a), at), k not in [1, 4])
		if k == TERRACE_PIERS.size() - 1 or k == 2:
			continue  # the road stone stands between the third and the fourth
		var inset := 0.33 / r
		var to := deg_to_rad(TERRACE_PIERS[k + 1])
		garden.call("balustrade", o, r, a + inset, to - inset, k in [0, 4])
		if k in [0, 4]:
			var mid := (a + to) * 0.5
			garden.call("thrown_down", _lying_outside(mid, r), 9)
	var head := deg_to_rad((TERRACE_PIERS[2] + TERRACE_PIERS[3]) * 0.5)
	var spot := Vector2.from_angle(head) * (r + 0.3)
	var place := Transform3D(Basis(Vector3.UP, head + PI * 1.5), Vector3(spot.x, floor_y, -spot.y))
	garden.call("road_stone", place, 2.9)
	_road_in_the_floor(spot * 0.84)


## Places for what fell off the balustrade at angle `mid`, none on top of another.
func _lying_outside(mid: float, r: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for tries in range(200):
		var p := Vector2.from_angle(mid + rng.randf_range(-0.28, 0.28))
		p *= r + rng.randf_range(0.9, 3.4)
		var at := gp(p.x, p.y)
		if out.all(func(o: Transform3D) -> bool: return o.origin.distance_to(at) > 0.95):
			out.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at))
	return out


## The Beacon Road as her surveyors drew it: one wandering line from the stone to the
## bronze ray that leaves the hall by its west door, and a worn ring with her star in it
## for every beacon on the way.
func _road_in_the_floor(from: Vector2) -> void:
	var turns: Array[Vector2] = [from, Vector2(-5.2, 2.2), Vector2(-1.6, 3.4), Vector2(0.6, -0.6)]
	turns.append_array([Vector2(3.8, 1.5), ROAD_END])
	var sizes := [0.0, 0.5, 0.62, 0.46, 0.56, 0.6]
	for i in range(turns.size() - 1):
		var before := turns[maxi(i - 1, 0)]
		var after := turns[mini(i + 2, turns.size() - 1)]
		var line: Array[Vector2] = []
		for k in range(65):
			var p := turns[i].cubic_interpolate(turns[i + 1], before, after, k / 64.0)
			# It runs up to each ring and no further.
			if p.distance_to(turns[i]) > sizes[i] and p.distance_to(turns[i + 1]) > sizes[i + 1]:
				line.append(p)
		for k in range(0, line.size() - 1, 6):
			var p := line[k]
			var q := line[mini(k + 6, line.size() - 1)]
			_inlay(origin, p.angle(), p.length(), q.angle(), q.length(), 0.12)
	for i in range(1, turns.size()):
		var c := origin + turns[i]
		var lost := rng.randi_range(0, 23)
		for k in range(24):
			if posmod(k - lost, 24) > 3:  # a stretch of every ring is prised up
				_inlay(c, TAU * k / 24.0, sizes[i], TAU * (k + 1) / 24.0, sizes[i], 0.07)
		for k in range(8):
			var tip: float = sizes[i] * (0.5 if k % 2 else 0.8)
			_inlay(c, TAU * k / 8.0, 0.06, TAU * k / 8.0, tip, 0.09)
