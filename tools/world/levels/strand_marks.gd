extends "res://tools/world/levels/coast_houses.gd"
## The way-marks of the Drowned Strand (World & Levels tool, not shipped): what Ballywrack
## sets up along its shore for whoever the sea throws out alive. Whalebone, oars, a stem
## post or driftwood, wedged in a cairn of beach stones, hung with madder rags and net
## floats, each holding a pot of embers; some have burnt out. They stand on the edge of the
## way that is up the screen, so their light lies before the hero. Listed in the layout
## ("way_marks" under "strand"); coast_light.gd lights them. References: the iron cressets
## and fire-baskets of old harbours, whale-jaw arches, rag trees at holy wells, and the
## starting-wreck concept pack. Original work; the custom is PROPOSED for Story.

const CHAIN := Color(0.075, 0.07, 0.07, 0.0)
const CORK := Color(0.5, 0.39, 0.23, 0.0)
const RAG := Color(0.17, 0.045, 0.036, 0.0)
const ASH := Color(0.36, 0.35, 0.33, 0.0)
const DRY_BONE := Color(0.62, 0.59, 0.49, 0.0)
const DRIFT := Color(0.37, 0.345, 0.3, 0.0)
## Turned this far, a piece looks at the game camera: x runs right on the screen.
const TO_SCREEN := 45.0

## Embers of the mark being built, a mesh of their own.
var coals: SurfaceTool
var burning := true


## Sets up every mark of the layout: [name, kind, x, y, turn, height, 1 burning or 0 cold].
func build(holder: Node) -> void:
	for q: Array in b.z["strand"].get("way_marks", []):
		_mark(holder, q)


func _mark(holder: Node, q: Array) -> void:
	begin(q[2], q[3], null, TO_SCREEN + float(q[4]))
	if float(d.get("rock").call("top_at", q[2], q[3])) > xf.origin.y + 0.15:
		push_warning("way-mark %s stands in the rock" % q[0])
	coals = SurfaceTool.new()
	coals.begin(Mesh.PRIMITIVE_TRIANGLES)
	burning = int(q[6]) > 0
	_wedge()
	call("_of_" + String(q[1]), float(q[5]))
	finish(holder, "WayMark_%s" % q[0], b.call("_cyl", 0.55, 2.0), _lift(1.0))
	# coast_light.gd finds the fire, or the cold ash, by this mesh.
	st = coals
	finish(holder, "WayMark_%s_fire" % q[0])


# --- four ways to hold up a fire ----------------------------------------------


## Half of a whale's jaw arch, bowed over the way with the pot hung from its tip; the
## other jaw broke off short.
func _of_jaw(tall: float) -> void:
	var pts := []
	var thick := []
	for k in range(13):
		var u := k / 12.0
		var bow := -0.42 - 0.3 * sin(u * PI * 0.8) + 1.5 * pow(u, 2.4)
		pts.append(Vector3(bow, -0.25 + (tall + 0.25) * sin(u * 1.95), 0.1 * u))
		thick.append(lerpf(0.21, 0.05, pow(u, 1.1)))
	round_wood(pts, thick, DRY_BONE, 9)
	var stump := [Vector3(0.45, -0.2, -0.15), Vector3(0.62, 0.4, -0.2), Vector3(0.64, 0.85, -0.22)]
	round_wood(stump, [0.17, 0.15, 0.12], DRY_BONE * 0.85, 8)
	_snapped(stump[2], Vector3(0.05, 1, 0), 0.11, 0.25)
	_lash(pts[11], pts[11] - pts[10], float(thick[11]) + 0.02)
	_hung_pot(pts[11] - Vector3(0, 0.06, 0), 0.55)
	for k: int in [5, 8]:
		_lash(pts[k], pts[k + 1] - pts[k], float(thick[k]) + 0.01)
		_rag(pts[k] + Vector3(-float(thick[k]), 0, 0.05), rng.randf_range(0.55, 0.8), 0.2)
	_floats(pts[6] + Vector3(-0.2, 0, 0.05), 3)


