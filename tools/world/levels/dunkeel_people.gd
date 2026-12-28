extends "res://tools/world/levels/kilfarrow_people.gd"
## PLACEHOLDER people for Dunkeel (World & Levels tool, not shipped; called by
## dunkeel_folk.gd): the shared still figures, busy with a mine town's work: picks and
## the windlass, a tub to push, ore to break and sort, lamp oil counted by the drop.
##
## References: the miners of Agricola's De re metallica (1556) and the Kutna Hora
## miners' hymnal (about 1490): short hooded capes, felt caps, the leather worn behind to
## sit and slide on; hand sorting on boards; a windlass turned by two. The Dunkeel
## concept pack docs/art/inspiration/2026-12-26-act2-dunkeel. Original work.

const CLAY := Color(0.36, 0.2, 0.12)
const ORE := Color(0.15, 0.135, 0.16)
const OIL := Color(0.62, 0.4, 0.08)
const UNDYED_FELT := Color(0.29, 0.25, 0.19)
const SACKING := Color(0.34, 0.28, 0.19)


## Left wrist, right wrist, and where each hand points; draws what they hold.
func _hands(does: String, c: Vector3, pose: String, look: Dictionary) -> Array[Vector3]:
	var held: Array[Vector3] = []
	match does:
		"pick":
			held = _shoulder_pick(c)
		"crank":
			held = _crank(float(look.get("grip", 0.1)))
		"push":
			held = _push()
		"cob":
			held = _break_ore()
		"sort":
			held = _sort_tray(c)
		"ore_creel":
			held = _back_creel(c, ORE)
		"sack":
			held = _sack(c)
		"jar":
			held = _hug_jar(c)
		"pour":
			held = _pour_oil(c)
		"keys":
			held = _keys(c)
		"pick_iron":
			held = _pick_iron(c, pose, look)
		"adze":
			held = _adze(c)
		"wring":
			held = _wring(c)
		"crossbow":
			held = _crossbow(c)
		"blow":  # breathing on cold fingers
			held = [
				c + Vector3(-0.075, 0.1, -0.2),
				c + Vector3(0.075, 0.1, -0.2),
				c + Vector3(-0.015, 0.23, -0.21),
				c + Vector3(0.015, 0.23, -0.21)
			]
		_:
			held = super(does, c, pose, look)
	return held


## A pick's iron: two points, bent a little back toward the hand.
func _pick_head(at: Vector3, along: Vector3, haft: Vector3) -> void:
	_limb(
		[
			at + along * 0.31 - haft * 0.07,
			at + along * 0.13,
			at,
			at - along * 0.13,
			at - along * 0.31 - haft * 0.07
		],
		[0.007, 0.022, 0.03, 0.022, 0.007],
		IRON_BRIGHT,
		5
	)


## Going on shift or off it: the pick over the right shoulder.
func _shoulder_pick(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.22, -0.06, -0.31)
	var top := c + Vector3(0.2, 0.36, 0.33)
	var haft := (top - p).normalized()
	_limb([p - haft * 0.13, top + haft * 0.05], [0.018, 0.02], WOOD * 1.9)
	_pick_head(top, haft.cross(Vector3.RIGHT).normalized(), haft)
	var belt := c + Vector3(-0.1, -0.23, -0.2)
	return [belt, p + Vector3(0.02, -0.06, 0.03), belt + Vector3(0.1, 0.02, -0.04), p]


## Both fists on a windlass handle, at the top of its turn.
func _crank(side: float) -> Array[Vector3]:
	var p := Vector3(side, 1.5, -0.5)
	_limb([p + Vector3(-0.17, 0, 0), p + Vector3(0.17, 0, 0)], [0.021, 0.021], WOOD * 1.9)
	return [
		p + Vector3(-0.1, -0.05, 0.11),
		p + Vector3(0.1, -0.05, 0.11),
		p + Vector3(-0.09, 0.0, 0),
		p + Vector3(0.09, 0.0, 0)
	]


