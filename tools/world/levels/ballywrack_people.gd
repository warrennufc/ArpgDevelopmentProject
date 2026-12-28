extends "res://tools/world/levels/hospice_people.gd"
## PLACEHOLDER people for Ballywrack (World & Levels tool, not shipped; called by
## ballywrack_folk.gd): the shared still figures of hospice_people.gd, busy with a shore
## town's work: mending net, gutting fish, hauling on the derrick, weighing salvage.
## Vertex alpha tells folk_cloth.gdshader what the wind may lift.
##
## References: the shore trades of the west of Ireland (back creels held by a breast
## rope, wrack carts, net needles), square wooden methers passed round a fire, and the
## Ballywrack concept pack. Original work.

const WICKER := Color(0.27, 0.19, 0.09)
const NET := Color(0.31, 0.27, 0.18)
const CORK := Color(0.4, 0.29, 0.17)
const WRACK := Color(0.1, 0.075, 0.03)
const FISH := Color(0.42, 0.42, 0.4)
const ROPE := Color(0.33, 0.27, 0.16)
## How high a mantle is held down on each pose, in metres: it flies below that.
const HELD := {"stand": 1.2, "kneel": 0.7, "sit": 0.66}


func _mantle(pose: String, s: Array, col: Color) -> void:
	alpha = 1.0 - float(HELD[pose]) * 0.5
	super(pose, s, col)
	alpha = 1.0


## The skirt, and an apron that hangs clear of its folds.
func _skirt(pose: String, s: Array, waist: Vector3, look: Dictionary) -> void:
	var under := look.duplicate()
	under.erase("apron")
	super(pose, s, waist, under)
	if pose != "stand" or not look.has("apron"):
		return
	var hem: float = look.get("hem", 0.5)
	var drop := waist.y - hem
	var flare := 0.1 + drop * 0.13
	_tube(
		[
			[s[1] + Vector3(0, 0.02, -0.012), 0.19, 0.137],
			[waist + Vector3(0, 0, -0.012), 0.17, 0.132],
			[s[0] + Vector3(0, 0, -0.012), 0.21, 0.178],
			[Vector3(s[0].x * 0.6, waist.y - drop * 0.6, -0.02), 0.19 + flare * 0.5, 0.228],
			[Vector3(0, hem + drop * 0.12, -0.03), 0.185 + flare, 0.175 + flare]
		],
		look["apron"],
		{"from": -0.8, "to": 0.8, "fold": 0.02, "beat": 6.0, "flat": true}
	)


## Left wrist, right wrist, and where each hand points; draws what they hold. The trades
## of this town, and the shared ones for the rest.
func _hands(does: String, c: Vector3, pose: String, look: Dictionary) -> Array[Vector3]:
	match does:
		"net":
			return _mend_net(c)
		"gut":
			return _gut_fish(c)
		"basket":
			return _hip_basket(c)
		"creel":
			return _back_creel(c)
		"haul":
			return _haul(c, look.get("rope", Vector3(0, 0.8, -3.0)))
		"scales":
			return _weigh(c)
		"mether":
			return _drink(c)
		"tongs":
			return _tongs(c)
		"shade":
			return [
				c + Vector3(-0.13, -0.2, -0.2),
				c + Vector3(0.2, 0.29, -0.19),
				c + Vector3(-0.02, -0.22, -0.23),
				c + Vector3(0.07, 0.37, -0.2)
			]
		"point":
			return [
				c + Vector3(-0.13, -0.2, -0.2),
				c + Vector3(0.24, 0.1, -0.52),
				c + Vector3(-0.02, -0.22, -0.23),
				c + Vector3(0.25, 0.12, -0.66)
			]
		"reach":
			return [
				c + Vector3(-0.2, 0.44, -0.27),
				c + Vector3(0.22, 0.47, -0.25),
				c + Vector3(-0.19, 0.56, -0.29),
				c + Vector3(0.21, 0.6, -0.27)
			]
	return super(does, c, pose, look)


