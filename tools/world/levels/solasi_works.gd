extends "res://tools/world/levels/city_landmarks.gd"
## The Solasi's workshops (World & Levels tool, not shipped): the beehive glass
## furnace, the annealing oven, stills, the still-house and its wheel, clay
## retorts, bridges, glassblowers' benches, physic beds and the book pyre.
## Original work.

## A bridge over the leat: from the deck's edge to the middle of its parapet, from its
## middle to a pier at the end, and the height of a pier's top. In metres.
const PARAPET := 0.32
const PIER := 4.8
const PIER_TOP := 1.37
const ASHLAR := Color(0.47, 0.45, 0.41, 1.0)
const KERB := Color(0.5, 0.48, 0.44, 0.0)
const PAVING := Color(0.4, 0.385, 0.35, 0.25)
const COPPER := Color(0.33, 0.17, 0.11, 0.0)
const COPPER_DARK := Color(0.19, 0.1, 0.075, 0.0)
const BRASS := Color(0.56, 0.44, 0.22, 0.0)
const INLAY := Color(0.42, 0.33, 0.18, 0.0)
const FIRECLAY := Color(0.42, 0.31, 0.25, 0.0)
const SLATE := Color(0.13, 0.135, 0.155, 0.12)
const PARCHMENT := Color(0.56, 0.5, 0.38, 0.0)
const VEIN := Color(0.8, 0.0, 0.0, 1.0)
const BINDINGS := [
	Color(0.25, 0.1, 0.07, 0.0), Color(0.1, 0.13, 0.22, 0.0), Color(0.24, 0.18, 0.1, 0.0)
]


func _crater_rim(_props: Node) -> void:
	pass


## The cover standing on the floor, in the layout's order: stills, benches, beds.
func _obstacles(props: Node) -> void:
	var s: Dictionary = b.z["solasi"]
	var i := 0
	for q in s["stills"]:
		_begin(Vector2(q[0], q[1]))
		_still(i)
		_end(props, "still_%02d" % i, 1.35)
		i += 1
	i = 0
	for q in s["benches"]:
		_begin(Vector2(q[0], q[1]))
		_marver_bench(Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])), Vector3.ZERO), i)
		_end(props, "bench_%02d" % i, 0.95)
		i += 1
	i = 0
	for q in s["beds"]:
		_begin(Vector2(q[0], q[1]))
		_physic_bed(Transform3D(Basis(Vector3.UP, deg_to_rad(q[2])), Vector3.ZERO))
		_end(props, "bed_%02d" % i, 1.25)
		i += 1
	call("add_lens", props, "great_lens")


# gdlint:ignore = class-definitions-order
const FURNACE := preload("res://tools/world/levels/solasi_furnace.gd")
# gdlint:ignore = class-definitions-order
const GLASSWORKS := preload("res://tools/world/levels/solasi_glassworks.gd")


func _lm_glass_furnace() -> void:
	## A beehive of run fireclay on laid stone, its working mouths glowing at the yard.
	FURNACE.new(self).furnace()


func _marver_bench(xf: Transform3D, i: int) -> void:
	GLASSWORKS.new(self).bench(xf, i)


func _lm_lehr() -> void:
	## A long brick vault, one bay fallen in, with trays of lamps nobody took out.
	GLASSWORKS.new(self).lehr()


# gdlint:ignore = class-definitions-order
const STILLWORKS := preload("res://tools/world/levels/solasi_stillworks.gd")
# gdlint:ignore = class-definitions-order
const STILLHOUSE := preload("res://tools/world/levels/solasi_stillhouse.gd")


## A copper pot still on a brick hearth: onion head, swan neck, worm tub.
func _still(i: int) -> void:
	STILLWORKS.new(self).still(i)


func _lm_still_house() -> void:
	STILLHOUSE.new(self).house()


func _lm_leat_wheel() -> void:
	STILLHOUSE.new(self).wheel()


func _lm_retort_wall() -> void:
	STILLHOUSE.new(self).retorts()