## Leaning into the rim of an ore tub.
func _push() -> Array[Vector3]:
	return [
		Vector3(-0.27, 1.05, -0.5),
		Vector3(0.27, 1.05, -0.5),
		Vector3(-0.25, 1.1, -0.63),
		Vector3(0.25, 1.1, -0.63)
	]


## On his knees at the anvil stone: a lump held down, the hammer up.
func _break_ore() -> Array[Vector3]:
	var lump := Vector3(-0.07, 0.5, -0.58)
	_limb([lump + Vector3(-0.05, 0, 0), lump + Vector3(0.05, 0.02, 0)], [0.07, 0.06], ORE, 5)
	var p := Vector3(0.27, 0.87, -0.4)
	var head := p + Vector3(-0.05, 0.2, -0.2)
	_limb([p + Vector3(0.01, -0.06, 0.06), head], [0.016, 0.016], WOOD * 1.9)
	_limb(
		[head + Vector3(-0.02, 0.05, -0.08), head + Vector3(0.02, -0.05, 0.07)], [0.04, 0.04], IRON
	)
	return [
		lump + Vector3(-0.09, 0.07, 0.12),
		p + Vector3(0.03, -0.08, 0.09),
		lump + Vector3(-0.02, 0.05, 0.01),
		p
	]


## A tray of broken ore on the lap; the right hand picks the good from the bad.
func _sort_tray(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.0, -0.27, -0.36)
	_tube(
		[
			[p + Vector3(0, -0.03, 0), 0.21, 0.13],
			[p + Vector3(0, 0.05, 0), 0.25, 0.165],
			[p + Vector3(0, 0.012, 0), 0.22, 0.14],
			[p + Vector3(0, 0.01, 0), 0.004, 0.004]
		],
		WOOD * 2.4,
		{"flat": true, "sub": 1, "sides": 10}
	)
	for k in range(9):
		var a := k * 2.4
		var r := 0.045 * sqrt(k)
		var at := p + Vector3(sin(a) * r * 1.3, 0.035, cos(a) * r * 0.8)
		var tone := LINEN * 0.9 if k % 3 == 0 else ORE * rng.randf_range(0.8, 1.6)
		_limb([at + Vector3(-0.012, 0, 0), at + Vector3(0.014, 0.01, 0)], [0.032, 0.027], tone, 5)
	var r := p + Vector3(0.1, 0.13, 0.03)
	return [
		p + Vector3(-0.24, 0.02, 0.08),
		r + Vector3(0.06, 0.05, 0.08),
		p + Vector3(-0.2, 0.0, -0.02),
		r + Vector3(-0.04, -0.05, -0.02)
	]


## A sack of meal across the right shoulder, held by its neck.
func _sack(c: Vector3) -> Array[Vector3]:
	var o := c + Vector3(0.17, 0.3, 0.06)
	_tube(
		[
			[o + Vector3(0.02, 0.02, -0.33), 0.03, 0.03],
			[o + Vector3(0.02, 0.03, -0.27), 0.055, 0.05],
			[o + Vector3(0.01, 0.05, -0.14), 0.145, 0.115],
			[o + Vector3(0.0, 0.03, 0.08), 0.17, 0.14],
			[o + Vector3(0.0, -0.05, 0.26), 0.15, 0.125],
			[o + Vector3(0.0, -0.09, 0.33), 0.03, 0.03]
		],
		SACKING,
		{"fold": 0.05, "beat": 5.0}
	)
	var neck := o + Vector3(0.02, 0.02, -0.3)
	return [
		c + Vector3(-0.2, -0.32, -0.12),
		neck + Vector3(0.06, -0.12, 0.02),
		c + Vector3(-0.14, -0.4, -0.2),
		neck
	]