## Two oars crossed and lashed, blades up, an iron basket of fire hung under the crossing
## and rags on a line between the blades.
func _of_oars(tall: float) -> void:
	var tips := []
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 0.62, -0.2, s * 0.1)
		var lean := rng.randf_range(-0.1, 0.1)
		var short := 0.93 if s > 0.0 else 1.0
		var top := Vector3(-s * 0.72 + lean, tall * short, -s * 0.08)
		_long_oar(foot, top)
		tips.append(foot.lerp(top, 0.93))
	# Where they cross, both lean through the middle.
	var high := tall * 0.57
	for k in range(4):
		_lash(Vector3(0, high - 0.1 + k * 0.06, 0), Vector3.UP, 0.15 - 0.01 * k)
	_line(tips[0], tips[1], 0.12, 0.035)
	for k in range(3):
		var at: Vector3 = (tips[0] as Vector3).lerp(tips[1], 0.22 + 0.28 * k)
		_rag(at - Vector3(0, 0.1, 0), rng.randf_range(0.4, 0.55), 0.15)
	_hung_pot(Vector3(0, high - 0.05, 0.22), 0.15)
	_floats(Vector3(0.36, high * 0.62, 0.1), 3)


## A ship's stem, snapped off at the neck, the ends of her strakes still on one side and
## a niche cut through it for the fire.
func _of_stem(tall: float) -> void:
	const SILL := 1.38
	const LINTEL := 2.0
	var side := Vector3.RIGHT
	var wood := WET_OAK.lerp(GREY_OAK, 0.35)
	var at := func(h: float) -> Vector3:
		return Vector3(0.1 - 0.85 * pow(maxf(h, 0.0) / tall, 2.6), h, 0)
	var low := []
	for k in range(6):
		low.append(at.call(lerpf(-0.3, SILL, k / 5.0)))
	sweep(low, side, Vector2(0.5, 0.42), Vector2(0.46, 0.4), wood)
	var high := []
	for k in range(5):
		high.append(at.call(lerpf(LINTEL, tall, k / 4.0)))
	sweep(high, side, Vector2(0.44, 0.38), Vector2(0.26, 0.28), wood)
	_snapped(high[4], high[4] - high[3], 0.17, 0.4)
	# The niche: two cheeks, a back black with soot, and a lid of slate against the rain.
	for s: float in [-1.0, 1.0]:
		var cheek := Vector3(s * 0.2, 0, 0)
		var from: Vector3 = (at.call(SILL) as Vector3) + cheek
		var to: Vector3 = (at.call(LINTEL) as Vector3) + cheek
		sweep([from, to], side, Vector2(0.08, 0.4), Vector2(0.08, 0.38), wood * 0.85)
	var back: Vector3 = at.call((SILL + LINTEL) * 0.5)
	KIT.box(st, Transform3D(), back + Vector3(0, 0, -0.17), Vector3(0.4, 0.66, 0.05), CHAR)
	var lid := Transform3D(Basis(Vector3.RIGHT, 0.28), at.call(LINTEL))
	KIT.box(st, lid, Vector3(0, 0.03, 0.12), Vector3(0.74, 0.06, 0.56), BASALT * 1.3)
	_pot((at.call(SILL) as Vector3) + Vector3(0, 0.02, 0.1), 0.19)
	# A scrap of her bow: lapped strakes running back from the stem, torn off at every length.
	for k in range(4):
		var h := 0.42 + 0.235 * k
		var long: float = [0.75, 1.25, 1.05, 0.6][k] * rng.randf_range(0.9, 1.1)
		var pts := []
		for j in range(4):
			var u := j / 3.0
			var out := Vector3(0.12 + long * u, h - 0.16 * u * u, 0.1 - 0.34 * u * u)
			pts.append(out + (at.call(h) as Vector3) * Vector3(1, 0, 1))
		var tone := WET_OAK.lerp(GREY_OAK, rng.randf_range(0.1, 0.5))
		sweep(pts, Vector3.UP, Vector2(0.27, 0.06), Vector2(0.24, 0.05), tone)
		var tip: Vector3 = pts[3]
		var lap := Vector3(0, 0.12, 0)
		_tear(tip - lap, tip + lap, tip - pts[2], Vector3(0, 0, 1), 0.34, tone)
	for h: float in [tall * 0.88, 1.24]:
		_lash(at.call(h), Vector3(-0.3, 1, 0), 0.25)
	_rag((at.call(tall * 0.88) as Vector3) + Vector3(0.2, 0, 0.16), 0.7, 0.2)
	_rag((at.call(1.24) as Vector3) + Vector3(-0.27, 0, 0.14), 0.55, 0.18)
	_floats((at.call(tall * 0.86) as Vector3) + Vector3(-0.22, 0, 0.16), 3)