## A tan net over the lap and down across the ground, corks along its edge.
func _mend_net(c: Vector3) -> Array[Vector3]:
	_tube(
		[
			[Vector3(0.0, 0.57, -0.12), 0.23, 0.09],
			[Vector3(0.0, 0.565, -0.34), 0.27, 0.1],
			[Vector3(0.02, 0.36, -0.53), 0.29, 0.08],
			[Vector3(0.08, 0.1, -0.64), 0.38, 0.13],
			[Vector3(0.16, 0.015, -0.72), 0.55, 0.3]
		],
		NET,
		{"flat": true, "fold": 0.13, "beat": 9.0, "loose_first": false}
	)
	for k in range(9):  # its corked edge, trailed off to one side
		var a := 0.5 + k * 0.42
		var at := Vector3(0.16 + sin(a) * 0.6, 0.035, -0.72 - cos(a) * 0.36)
		_limb([at, at + Vector3(0.05, 0.0, 0.03)], [0.034, 0.034], CORK, 5)
	var p := c + Vector3(0.0, -0.13, -0.33)
	_limb([p + Vector3(0.05, 0.03, -0.02), p + Vector3(0.12, 0.13, -0.09)], [0.012, 0.008], CORK, 4)
	return [
		p + Vector3(-0.12, 0.0, 0.03),
		p + Vector3(0.13, 0.06, 0.05),
		p + Vector3(-0.02, 0.0, -0.05),
		p + Vector3(0.05, 0.04, -0.02)
	]


## A fish held down on a board across the knees, and the basket it goes in.
func _gut_fish(c: Vector3) -> Array[Vector3]:
	var board := Vector3(0.0, 0.575, -0.36)
	for k in range(3):
		var at := board + Vector3(0.0, 0.0, -0.09 + 0.09 * k)
		_limb([at + Vector3(-0.29, 0, 0), at + Vector3(0.29, 0, 0)], [0.045, 0.045], WOOD * 2.0, 5)
	_fish(board + Vector3(-0.14, 0.065, -0.02), Vector3(0.3, 0.0, 0.03))
	_basket(Vector3(0.52, 0.0, -0.3), 0.21, 0.24, FISH)
	var p := board + Vector3(0.0, 0.11, 0.05)
	_blade(p + Vector3(0.06, 0.0, -0.03), p + Vector3(-0.04, -0.03, -0.12), 0.016)
	return [
		c + Vector3(-0.15, -0.13, -0.24),
		c + Vector3(0.15, -0.09, -0.24),
		p + Vector3(-0.1, -0.01, -0.02),
		p + Vector3(0.07, 0.0, -0.02)
	]


func _hip_basket(c: Vector3) -> Array[Vector3]:
	var at := c + Vector3(0.31, -0.42, -0.07)
	_basket(at, 0.17, 0.2, FISH)
	return [
		c + Vector3(-0.23, -0.36, -0.08),
		at + Vector3(0.12, 0.13, -0.17),
		c + Vector3(-0.23, -0.48, -0.13),
		at + Vector3(0.02, 0.06, -0.2)
	]


## A creel on the back, of wet wrack unless told otherwise, its rope across the breast.
func _back_creel(c: Vector3, load_col := WRACK) -> Array[Vector3]:
	_basket(c + Vector3(0, -0.36, 0.31), 0.2, 0.44, load_col)
	for side: float in [-1.0, 1.0]:
		_limb(
			[
				c + Vector3(side * 0.17, -0.02, 0.22),
				c + Vector3(side * 0.2, 0.09, 0.02),
				c + Vector3(side * 0.09, 0.02, -0.145)
			],
			[0.02, 0.022, 0.02],
			ROPE,
			5
		)
	return [
		c + Vector3(-0.14, -0.15, -0.21),
		c + Vector3(0.14, -0.13, -0.21),
		c + Vector3(-0.1, -0.04, -0.17),
		c + Vector3(0.1, -0.02, -0.17)
	]


## Both fists on a taut line that runs to `far`, its tail coiled behind.
func _haul(c: Vector3, far: Vector3) -> Array[Vector3]:
	var grip := c + Vector3(0.04, -0.12, -0.36)
	var line := (far - grip).normalized()
	_limb([grip - line * 0.32, far], [0.017, 0.017], ROPE, 5)
	var coil := [grip - line * 0.32, Vector3(0.24, 0.45, 0.02), Vector3(0.34, 0.03, 0.2)]
	for k in range(14):
		var a := k * 0.8
		coil.append(Vector3(0.36 + sin(a) * 0.2, 0.025 + 0.004 * k, 0.4 + cos(a) * 0.19))
	var thick := []
	thick.resize(coil.size())
	thick.fill(0.017)
	_limb(coil, thick, ROPE, 5)
	var fore := grip + line * 0.14
	return [
		fore + Vector3(-0.05, -0.02, 0.07),
		grip + Vector3(0.05, -0.02, 0.07),
		fore + line * 0.02,
		grip + line * 0.02
	]