## A jar of lamp oil held tight in both arms: a week's light for one house.
func _hug_jar(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.02, -0.33, -0.28)
	_tube(
		[
			[p, 0.075, 0.075],
			[p + Vector3(0, 0.1, 0), 0.125, 0.125],
			[p + Vector3(0, 0.24, 0), 0.13, 0.13],
			[p + Vector3(0, 0.34, 0), 0.06, 0.06],
			[p + Vector3(0, 0.39, 0), 0.065, 0.065],
			[p + Vector3(0, 0.4, 0), 0.004, 0.004]
		],
		CLAY,
		{"flat": true, "sides": 12}
	)
	return [
		p + Vector3(-0.17, 0.1, 0.0),
		p + Vector3(0.17, 0.22, 0.0),
		p + Vector3(-0.05, 0.08, -0.14),
		p + Vector3(0.05, 0.22, -0.15)
	]


## Oil from a jug into a horn measure, a thread of it, not a drop over.
func _pour_oil(c: Vector3) -> Array[Vector3]:
	var cup := c + Vector3(-0.1, -0.16, -0.38)
	_tube(
		[
			[cup + Vector3(0, -0.05, 0), 0.035, 0.035],
			[cup + Vector3(0, 0.05, 0), 0.055, 0.055],
			[cup + Vector3(0, 0.035, 0), 0.04, 0.04],
			[cup + Vector3(0, 0.03, 0), 0.004, 0.004]
		],
		LINEN * 0.8,
		{"flat": true, "sub": 1, "sides": 9}
	)
	var jug := c + Vector3(0.12, 0.07, -0.38)
	var lip := jug + Vector3(-0.15, 0.03, 0)
	_tube(
		[
			[jug + Vector3(0.11, 0.05, 0), 0.045, 0.045],
			[jug + Vector3(0.05, 0.03, 0), 0.09, 0.09],
			[jug + Vector3(-0.04, 0.01, 0), 0.085, 0.085],
			[jug + Vector3(-0.1, 0.015, 0), 0.04, 0.04],
			[lip, 0.045, 0.045]
		],
		CLAY,
		{"sides": 11}
	)
	_limb([lip + Vector3(0, -0.02, 0), cup + Vector3(0, 0.03, 0)], [0.008, 0.006], OIL, 4)
	return [
		cup + Vector3(-0.12, -0.03, 0.08),
		jug + Vector3(0.14, -0.02, 0.1),
		cup + Vector3(-0.03, -0.02, 0),
		jug + Vector3(0.05, 0.0, 0.07)
	]


## The keys of the tower held up in one hand, the tally board in the other.
func _keys(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.24, 0.1, -0.38)
	var o := p + Vector3(0, -0.06, -0.08)
	var ring := []
	var thick := []
	for k in range(11):
		var a := TAU * k / 10.0
		ring.append(o + Vector3(sin(a), cos(a), 0) * 0.065)
		thick.append(0.009)
	_limb(ring, thick, IRON_BRIGHT, 4)
	for k in range(4):
		var hang := o + Vector3(-0.045 + 0.03 * k, -0.055, 0)
		var bit := hang + Vector3(-0.045 + 0.03 * k, -0.17, 0)
		_limb([hang, bit], [0.01, 0.01], IRON_BRIGHT * (1.0 - 0.12 * (k % 2)), 4)
		_limb([bit, bit + Vector3(0.045, 0.004, 0)], [0.016, 0.014], IRON_BRIGHT, 4)
	var t := c + Vector3(-0.2, -0.12, -0.24)
	for k in range(4):  # a board of tallies against the forearm
		var x := t + Vector3(-0.09 + 0.055 * k, 0, 0.0)
		_limb([x + Vector3(0, -0.17, 0.03), x + Vector3(0, 0.17, -0.05)], [0.03, 0.03], LINEN, 4)
	return [
		t + Vector3(-0.05, -0.08, 0.08), p, t + Vector3(0.05, -0.12, 0.0), o + Vector3(0, 0.05, 0)
	]


