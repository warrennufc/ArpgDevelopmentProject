extends "res://tools/world/levels/kilfarrow_people.gd"
## PLACEHOLDER people for the Thorn Abbey (World & Levels tool, not shipped; called by
## abbey_folk.gd): the shared still figures, dressed as the last of a drowned convent and
## busy keeping one room of it alive: turf on the fire, broth for the sick, a rosary, and
## candles dipped in the garden.
##
## References: the black veil over a white wimple and the white veil of a lay sister in
## late medieval nunneries, the dipping of tallow candles from a rod ("broach") over a
## vat, and the Thorn Abbey concept view. Original work.

const TURF := Color(0.15, 0.09, 0.05)
const TALLOW := Color(0.5, 0.45, 0.33)
const BONE := Color(0.45, 0.4, 0.3)
const VEIL := Color(0.05, 0.047, 0.055)
## Turns a standing figure onto its back: head toward +z, face up.
const ON_HER_BACK := Basis(Vector3.RIGHT, Vector3(0, 0, 1), Vector3(0, -1, 0))
## How high the middle of a body lies over the ground on a straw pallet, in metres.
const PALLET := 0.34


func draw(surface: SurfaceTool, look: Dictionary, seed_value: int) -> void:
	if look["pose"] != "lie":
		super(surface, look, seed_value)
		return
	var laid := look.duplicate()
	laid["pose"] = "stand"
	frame = Transform3D(ON_HER_BACK, Vector3(0, PALLET, 0))
	super(surface, laid, seed_value)
	_blanket(look["blanket"])
	frame = Transform3D()


## Someone lying down has nothing under the wool but a shape: skirts would poke out of it.
func _legs(pose: String, s: Array, look: Dictionary) -> void:
	if not look.has("blanket"):
		super(pose, s, look)


func _skirt(pose: String, s: Array, waist: Vector3, look: Dictionary) -> void:
	if not look.has("blanket"):
		super(pose, s, waist, look)


## Left wrist, right wrist, and where each hand points; draws what they hold.
func _hands(does: String, c: Vector3, pose: String, look: Dictionary) -> Array[Vector3]:
	var held: Array[Vector3] = []
	match does:
		"feed_fire":
			held = _feed_fire(c)
		"dip":
			held = _dip_candles(c)
		"broth":
			held = _spoon_broth(c)
		"beads":
			held = _tell_beads(c)
		_:
			held = super(does, c, pose, look)
	return held


## A sod of turf held out to the fire in both hands, and the creel it came from.
func _feed_fire(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.02, -0.13, -0.52)
	_limb([p + Vector3(-0.2, 0, 0), p + Vector3(0.2, 0.015, 0)], [0.075, 0.068], TURF, 5)
	_basket(Vector3(0.52, 0.0, 0.05), 0.24, 0.3, TURF)
	return [
		p + Vector3(-0.17, 0.02, 0.13),
		p + Vector3(0.17, 0.03, 0.13),
		p + Vector3(-0.15, 0.0, 0.0),
		p + Vector3(0.15, 0.01, 0.0)
	]


## A rod with a row of candles on their wicks, lifted dripping from the vat.
func _dip_candles(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.0, 0.06, -0.58)
	var end := Vector3(0.4, 0, 0)
	_limb([p - end, p + end], [0.013, 0.013], WOOD * 2.0, 6)
	for k in range(7):
		var top := p + Vector3(-0.27 + 0.09 * k, 0, 0)
		_limb([top, top + Vector3(0, -0.08, 0)], [0.005, 0.005], LINEN, 4)
		_limb(
			[
				top + Vector3(0, -0.08, 0),
				top + Vector3(0, -0.2, 0),
				top + Vector3(0, -0.36 - 0.015 * (k % 2), 0)
			],
			[0.012, 0.02, 0.024],
			TALLOW,
			7
		)
	return [
		p + Vector3(-0.35, -0.02, 0.1),
		p + Vector3(0.35, -0.02, 0.1),
		p + Vector3(-0.35, 0.0, 0.0),
		p + Vector3(0.35, 0.0, 0.0)
	]