## Three crooked lengths of driftwood tied at the head, an iron pot on a chain between
## them. Burnt out, one leg has slipped and the pot lies tipped on the stones.
func _of_tripod(tall: float) -> void:
	var neck := Vector3(0.05, tall * 0.84, 0)
	var turn := rng.randf_range(-0.25, 0.25)
	for k in range(3):
		var ang := turn + PI * 0.5 + TAU * (k + 0.5) / 3.0
		var foot := on_ground(cos(ang) * 0.82, sin(ang) * 0.82, -0.15)
		var past := neck + (neck - foot).normalized() * rng.randf_range(0.3, 0.75)
		if not burning and k == 1:
			foot = on_ground(1.15, 0.5, 0.1)
			past = on_ground(-1.0, 0.75, 0.16)
		var bent := Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
		var pts := [foot, foot.lerp(past, 0.3) + bent, foot.lerp(past, 0.62) - bent * 0.6, past]
		var r := rng.randf_range(0.085, 0.11)
		round_wood(pts, [r * 1.15, r, r * 0.85, r * 0.5], DRIFT * rng.randf_range(0.85, 1.1), 8)
		if k == 0:  # the stub of a branch
			var fork: Vector3 = pts[2]
			round_wood([fork, fork + Vector3(-0.32, 0.3, 0.05)], [0.055, 0.03], DRIFT, 6)
	for k in range(4):
		_lash(neck + Vector3(0, -0.09 + 0.06 * k, 0), Vector3.UP, 0.17)
	if burning:
		_hung_pot(neck, tall * 0.84 - 1.55)
	else:
		_pot(on_ground(0.32, 0.42, 0.24), 0.28, 0.9)
		_chain(neck, neck + Vector3(0.1, -0.8, 0.1))
	_rag(neck + Vector3(-0.15, 0, 0.12), 0.62, 0.22)
	_rag(neck + Vector3(0.18, 0.04, 0.1), 0.45, 0.18)
	_floats(neck + Vector3(-0.3, -0.5, 0.2), 3)


# --- what they are made of ----------------------------------------------------


## The cairn that holds the foot: big stones in a ring, smaller ones laid in over them.
func _wedge() -> void:
	for ring: Array in [[0.58, 9, 0.22, 0.04], [0.36, 7, 0.18, 0.17], [0.14, 3, 0.15, 0.28]]:
		var n: int = ring[1]
		for k in range(n):
			var ang := TAU * (k + rng.randf_range(-0.25, 0.25)) / n + float(ring[0]) * 5.0
			var far := float(ring[0]) * rng.randf_range(0.88, 1.12)
			var big := float(ring[2]) * rng.randf_range(0.8, 1.3)
			var tone := BOULDER.lerp(FIELD, rng.randf()) * 1.1
			var at := on_ground(cos(ang) * far, sin(ang) * far, ring[3])
			SHORE.stone(st, at, Vector3(big * 1.2, big * 0.72, big), tone, rng, 3, 0.5)
	for k in range(6):
		var ang := rng.randf() * TAU
		var at := on_ground(cos(ang) * 1.05, sin(ang) * 1.0, 0.02)
		SHORE.stone(st, at, Vector3(0.13, 0.08, 0.1), FIELD, rng, 2)


func _long_oar(foot: Vector3, top: Vector3) -> void:
	var neck := foot.lerp(top, 0.62)
	round_wood([foot, neck], [0.06, 0.055], DRIFT * 0.95, 8)
	var flat := Vector3(0.95, 0, 0.3).normalized()
	var wide := foot.lerp(top, 0.74)
	var near := foot.lerp(top, 0.9)
	sweep([neck, wide], flat, Vector2(0.1, 0.09), Vector2(0.25, 0.06), DRIFT)
	sweep([wide, near], flat, Vector2(0.25, 0.06), Vector2(0.3, 0.045), DRIFT * 1.05)
	sweep([near, top], flat, Vector2(0.3, 0.045), Vector2(0.22, 0.04), DRIFT * 1.1)


## A few turns of rope round a timber that runs along `way`.
func _lash(at: Vector3, way: Vector3, r: float) -> void:
	var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
	var pts := []
	var thick := []
	for k in range(25):
		var ang := TAU * k / 8.0
		pts.append(at + turn * Vector3(cos(ang) * r, (k / 24.0 - 0.5) * 0.12, sin(ang) * r))
		thick.append(0.028)
	SHORE.tube(st, pts, thick, ROPE * 1.05, 4)