## The shared hammer, and in the left hand the pick iron he has just drawn out.
func _pick_iron(c: Vector3, pose: String, look: Dictionary) -> Array[Vector3]:
	var hands := super._hands("hammer", c, pose, look)
	var p := c + Vector3(-0.19, -0.06, -0.36)
	_pick_head(p + Vector3(0, 0.02, -0.12), Vector3(-0.35, 0.94, 0).normalized(), Vector3.RIGHT)
	hands[0] = p
	hands[2] = p + Vector3(0.0, 0.01, -0.12)
	return hands


## Trimming a cog's tooth with an adze, both hands on its haft.
func _adze(c: Vector3) -> Array[Vector3]:
	var top := c + Vector3(0.14, -0.05, -0.24)
	var foot := Vector3(-0.05, 0.62, -0.72)
	_limb([top, foot], [0.017, 0.019], WOOD * 1.9)
	_tube(
		[
			[foot + Vector3(0, 0.05, -0.05), 0.025, 0.025],
			[foot + Vector3(0, 0.0, 0.03), 0.045, 0.014],
			[foot + Vector3(0, -0.06, 0.13), 0.06, 0.007]
		],
		IRON_BRIGHT,
		{"sub": 1, "sides": 6}
	)
	var r := top.lerp(foot, 0.12)
	var l := top.lerp(foot, 0.5)
	return [l + Vector3(-0.07, 0.05, 0.08), r + Vector3(0.05, 0.05, 0.08), l, r]


## A shirt twisted between two fists, over the tub.
func _wring(c: Vector3) -> Array[Vector3]:
	var r := c + Vector3(0.17, 0.02, -0.39)
	var l := c + Vector3(-0.15, -0.15, -0.39)
	var rope := []
	var thick := []
	for k in range(9):
		var t := k / 8.0
		rope.append(l.lerp(r, t) + Vector3(0, 0.012 * (k % 2), 0.012 * ((k + 1) % 2)))
		thick.append(0.036 + 0.008 * (k % 2))
	_limb(rope, thick, LINEN, 7)
	_limb(
		[l, l + Vector3(-0.05, -0.1, 0), l + Vector3(-0.04, -0.27, 0.01)],
		[0.03, 0.05, 0.035],
		LINEN
	)
	_limb(
		[r, r + Vector3(0.05, 0.02, 0), r + Vector3(0.08, -0.15, 0.01)], [0.03, 0.045, 0.03], LINEN
	)
	return [
		l + Vector3(-0.02, -0.02, 0.11),
		r + Vector3(0.03, -0.02, 0.11),
		l + Vector3(0, 0.02, -0.02),
		r + Vector3(0, 0.02, -0.02)
	]


## A crossbow carried across the body, unspanned: strings snap in this cold.
func _crossbow(c: Vector3) -> Array[Vector3]:
	var butt := c + Vector3(0.27, -0.34, -0.17)
	var nose := c + Vector3(-0.2, 0.13, -0.33)
	var along := (nose - butt).normalized()
	_limb([butt, butt.lerp(nose, 0.5), nose], [0.026, 0.034, 0.026], WOOD * 1.9)
	var across := along.cross(Vector3.FORWARD).normalized()
	var tips := []
	for s: float in [-1.0, 1.0]:
		tips.append(nose + across * 0.33 * s - along * 0.1)
	_limb(
		[
			tips[0],
			nose - across * 0.17 - along * 0.02,
			nose,
			nose + across * 0.17 - along * 0.02,
			tips[1]
		],
		[0.012, 0.022, 0.028, 0.022, 0.012],
		IRON_BRIGHT,
		5
	)
	_limb(tips, [0.006, 0.006], LINEN, 3)
	var r := butt.lerp(nose, 0.28)
	var l := butt.lerp(nose, 0.72)
	return [
		l + Vector3(-0.03, -0.09, 0.07),
		r + Vector3(0.05, -0.03, 0.09),
		l + Vector3(0.0, 0.0, -0.03),
		r + Vector3(-0.02, 0.0, -0.03)
	]


