extends "res://tools/world/levels/ballywrack_people.gd"
## PLACEHOLDER people for Kilfarrow (World & Levels tool, not shipped; called by
## kilfarrow_folk.gd): the shared still figures, busy with an abbey town's work: alms
## bread, a horseshoe, cloth by the ell, water on a yoke, a grave to dig, the dead to keen.
##
## References: the tonsured lay brothers and cloth sellers of late medieval margins, the
## small bent-pillared Irish harp (cláirseach), the keening of the dead at Irish wakes,
## and the Kilfarrow concept pack (its cloaked figures under the lamps). Original work.

const CRUST := Color(0.36, 0.2, 0.085)
const IRON_BRIGHT := Color(0.3, 0.29, 0.29)
const GREENS := Color(0.17, 0.22, 0.08)
const RAGS := [
	Color(0.4, 0.09, 0.06), Color(0.13, 0.2, 0.36), Color(0.46, 0.33, 0.1), Color(0.46, 0.43, 0.35)
]


## Left wrist, right wrist, and where each hand points; draws what they hold.
func _hands(does: String, c: Vector3, pose: String, look: Dictionary) -> Array[Vector3]:
	var held: Array[Vector3] = []
	match does:
		"alms":
			held = _alms_bread(c)
		"horseshoe":
			held = _horseshoe(c, pose, look)
		"cloth":
			held = _show_cloth(c, look.get("bolt", RAGS[1]))
		"rags":
			held = _offer_rags(c)
		"yoke":
			held = _water_yoke(c)
		"broom":
			held = _pole(
				c + Vector3(0.13, 0.2, -0.12), Vector3(-0.27, 0.16, -0.66), [0.14, 0.36], true
			)
		"rake":
			held = _pole(
				c + Vector3(0.3, 0.02, 0.1), Vector3(-0.12, 0.42, -2.1), [0.14, 0.25], false
			)
		"keen":
			held = _keen(c)
		"harp":
			held = _harp()
		"spade":
			held = _lean_on_spade(c)
		"greens":
			held = _arms_full(c)
		_:
			held = super(does, c, pose, look)
	return held


## A broad basket of kale and roots, held before her in both arms.
func _arms_full(c: Vector3) -> Array[Vector3]:
	_basket(c + Vector3(0.0, -0.34, -0.33), 0.19, 0.17, GREENS)
	return [
		c + Vector3(-0.21, -0.25, -0.24),
		c + Vector3(0.21, -0.25, -0.24),
		c + Vector3(-0.16, -0.27, -0.33),
		c + Vector3(0.16, -0.27, -0.33)
	]


## A loaf held out, more in the basket on the other arm, and the gate's keys at the belt.
func _alms_bread(c: Vector3) -> Array[Vector3]:
	var at := c + Vector3(-0.27, -0.33, -0.2)
	_basket(at, 0.17, 0.15, CRUST)
	_limb(  # its handle, over the forearm
		[
			at + Vector3(0, 0.13, 0.13),
			at + Vector3(0, 0.27, 0.07),
			at + Vector3(0, 0.27, -0.07),
			at + Vector3(0, 0.13, -0.13)
		],
		[0.014, 0.014, 0.014, 0.014],
		WICKER,
		5
	)
	var p := c + Vector3(0.21, -0.06, -0.37)
	var loaf := p + Vector3(-0.02, 0.055, -0.09)
	_limb(
		[loaf + Vector3(-0.07, 0, 0), loaf + Vector3(0, 0.012, 0), loaf + Vector3(0.07, 0, 0)],
		[0.05, 0.066, 0.05],
		CRUST * 1.15,
		8
	)
	var ring := c + Vector3(0.15, -0.33, -0.13)
	for k in range(3):
		var out := Vector3(0.03 * (k - 1), -0.16, -0.015 * k)
		_limb([ring, ring + out], [0.007, 0.009], IRON_BRIGHT, 4)
		_limb([ring + out, ring + out + Vector3(0.03, 0.0, 0)], [0.014, 0.014], IRON_BRIGHT, 4)
	return [
		c + Vector3(-0.2, -0.13, -0.24),
		p,
		c + Vector3(-0.08, -0.11, -0.31),
		p + Vector3(-0.02, 0.0, -0.1)
	]