## A torn strip of madder wool, lifted by the wind off the sea.
func _rag(at: Vector3, drop: float, wide: float) -> void:
	drop *= 0.6
	wide *= 0.6
	var blow := rng.randf_range(0.25, 0.5)
	var phase := rng.randf() * TAU
	var rows := []
	for k in range(7):
		var v := k / 6.0
		var mid := at + Vector3(blow * v * v * drop, -drop * v * (1.0 - 0.2 * blow * v), 0.06)
		mid.z += 0.05 * sin(v * 6.0 + phase)
		var half := wide * (0.3 + 0.35 * v) * (0.9 + 0.2 * sin(k * 2.4 + phase))
		var skew := 0.09 * sin(v * 5.0 + phase)
		rows.append([mid + Vector3(-half, 0, skew), mid + Vector3(half, 0.03, -skew)])
	for k in range(6):
		var tone := RAG * (0.85 + 0.35 * sin(k * 1.9 + phase))
		tone.a = 0.0
		var p: Array = rows[k]
		var q: Array = rows[k + 1]
		for s: float in [1.0, -1.0]:
			var lit_side := tone if s > 0.0 else tone * 0.7
			if k == 5:  # the hem is torn to a swallowtail
				var notch: Vector3 = (p[0] + p[1]) * 0.5
				KIT.tri(st, p[0], notch, q[0], lit_side, Vector3(0, 0, s))
				KIT.tri(st, notch, p[1], q[1], lit_side, Vector3(0, 0, s))
			else:
				KIT.quad(st, p[0], p[1], q[1], q[0], lit_side, Vector3(0, 0, s))


## Net corks on a string.
func _floats(at: Vector3, count: int) -> void:
	var end := at - Vector3(0, 0.16 + 0.19 * count, 0)
	SHORE.tube(st, [at, end], [0.016, 0.016], ROPE, 4)
	for k in range(count):
		var tone := CORK if k % 3 != 1 else TARRED * 1.4
		var p := at - Vector3(rng.randf_range(-0.02, 0.02), 0.2 + 0.18 * k, 0)
		SHORE.stone(st, p, Vector3(0.1, 0.085, 0.1), tone, rng, 2)


func _chain(from: Vector3, to: Vector3) -> void:
	var n := maxi(2, int(from.distance_to(to) / 0.09))
	for k in range(n):
		var a := from.lerp(to, float(k) / n)
		KIT.beam(st, a, from.lerp(to, (k + 0.8) / n), 0.05 if k % 2 else 0.03, CHAIN)


## A pot on three chains that meet `drop` metres above its rim.
func _hung_pot(hook: Vector3, drop: float) -> void:
	const R := 0.29
	var rim := hook - Vector3(0, drop + 0.18, 0)
	_chain(hook, hook - Vector3(0, drop * 0.45, 0))
	for k in range(3):
		var ang := TAU * k / 3.0 + 0.5
		_chain(hook - Vector3(0, drop * 0.45, 0), rim + Vector3(cos(ang) * R, 0, sin(ang) * R))
	_pot(rim - Vector3(0, 0.3, 0), R)


## An iron fire-pot with its foot at `at`: a pierced bowl, heaped with embers if it burns,
## grey with ash if not. `tip` lays it over toward the way.
func _pot(at: Vector3, r: float, tip := 0.0) -> void:
	var t := Transform3D(Basis(Vector3.RIGHT, tip), at)
	var tall := r * 1.05
	var rings := [[0.0, 0.5], [0.3, 0.86], [0.7, 1.0], [1.0, 0.96]]
	for k in range(3):
		var foot := Vector3(0, float(rings[k][0]) * tall, 0)
		var high := (float(rings[k + 1][0]) - float(rings[k][0])) * tall
		var r0 := float(rings[k][1]) * r
		KIT.prism(st, t, foot, r0, float(rings[k + 1][1]) * r, high, 12, IRON, CHAR)
	var lip := []
	var thick := []
	for k in range(13):
		var ang := TAU * k / 12.0
		lip.append(t * Vector3(cos(ang) * r, tall, sin(ang) * r))
		thick.append(0.028)
	SHORE.tube(st, lip, thick, IRON * 1.5, 5)
	for k in range(13):
		var ang := k * 2.4
		var far := r * 0.72 * sqrt(k / 13.0)
		var p := Vector3(cos(ang) * far, tall * (1.18 - 0.35 * far / r), sin(ang) * far)
		var size := Vector3(0.3, 0.24, 0.27) * r * rng.randf_range(0.8, 1.2)
		var dead := k % 4 == 3
		SHORE.stone(st if dead else coals, t * p, size, CHAR * 2.0 if dead else ASH, rng, 2)
	if not burning:
		return
	# Slots cut in the bowl, for the draught.
	for k in range(9):
		var ang := TAU * k / 9.0
		var turn := Transform3D(Basis(Vector3.UP, ang), Vector3(0, tall * 0.5, 0))
		var hole := Vector3(r * 0.07 + 0.02, tall * 0.34, 0.03)
		KIT.box(coals, t * turn, Vector3(0, 0, r * 0.95), hole, COAL)