## A brass balance held up over the stall, out to the side where the camera sees it.
func _weigh(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.44, 0.2, -0.24)
	var bar := p + Vector3(-0.02, -0.13, -0.08)
	_limb([p + Vector3(-0.02, 0, -0.08), bar], [0.008, 0.008], BRASS, 4)
	_limb(
		[bar + Vector3(-0.21, 0.025, 0), bar + Vector3(0.21, -0.025, 0)], [0.011, 0.011], BRASS, 4
	)
	for side: float in [-1.0, 1.0]:
		var hook := bar + Vector3(side * 0.2, -side * 0.024, 0)
		var pan := hook + Vector3(0, -0.17, 0)
		for k in range(3):
			var out := Vector3(sin(k * TAU / 3.0), 0, cos(k * TAU / 3.0)) * 0.075
			_limb([hook, pan + out], [0.005, 0.005], BRASS, 3)
		_tube(
			[[pan + Vector3(0, -0.03, 0), 0.02, 0.02], [pan, 0.085, 0.085]],
			BRASS,
			{"flat": true, "sub": 1, "sides": 9}
		)
	return [
		c + Vector3(-0.17, -0.2, -0.24),
		p,
		c + Vector3(-0.12, -0.24, -0.34),
		p + Vector3(-0.02, 0.02, -0.09)
	]


## A square wooden mether in the right hand, the left on the knee.
func _drink(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.12, -0.02, -0.31)
	_tube(
		[
			[p + Vector3(-0.02, -0.07, -0.03), 0.05, 0.05],
			[p + Vector3(-0.02, 0.07, -0.035), 0.07, 0.07],
			[p + Vector3(-0.02, 0.05, -0.035), 0.05, 0.05]
		],
		WOOD * 2.2,
		{"flat": true, "sub": 1, "sides": 4}
	)
	var knee := Vector3(-0.15, 0.58, -0.27)
	return [knee, p + Vector3(0.06, -0.02, 0.05), knee + Vector3(0, -0.03, -0.12), p]


## Long tongs, with a bar in the coals.
func _tongs(c: Vector3) -> Array[Vector3]:
	var p := c + Vector3(0.03, -0.2, -0.33)
	var tip := p + Vector3(-0.02, 0.0, -0.62)
	for side: float in [-1.0, 1.0]:
		_limb(
			[
				p + Vector3(side * 0.035, 0, 0.05),
				p.lerp(tip, 0.7),
				tip + Vector3(side * 0.02, 0, 0)
			],
			[0.012, 0.012, 0.012],
			IRON,
			4
		)
	_limb([tip, tip + Vector3(0.0, 0.0, -0.3)], [0.022, 0.018], IRON * 1.5, 4)
	return [
		p + Vector3(-0.1, -0.01, 0.04),
		p + Vector3(0.1, 0.0, 0.07),
		p + Vector3(-0.01, 0.0, -0.06),
		p + Vector3(0.02, 0.0, -0.02)
	]


func _basket(foot: Vector3, r: float, tall: float, load_col: Color) -> void:
	_tube(
		[
			[foot, r * 0.74, r * 0.66],
			[foot + Vector3(0, tall * 0.5, 0), r * 0.93, r * 0.82],
			[foot + Vector3(0, tall, 0), r, r * 0.88],
			[foot + Vector3(0, tall * 0.9, 0), r * 0.86, r * 0.76]
		],
		WICKER,
		{"flat": true, "fold": 0.05, "beat": 12.0}
	)
	for k in range(7):  # heaped over the rim
		var a := k * 2.4
		var at := foot + Vector3(sin(a) * r * 0.4, tall * 0.97, cos(a) * r * 0.38)
		var along := Vector3(cos(a * 1.7), 0.12, sin(a * 1.7)) * r * 0.62
		if load_col == FISH:
			_fish(at - along * 0.5, along * 1.25)
		else:
			_limb(
				[at - along * 0.7, at + Vector3(0, r * 0.3, 0), at + along * 0.8],
				[r * 0.14, r * 0.27, r * 0.1],
				load_col * rng.randf_range(0.7, 1.5),
				5
			)


func _fish(nose: Vector3, along: Vector3) -> void:
	var tail := nose + along
	_tube(
		[
			[nose, 0.008, 0.01],
			[nose.lerp(tail, 0.35), 0.022, 0.036],
			[nose.lerp(tail, 0.82), 0.008, 0.01],
			[tail, 0.007, 0.034]
		],
		FISH * rng.randf_range(0.75, 1.1),
		{"sides": 6, "sub": 1}
	)