## The shared hammer in the right hand, and the shoe it has just turned in the left.
func _horseshoe(c: Vector3, pose: String, look: Dictionary) -> Array[Vector3]:
	var hands := super._hands("hammer", c, pose, look)
	var p := c + Vector3(-0.17, -0.1, -0.35)
	var o := p + Vector3(0.0, 0.05, -0.14)
	var shoe := []
	var thick := []
	for k in range(9):
		var a := lerpf(-2.45, 2.45, k / 8.0)
		shoe.append(o + Vector3(sin(a) * 0.066, cos(a) * 0.078, 0))
		thick.append(0.015)
	_limb(shoe, thick, IRON_BRIGHT, 5)
	hands[0] = p
	hands[2] = p + Vector3(0.0, 0.01, -0.12)
	return hands


## A length of dyed cloth let down between both hands.
func _show_cloth(c: Vector3, dye: Color) -> Array[Vector3]:
	var p := c + Vector3(0.0, 0.02, -0.4)
	_tube(
		[
			[p + Vector3(0, 0.02, 0), 0.31, 0.022],
			[p + Vector3(0, -0.2, 0.015), 0.29, 0.032],
			[p + Vector3(0.01, -0.45, 0.02), 0.3, 0.036],
			[p + Vector3(0.0, -0.72, 0.0), 0.31, 0.045]
		],
		dye,
		{"flat": true, "fold": 0.12, "beat": 11.0, "loose_first": false, "sides": 24}
	)
	for y: float in [-0.6, -0.65]:  # a woven border near the end
		_limb(
			[
				p + Vector3(-0.3, y, -0.052),
				p + Vector3(0, y - 0.01, -0.06),
				p + Vector3(0.3, y, -0.052)
			],
			[0.009, 0.009, 0.009],
			LINEN,
			4
		)
	return [
		p + Vector3(-0.29, 0.0, 0.12),
		p + Vector3(0.29, 0.0, 0.12),
		p + Vector3(-0.29, 0.02, 0.0),
		p + Vector3(0.29, 0.02, 0.0)
	]


## Vow rags over the left arm, and one held out to whoever comes.
func _offer_rags(c: Vector3) -> Array[Vector3]:
	var l := c + Vector3(-0.17, -0.14, -0.3)
	for k in range(6):
		var top := l + Vector3(-0.035 + 0.032 * k, 0.035, 0.1 - 0.03 * k)
		var drop := 0.26 + 0.05 * ((k * 2) % 3)
		_limb(
			[
				top,
				top + Vector3(0.01, -drop * 0.5, -0.05),
				top + Vector3(-0.01, -drop, -0.035 - 0.012 * (k % 2))
			],
			[0.022, 0.02, 0.024],
			RAGS[k % 4],
			5
		)
	var r := c + Vector3(0.21, 0.02, -0.4)
	var end := r + Vector3(-0.01, -0.02, -0.1)
	_limb(
		[end, end + Vector3(0.02, -0.17, -0.01), end + Vector3(-0.01, -0.36, 0.01)],
		[0.018, 0.022, 0.018],
		RAGS[0],
		5
	)
	return [l, r, l + Vector3(0.12, 0.0, -0.05), end]