## The skirt, and the miner's leather worn behind over it, to sit and slide on.
func _skirt(pose: String, s: Array, waist: Vector3, look: Dictionary) -> void:
	super(pose, s, waist, look)
	if pose != "stand" or not look.has("seat_leather"):
		return
	var drop := 0.46
	_tube(
		[
			[waist + Vector3(0, 0.01, 0.014), 0.175, 0.135],
			[s[0] + Vector3(0, 0, 0.014), 0.212, 0.18],
			[Vector3(s[0].x * 0.6, waist.y - drop * 0.6, 0.02), 0.262, 0.25],
			[Vector3(0, waist.y - drop, 0.03), 0.265, 0.262]
		],
		look["seat_leather"],
		{"from": PI - 1.5, "to": PI + 1.5, "fold": 0.02, "beat": 5.0, "flat": true, "hem": 0.7}
	)


func _headgear(kind: String, o: Transform3D, look: Dictionary, hair: Color) -> void:
	match kind:
		"gugel":  # a miner's hood: a short cape over the shoulders and a point behind
			var dye: Color = look.get("cowl", look["kirtle"])
			_tube(
				[
					[Vector3(0, -0.35, 0.03), 0.262, 0.185],
					[Vector3(0, -0.27, 0.03), 0.235, 0.168],
					[Vector3(0, -0.19, 0.02), 0.15, 0.13],
					[Vector3(0, -0.125, 0.012), 0.092, 0.105]
				],
				dye,
				{"o": o, "flat": true, "fold": 0.05, "beat": 7.0, "loose_first": true, "sides": 18}
			)
			_tube(
				[
					[Vector3(0, -0.14, 0.015), 0.094, 0.107],
					[Vector3(0, -0.05, 0.01), 0.095, 0.118],
					[Vector3(0, 0.03, 0.006), 0.097, 0.126],
					[Vector3(0, 0.08, 0.008), 0.092, 0.122]
				],
				dye,
				{"o": o, "from": 0.72, "to": TAU - 0.72, "flat": true, "fold": 0.03, "beat": 6.0}
			)
			_tube(
				[
					[Vector3(0, 0.078, 0.006), 0.093, 0.124],
					[Vector3(0, 0.125, 0.014), 0.07, 0.1],
					[Vector3(0, 0.152, 0.04), 0.03, 0.045],
					[Vector3(0, 0.157, 0.055), 0.004, 0.004]
				],
				dye,
				{"o": o, "flat": true}
			)
			_limb(
				[
					o * Vector3(0, 0.12, 0.08),
					o * Vector3(0.01, 0.08, 0.17),
					o * Vector3(0.025, -0.06, 0.2),
					o * Vector3(0.03, -0.17, 0.21)
				],
				[0.05, 0.034, 0.024, 0.013],
				dye * 0.92
			)
		"felt":  # a tall felt cap, thick enough to turn a falling stone
			var felt: Color = look.get("hat", UNDYED_FELT)
			super("coif", o, look, hair)
			_tube(
				[
					[Vector3(0, 0.03, 0.006), 0.104, 0.124],
					[Vector3(0, 0.07, 0.006), 0.102, 0.12],
					[Vector3(0, 0.075, 0.006), 0.09, 0.108],
					[Vector3(0, 0.16, 0.012), 0.08, 0.094],
					[Vector3(0, 0.215, 0.025), 0.05, 0.058],
					[Vector3(0, 0.23, 0.03), 0.004, 0.004]
				],
				felt,
				{"o": o, "flat": true, "fold": 0.02, "beat": 4.0}
			)
		_:
			super(kind, o, look, hair)