## Metres from the middle of a bridge's deck to its edge.
static func half_deck(builder: Object, at: Vector2) -> float:
	var half := 0.0
	for i in range(12):
		if float(builder.lerp_field(builder.sd_walk, at.x, at.y + i * 0.25)) < 0.05:
			half = i * 0.25
	return half


func _lm_leat_bridge() -> void:
	## Piers, parapets and deck edge are fixed: lamps stand on the far piers.
	STILLHOUSE.new(self).bridge(half_deck(b, origin) + PARAPET, PIER, PIER_TOP)


func _book(at: Vector3, yaw: float) -> void:
	var xf := Transform3D(
		Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)), at
	)
	var col: Color = BINDINGS[rng.randi() % BINDINGS.size()]
	KIT.box(st, xf, Vector3.ZERO, Vector3(0.38, 0.1, 0.28), col)
	KIT.box(st, xf, Vector3(0.02, 0, 0.01), Vector3(0.36, 0.07, 0.29), PARCHMENT)


func _lm_book_pyre() -> void:
	for k in range(150):
		var a := rng.randf() * TAU
		var r := 1.6 * sqrt(rng.randf())
		var h := (1.0 - r / 1.7) * 1.1 * rng.randf_range(0.6, 1.0)
		if rng.randf() < 0.3:
			KIT.rubble(
				_fire() if rng.randf() < 0.5 else st,
				Vector3(cos(a) * r, h, sin(a) * r),
				Vector3(0.2, 0.08, 0.16),
				COAL if rng.randf() < 0.6 else CHAR,
				rng
			)
		else:
			_book(Vector3(cos(a) * r, h + 0.05, sin(a) * r), rng.randf() * TAU)
	for k in range(5):
		var a := TAU * k / 5.0
		KIT.beam(
			st,
			Vector3(cos(a) * 1.7, 0, sin(a) * 1.7),
			Vector3(cos(a) * 0.3, 1.7, sin(a) * 0.3),
			0.12,
			CHAR
		)
	for k in range(70):
		var p := gp(rng.randf_range(-6, 6), rng.randf_range(-6, 5), 0.05)
		var u := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.14
		var v := Vector3(-u.z, 0.02, u.x) * 0.75
		KIT.quad(st, p, p + u, p + u + v, p + v, PARCHMENT * rng.randf_range(0.6, 1.0), Vector3.UP)


func _physic_bed(xf: Transform3D) -> void:
	for sz in [-1.0, 1.0]:
		KIT.box(st, xf, Vector3(0, 0.22, sz * 0.75), Vector3(2.3, 0.45, 0.1), TIMBER)
	for sx in [-1.0, 1.0]:
		KIT.box(st, xf, Vector3(sx * 1.15, 0.22, 0), Vector3(0.1, 0.5, 1.5), TIMBER)
	KIT.box(st, xf, Vector3(0, 0.18, 0), Vector3(2.2, 0.36, 1.4), Color(0.13, 0.11, 0.095, 0.0))
	for k in range(34):
		var p := Vector3(rng.randf_range(-1.0, 1.0), 0.36, rng.randf_range(-0.6, 0.6))
		var lean := Vector3(
			rng.randf_range(-0.25, 0.25), rng.randf_range(0.3, 0.75), rng.randf_range(-0.25, 0.25)
		)
		KIT.beam(st, xf * p, xf * (p + lean), 0.03, Color(0.33, 0.31, 0.28, 0.0))


func _lm_dead_beds() -> void:
	## More beds round the rim of the close, off the floor.
	for k in range(9):
		var a := TAU * k / 9.0 + 0.25
		var p := Vector2(cos(a) * 13.4, sin(a) * 11.2)
		if b.lerp_field(b.sd_walk, origin.x + p.x, origin.y + p.y) < 1.0:
			continue
		if float(d.call("cap_at", origin.x + p.x, origin.y + p.y)) < 0.8:
			continue
		_physic_bed(Transform3D(Basis(Vector3.UP, a + PI * 0.5), gp(p.x, p.y)))