## Two pails of water on a shoulder yoke.
func _water_yoke(c: Vector3) -> Array[Vector3]:
	var bar := c + Vector3(0, 0.2, 0.075)
	_limb(
		[
			bar + Vector3(-0.6, -0.05, -0.02),
			bar + Vector3(-0.25, 0.01, 0),
			bar + Vector3(0.25, 0.01, 0),
			bar + Vector3(0.6, -0.05, -0.02)
		],
		[0.022, 0.034, 0.034, 0.022],
		WOOD * 1.7
	)
	var out: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var hook := bar + Vector3(side * 0.58, -0.05, -0.02)
		var rim := Vector3(hook.x, 0.6, hook.z)
		_limb([hook, rim + Vector3(0, 0.17, 0)], [0.009, 0.009], ROPE, 4)
		for s: float in [-1.0, 1.0]:
			_limb(
				[rim + Vector3(0, 0.17, 0), rim + Vector3(0, 0, s * 0.135)], [0.008, 0.008], ROPE, 4
			)
		_tube(
			[
				[rim + Vector3(0, -0.27, 0), 0.115, 0.115],
				[rim, 0.145, 0.145],
				[rim + Vector3(0, -0.03, 0), 0.122, 0.122],
				[rim + Vector3(0, -0.035, 0), 0.004, 0.004]
			],
			WOOD * 2.2,
			{"flat": true, "sub": 1, "sides": 12}
		)
		for y: float in [-0.07, -0.2]:
			var r := 0.143 + y * 0.11
			_tube(
				[[rim + Vector3(0, y - 0.013, 0), r, r], [rim + Vector3(0, y + 0.013, 0), r, r]],
				IRON,
				{"flat": true, "sub": 1, "sides": 12}
			)
		out[i] = Vector3(side * 0.45, c.y - 0.06, -0.06)
		out[i + 2] = Vector3(side * 0.56, c.y + 0.0, 0.04)
	return out


## Both hands on a long pole from `top` to `foot`, `grips` their places along it (right,
## then left): a broom, or a rake for the pyre.
func _pole(top: Vector3, foot: Vector3, grips: Array, broom: bool) -> Array[Vector3]:
	_limb([top, foot], [0.016, 0.017], WOOD * 1.9, 6)
	var along := (foot - top).normalized()
	if broom:  # a birch besom
		_tube(
			[
				[foot - along * 0.05, 0.03, 0.03],
				[foot + along * 0.06, 0.05, 0.045],
				[foot + along * 0.2, 0.105, 0.075]
			],
			WICKER * 0.8,
			{"fold": 0.16, "beat": 9.0, "sides": 14}
		)
	else:
		var head := foot + along * 0.02
		_limb([head + Vector3(-0.17, 0, 0), head + Vector3(0.17, 0, 0)], [0.016, 0.016], IRON, 5)
		for k in range(4):
			var root := head + Vector3(-0.15 + 0.1 * k, 0, 0)
			_limb([root, root + Vector3(0, -0.12, -0.02)], [0.011, 0.005], IRON, 4)
	var r := top.lerp(foot, grips[0])
	var l := top.lerp(foot, grips[1])
	var back := -along * 0.09 + Vector3(0, 0, 0.05)
	return [l + back + Vector3(-0.05, 0, 0), r + back + Vector3(0.05, 0, 0), l, r]


## Both arms thrown up, crying the dead.
func _keen(c: Vector3) -> Array[Vector3]:
	return [
		c + Vector3(-0.31, 0.44, -0.2),
		c + Vector3(0.29, 0.47, -0.18),
		c + Vector3(-0.29, 0.56, -0.25),
		c + Vector3(0.26, 0.6, -0.21)
	]