## A bowl in the left hand and a spoon on its way to someone's mouth.
func _spoon_broth(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(-0.1, -0.14, -0.31)
	_tube(
		[
			[p + Vector3(0, -0.04, 0), 0.045, 0.045],
			[p, 0.085, 0.085],
			[p + Vector3(0, 0.045, 0), 0.105, 0.105],
			[p + Vector3(0, 0.03, 0), 0.085, 0.085]
		],
		WOOD * 2.2,
		{"flat": true, "sub": 1}
	)
	var r := c + Vector3(0.13, -0.22, -0.5)
	var bowl := r + Vector3(-0.04, -0.06, -0.2)
	_limb([r + Vector3(0, 0.0, -0.05), bowl], [0.009, 0.009], WOOD * 2.4, 4)
	_limb([bowl, bowl + Vector3(-0.01, 0, -0.035)], [0.022, 0.018], WOOD * 2.4, 5)
	return [
		p + Vector3(-0.08, -0.02, 0.1), r, p + Vector3(0.0, -0.05, 0.02), r + Vector3(0, 0.0, -0.1)
	]


## A loop of paternoster beads over the lap, run through both hands.
func _tell_beads(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0, -0.02, -0.37)
	for k in range(15):
		var a := lerpf(0.0, PI, k / 14.0)
		var at := p + Vector3(-cos(a) * 0.09, -0.15 * sin(a), -0.09 - 0.05 * sin(a))
		var bead := 0.024 if k % 7 == 0 else 0.017
		_limb([at, at + Vector3(0.004, 0, 0)], [bead, bead], BRASS if k % 7 == 0 else BONE, 4)
	var cross := p + Vector3(0, -0.17, -0.15)
	_limb([cross, cross + Vector3(0, -0.11, 0)], [0.012, 0.012], BRASS, 4)
	_limb(
		[cross + Vector3(-0.034, -0.035, 0), cross + Vector3(0.034, -0.035, 0)],
		[0.011, 0.011],
		BRASS,
		4
	)
	return [
		p + Vector3(-0.1, 0.02, 0.04),
		p + Vector3(0.1, 0.03, 0.04),
		p + Vector3(-0.06, 0.0, -0.06),
		p + Vector3(0.06, 0.01, -0.06)
	]


## Wool drawn up to the breast of someone lying down, tucked in at both sides.
func _blanket(col: Color) -> void:
	_tube(
		[
			[Vector3(0, 1.2, 0.03), 0.3, 0.19],
			[Vector3(0, 1.1, 0.03), 0.32, 0.2],
			[Vector3(0, 0.75, 0.04), 0.34, 0.21],
			[Vector3(0, 0.4, 0.05), 0.31, 0.2],
			[Vector3(0, 0.1, 0.05), 0.27, 0.24],
			[Vector3(0, -0.06, 0.08), 0.25, 0.17]
		],
		col,
		{"from": -1.75, "to": 1.75, "flat": true, "fold": 0.05, "beat": 6.0, "sides": 20}
	)
	_tube(  # the linen turned down over its edge
		[[Vector3(0, 1.25, 0.03), 0.305, 0.2], [Vector3(0, 1.13, 0.03), 0.33, 0.214]],
		LINEN * 0.8,
		{"from": -1.7, "to": 1.7, "flat": true, "fold": 0.04, "beat": 6.0, "sides": 20}
	)


func _headgear(kind: String, o: Transform3D, look: Dictionary, hair: Color) -> void:
	if kind != "nun":
		super(kind, o, look, hair)
		return
	# A white wimple close round the face, and the veil pinned over it to the shoulders.
	var linen: Color = look.get("linen", LINEN * 0.85)
	var veil: Color = look.get("veil", VEIL)
	_tube(
		[
			[Vector3(0, -0.23, -0.015), 0.118, 0.118],
			[Vector3(0, -0.17, -0.01), 0.1, 0.105],
			[Vector3(0, -0.11, -0.004), 0.073, 0.084],
			[Vector3(0, -0.075, -0.008), 0.071, 0.089]
		],
		linen,
		{"o": o, "flat": true, "fold": 0.04, "beat": 6.0}
	)
	_tube(  # the band across the brow
		[
			[Vector3(0, -0.08, 0.002), 0.081, 0.1],
			[Vector3(0, 0.0, 0.0), 0.087, 0.106],
			[Vector3(0, 0.094, -0.002), 0.082, 0.105]
		],
		linen,
		{"o": o, "from": 0.72, "to": TAU - 0.72, "flat": true}
	)
	_tube(
		[
			[Vector3(0, -0.4, 0.1), 0.215, 0.12],
			[Vector3(0, -0.24, 0.075), 0.18, 0.12],
			[Vector3(0, -0.1, 0.03), 0.128, 0.132],
			[Vector3(0, 0.05, 0.012), 0.104, 0.122],
			[Vector3(0, 0.09, 0.012), 0.098, 0.117]
		],
		veil,
		{"o": o, "from": 1.1, "to": TAU - 1.1, "flat": true, "fold": 0.045, "beat": 7.0}
	)
	_tube(
		[
			[Vector3(0, 0.085, 0.012), 0.099, 0.117],
			[Vector3(0, 0.12, 0.014), 0.07, 0.086],
			[Vector3(0, 0.15, 0.02), 0.008, 0.01]
		],
		veil,
		{"o": o, "flat": true}
	)