## A small harp on the left knee, its box against the left shoulder.
func _harp() -> Array[Vector3]:
	var foot := Vector3(-0.09, 0.59, -0.46)
	var heel := Vector3(-0.1, 0.6, -0.27)
	var crown := Vector3(-0.15, 1.12, -0.19)
	var bow := Vector3(-0.1, 1.2, -0.58)
	var ash := Color(0.31, 0.175, 0.075)
	_limb([foot, heel, crown], [0.05, 0.07, 0.036], ash, 8)
	_limb(
		[crown, crown.lerp(bow, 0.45) + Vector3(0, -0.045, 0), bow], [0.026, 0.03, 0.026], ash * 1.2
	)
	_limb(
		[bow, Vector3(-0.09, 0.93, -0.66), Vector3(-0.09, 0.72, -0.6), foot],
		[0.026, 0.03, 0.03, 0.036],
		ash * 1.2
	)
	for k in range(8):
		var t := (k + 0.6) / 8.6
		var low := heel.lerp(crown, t * 0.86)
		var high := bow.lerp(crown, t) + Vector3(0, -0.05 * sin(PI * t), 0)
		_limb([low, high], [0.0035, 0.0035], BRASS * 1.5, 3)
	return [
		Vector3(-0.27, 0.93, -0.3),
		Vector3(0.07, 0.88, -0.38),
		Vector3(-0.17, 0.95, -0.41),
		Vector3(-0.05, 0.92, -0.45)
	]


## Both hands on the grip of a spade set in the ground.
func _lean_on_spade(c: Vector3) -> Array[Vector3]:
	var p := Vector3(0.03, c.y - 0.1, -0.33)
	var foot := Vector3(0.03, 0.27, -0.38)
	_limb([foot, p], [0.021, 0.019], WOOD * 1.8)
	_limb([p + Vector3(-0.08, 0.01, 0), p + Vector3(0.08, 0.01, 0)], [0.018, 0.018], WOOD * 1.8, 6)
	_tube(  # a wooden blade shod with iron
		[
			[foot + Vector3(0, 0.06, 0), 0.03, 0.022],
			[foot + Vector3(0, 0.0, 0), 0.09, 0.018],
			[foot + Vector3(0, -0.15, 0), 0.088, 0.014]
		],
		WOOD * 1.5,
		{"flat": true, "sub": 1, "sides": 8}
	)
	_tube(
		[
			[foot + Vector3(0, -0.13, 0), 0.094, 0.018],
			[foot + Vector3(0, -0.27, -0.01), 0.075, 0.01]
		],
		IRON_BRIGHT,
		{"flat": true, "sub": 1, "sides": 8}
	)
	return [
		p + Vector3(-0.07, 0.05, 0.08),
		p + Vector3(0.07, 0.07, 0.08),
		p + Vector3(0.02, 0.035, 0.0),
		p + Vector3(-0.02, 0.055, 0.0)
	]


func _headgear(kind: String, o: Transform3D, look: Dictionary, hair: Color) -> void:
	match kind:
		"tonsure":  # a ring of hair round a shaved crown
			_tube(
				[
					[Vector3(0, -0.045, 0.024), 0.076, 0.082],
					[Vector3(0, 0.02, 0.01), 0.086, 0.103],
					[Vector3(0, 0.062, 0.01), 0.081, 0.099],
					[Vector3(0, 0.07, 0.01), 0.07, 0.088]
				],
				hair,
				{"o": o, "from": 0.8, "to": TAU - 0.8, "flat": true, "fold": 0.05, "beat": 9.0}
			)
		"chaperon":  # a townsman's hat: a stuffed roll, and the tail of cloth over one shoulder
			var dye: Color = look.get("hat", look["kirtle"])
			super("coif", o, look, hair)
			var roll := []
			var thick := []
			for k in range(13):
				var a := TAU * k / 12.0
				roll.append(o * Vector3(sin(a) * 0.09, 0.08, 0.008 - cos(a) * 0.107))
				thick.append(0.036)
			_limb(roll, thick, dye, 7)
			_limb(
				[
					o * Vector3(0.02, 0.115, 0.0),
					o * Vector3(0.09, 0.12, 0.03),
					o * Vector3(0.15, -0.02, 0.05),
					o * Vector3(0.15, -0.2, 0.03),
					o * Vector3(0.14, -0.42, -0.02)
				],
				[0.05, 0.05, 0.04, 0.038, 0.03],
				dye * 0.9,
				7
			)
		_:
			super(kind, o, look, hair)
