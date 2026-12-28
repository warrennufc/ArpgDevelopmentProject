extends RefCounted
## PLACEHOLDER people for the Act 4 town (World & Levels tool, not shipped; called by
## hospice_folk.gd): still figures with a real build under their clothes, until Art's
## townsfolk and Animation's idles exist (issue #171). Each is one small mesh, posed by
## hand: a spine, two-bone arms and legs, a kirtle or coat, a mantle, headgear, and the
## thing the hands are busy with, so that who they are reads from the game camera.
##
## References: the dress of 15th and 16th-century Irish carving and drawing (long
## saffron leine, shaggy brat with a rolled collar, linen headrolls, quilted aketon and
## kettle hat), and the pilgrims in docs/art/inspiration/2026-12-25-act4-hospice-last-lantern.
## Original work.
##
## A person stands at the origin on y = 0 and looks along -Z.

const SKIN := Color(0.46, 0.285, 0.2)
const LINEN := Color(0.5, 0.45, 0.36)
const WOOD := Color(0.17, 0.105, 0.06)
const LEATHER := Color(0.13, 0.075, 0.042)
const IRON := Color(0.12, 0.125, 0.14)
const STEEL := Color(0.3, 0.32, 0.36)
const BRASS := Color(0.42, 0.29, 0.1)
const HAIR := {
	"dark": Color(0.045, 0.03, 0.022),
	"brown": Color(0.12, 0.066, 0.033),
	"red": Color(0.24, 0.085, 0.03),
	"grey": Color(0.33, 0.32, 0.31),
	"white": Color(0.52, 0.51, 0.49),
}
## Pelvis, chest, neck and head of each pose, and how far the head nods.
const SPINES := {
	"stand":
	[Vector3(0, 0.95, 0), Vector3(0, 1.27, 0.0), Vector3(0, 1.46, -0.01), Vector3(0, 1.61, -0.03)],
	"kneel":
	[
		Vector3(0, 0.47, 0.05),
		Vector3(0, 0.79, 0.01),
		Vector3(0, 0.97, -0.03),
		Vector3(0, 1.1, -0.09)
	],
	"sit":
	[
		Vector3(0, 0.44, 0.08),
		Vector3(0, 0.75, 0.03),
		Vector3(0, 0.92, -0.03),
		Vector3(0, 1.05, -0.09)
	],
}
const NOD := {"stand": 0.08, "kneel": 0.42, "sit": 0.22}
const UPPER_ARM := 0.29
const FOREARM := 0.27
const THIGH := 0.42
const SHIN := 0.42

var st: SurfaceTool
var rng := RandomNumberGenerator.new()
## Where the piece stands, and its vertex alpha (the stone material reads 0 as plain).
var frame := Transform3D()
var alpha := 1.0
## True for the plain copy of a person that only casts their shadow.
var coarse := false


## Draws one person into `surface`. `look` (all optional but `pose` and `kirtle`):
## pose, does (what the hands do), kirtle, mantle, hose colours, hem (height of the
## kirtle's hem), head (see _headgear), hair, beard (0 to 1), stoop, apron, quilted.
func draw(surface: SurfaceTool, look: Dictionary, seed_value: int) -> void:
	st = surface
	rng.seed = seed_value
	var pose: String = look["pose"]
	var s: Array = SPINES[pose].duplicate()
	var stoop: float = look.get("stoop", 0.0)
	s[1] += Vector3(0, -0.03, -0.07) * stoop
	s[2] += Vector3(0, -0.07, -0.16) * stoop
	s[3] += Vector3(0, -0.11, -0.25) * stoop
	if pose == "stand":  # weight on one leg
		var hip := 0.03 if seed_value % 2 == 0 else -0.03
		s[0].x += hip
		s[1].x -= hip * 0.3
	_legs(pose, s, look)
	_trunk(pose, s, look)
	_arms(pose, s, look)
	if look.has("mantle"):
		_mantle(pose, s, look["mantle"])
	_head(s, look)


## A length of log to sit on, under a sitting figure.
func seat(col: Color) -> void:
	var a := Vector3(-0.42, 0.17, 0.12)
	var c := Vector3(0.4, 0.17, 0.14)
	_tube([[a, 0.17, 0.17], [a.lerp(c, 0.5), 0.18, 0.175], [c, 0.165, 0.17]], col, {"sub": 1})
	for end: Vector3 in [a, c]:
		var out := (end - a.lerp(c, 0.5)).normalized()
		_tube([[end, 0.165, 0.165], [end + out * 0.004, 0.002, 0.002]], col * 2.6, {"sub": 1})


# --- the body under the clothes -------------------------------------------------


func _legs(pose: String, s: Array, look: Dictionary) -> void:
	var hose: Color = look.get("hose", Color(0.1, 0.09, 0.085))
	for side: float in [-1.0, 1.0]:
		var hip: Vector3 = s[0] + Vector3(side * 0.09, -0.04, 0)
		if pose == "stand":
			var ankle := Vector3(side * 0.12, 0.09, 0.05 if side * s[0].x > 0.0 else -0.09)
			var knee := _joint(hip, ankle, THIGH, SHIN, Vector3(side * 0.1, 0, -1))
			_limb([hip, knee, ankle], [0.095, 0.062, 0.043], hose)
			_shoe(ankle, side * 0.3)
		elif pose == "kneel":
			var knee := Vector3(side * 0.12, 0.08, -0.1)
			_limb([hip, knee], [0.11, 0.08], hose)
			_limb([knee, Vector3(side * 0.1, 0.07, 0.36)], [0.07, 0.045], hose)
			_limb(
				[Vector3(side * 0.1, 0.09, 0.37), Vector3(side * 0.1, 0.03, 0.52)],
				[0.05, 0.035],
				LEATHER
			)
		else:
			var knee := Vector3(side * 0.15, 0.49, -0.34)
			var ankle := Vector3(side * 0.14, 0.09, -0.4 - 0.1 * side)
			_limb([hip, knee, ankle], [0.1, 0.075, 0.043], hose)
			_shoe(ankle, side * 0.25)


func _shoe(ankle: Vector3, turn: float) -> void:
	var ahead := Vector3(sin(turn), 0, -cos(turn))
	var sole := Vector3(ankle.x, 0.045, ankle.z)
	_limb([sole - ahead * 0.06, sole + ahead * 0.08], [0.05, 0.052], LEATHER)
	_limb([sole + ahead * 0.06, sole + ahead * 0.18], [0.048, 0.03], LEATHER)
	_limb([ankle + Vector3(0, 0.06, 0), sole], [0.053, 0.05], LEATHER)


func _trunk(pose: String, s: Array, look: Dictionary) -> void:
	var col: Color = look["kirtle"]
	var waist: Vector3 = s[0].lerp(s[1], 0.3)
	var broad := 0.98 if look.get("quilted", false) else 0.92
	var rows := [
		[waist, 0.155 * broad, 0.115],
		[s[0].lerp(s[1], 0.62), 0.178 * broad, 0.125],
		[s[1] + Vector3(0, 0.03, 0), 0.198 * broad, 0.125],
		[s[2] + Vector3(0, -0.075, 0.01), 0.185 * broad, 0.095],
		[s[2] + Vector3(0, -0.025, 0.005), 0.085, 0.07],
		[s[2] + Vector3(0, 0.01, 0), 0.062, 0.058],
	]
	if look.get("quilted", false):
		for r in range(3):
			rows[r][1] += 0.02
			rows[r][2] += 0.025
	_tube(rows, col, {"fold": 0.018, "beat": 9.0})
	_skirt(pose, s, waist, look)
	# Belt, with a purse on it.
	_tube(
		[
			[waist + Vector3(0, -0.025, 0), 0.168, 0.128],
			[waist + Vector3(0, 0.02, 0), 0.165, 0.126]
		],
		LEATHER,
		{"sub": 1}
	)
	if pose == "stand":
		var purse := waist + Vector3(-0.135, -0.06, -0.09)
		_limb([purse, purse + Vector3(-0.01, -0.1, -0.01)], [0.035, 0.052], LEATHER * 1.5)


func _skirt(pose: String, s: Array, waist: Vector3, look: Dictionary) -> void:
	var col: Color = look["kirtle"]
	var folds := {"fold": 0.1, "beat": 8.0, "loose_first": false, "flat": true, "hem": 0.55}
	if pose == "stand":
		var hem: float = look.get("hem", 0.5)
		var drop := waist.y - hem
		var flare := 0.1 + drop * 0.13
		_tube(
			[
				[waist, 0.158, 0.118],
				[s[0] + Vector3(0, 0.0, 0.0), 0.192, 0.158],
				[Vector3(s[0].x * 0.6, waist.y - drop * 0.6, -0.01), 0.17 + flare * 0.5, 0.2],
				[Vector3(0, hem, 0.0), 0.15 + flare, 0.14 + flare],
			],
			col,
			folds
		)
	elif pose == "kneel":
		_tube(
			[
				[waist, 0.158, 0.118],
				[s[0] + Vector3(0, 0.02, 0.01), 0.195, 0.16],
				[Vector3(0, 0.24, 0.05), 0.23, 0.24],
				[Vector3(0, 0.07, 0.13), 0.28, 0.38],
				[Vector3(0, 0.005, 0.16), 0.34, 0.46],
			],
			col,
			folds
		)
	else:
		# Over the lap, then down from the knees.
		_tube(
			[
				[waist, 0.158, 0.118],
				[s[0] + Vector3(0, 0.03, -0.02), 0.2, 0.17],
				[Vector3(0, 0.485, -0.14), 0.22, 0.135],
				[Vector3(0, 0.49, -0.3), 0.225, 0.115],
				[Vector3(0, 0.4, -0.425), 0.225, 0.1],
				[Vector3(0, 0.29, -0.45), 0.222, 0.095],
				[Vector3(0, minf(look.get("hem", 0.2), 0.24), -0.45), 0.23, 0.095],
			],
			col,
			{"fold": 0.07, "beat": 7.0, "loose_first": false, "hem": 0.6}
		)
	if look.has("apron"):
		var a: Color = look["apron"]
		var low: float = maxf(look.get("hem", 0.5) + 0.06, 0.3)
		if pose == "stand":
			_tube(
				[
					[s[1] + Vector3(0, 0.02, -0.012), 0.19, 0.135],
					[waist + Vector3(0, 0, -0.012), 0.168, 0.13],
					[s[0] + Vector3(0, 0, -0.012), 0.205, 0.165],
					[Vector3(0, low, -0.02), 0.27, 0.25],
				],
				a,
				{"from": -0.85, "to": 0.85, "fold": 0.03, "beat": 6.0, "flat": true}
			)


# --- arms, and what the hands are doing -------------------------------------------


func _arms(pose: String, s: Array, look: Dictionary) -> void:
	var c: Vector3 = s[1]
	var reach := _hands(String(look.get("does", "clasp")), c, pose, look)
	var sleeve: Color = look.get("sleeve", look["kirtle"])
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var shoulder: Vector3 = s[2] + Vector3(side * 0.185, -0.085, 0.01)
		var wrist: Vector3 = reach[i]
		var elbow := _joint(shoulder, wrist, UPPER_ARM, FOREARM, Vector3(side * 0.75, -1, 0.5))
		var line := wrist - elbow
		wrist = elbow + line.limit_length(FOREARM)
		_limb([shoulder, elbow], [0.069, 0.056], sleeve)
		if look.get("bare_arms", false):
			_limb([elbow, wrist], [0.05, 0.034], SKIN)
			_limb([elbow.lerp(shoulder, 0.25), elbow], [0.068, 0.066], sleeve * 1.15)
		else:
			_limb([elbow, elbow.lerp(wrist, 0.95)], [0.062, 0.056], sleeve)
		var fingers: Vector3 = reach[i + 2]
		var hand := wrist + (fingers - wrist).limit_length(0.13)
		_limb([wrist, hand], [0.036, 0.034], SKIN)


## Left wrist, right wrist, and where each hand points; draws what they hold.
# gdlint:ignore = max-returns
func _hands(does: String, c: Vector3, pose: String, look: Dictionary) -> Array[Vector3]:
	var belt := c + Vector3(0, -0.22, -0.23)
	var rest_l := c + Vector3(-0.25, -0.38, -0.04)
	var rest_r := c + Vector3(0.25, -0.38, -0.04)
	if pose != "stand":
		rest_l = Vector3(-0.15, 0.55 if pose == "sit" else 0.45, -0.28 if pose == "sit" else -0.16)
		rest_r = rest_l * Vector3(-1, 1, 1)
	var down := Vector3(0, -0.12, -0.04)
	var hands: Array[Vector3] = [
		belt + Vector3(-0.055, 0, 0),
		belt + Vector3(0.055, 0.02, 0),
		belt + Vector3(0.05, -0.02, -0.03),
		belt + Vector3(-0.05, 0.0, -0.03)
	]
	match does:
		"staff", "spear":
			var grip := Vector3(0.31, c.y - 0.06, -0.27)
			var top := 1.78 if does == "staff" else 2.35
			var foot := Vector3(0.33, 0.0, -0.31)
			var tip := foot + (grip - foot) / (grip.y - foot.y) * top
			_limb([foot, tip], [0.019, 0.017], WOOD)
			if does == "spear":
				_blade(tip, tip + (tip - foot).normalized() * 0.34, 0.045)
			else:
				_limb([tip, tip + Vector3(0, 0.05, 0)], [0.032, 0.026], WOOD * 1.4)
			var l := rest_l if pose != "stand" else belt + Vector3(-0.07, 0.02, 0)
			hands = [l, grip + Vector3(-0.02, -0.03, 0.05), l + Vector3(0.1, 0, -0.03), grip]
		"pray":
			var p := c + Vector3(0, 0.03, -0.27)
			var up := Vector3(0, 0.12, -0.03)
			hands = [
				p + Vector3(-0.034, 0, 0),
				p + Vector3(0.034, 0, 0),
				p + up + Vector3(-0.012, 0, 0),
				p + up + Vector3(0.012, 0, 0)
			]
		"crossed":
			var p := c + Vector3(0, -0.1, -0.2)
			hands = [
				p + Vector3(0.06, 0.03, 0),
				p + Vector3(-0.06, -0.02, -0.04),
				p + Vector3(0.18, 0.05, 0.04),
				p + Vector3(-0.18, 0.0, 0.02)
			]
		"warm":
			var p := c + Vector3(0, -0.12, -0.44)
			hands = [
				p + Vector3(-0.15, 0, 0),
				p + Vector3(0.15, 0.03, 0),
				p + Vector3(-0.13, 0.04, -0.12),
				p + Vector3(0.13, 0.07, -0.12)
			]
		"speak":
			var p := c + Vector3(0.27, -0.04, -0.33)
			hands = [
				belt + Vector3(-0.07, 0, 0),
				p,
				belt + Vector3(0.05, 0, -0.02),
				p + Vector3(0.05, 0.07, -0.1)
			]
		"bowl":
			var p := c + Vector3(0, -0.17, -0.33)
			_tube(
				[
					[p + Vector3(0, -0.04, 0), 0.05, 0.05],
					[p + Vector3(0, 0.0, 0), 0.1, 0.1],
					[p + Vector3(0, 0.05, 0), 0.125, 0.125],
					[p + Vector3(0, 0.035, 0), 0.1, 0.1]
				],
				WOOD * 2.0,
				{"flat": true, "sub": 1}
			)
			hands = [
				p + Vector3(-0.14, -0.03, 0.05),
				p + Vector3(0.14, -0.03, 0.05),
				p + Vector3(-0.05, -0.04, 0),
				p + Vector3(0.05, -0.04, 0)
			]
		"baby":
			var p := c + Vector3(0, -0.09, -0.21)
			_limb([p + Vector3(-0.17, 0.06, 0), p + Vector3(0.15, -0.03, 0)], [0.075, 0.06], LINEN)
			var crown := p + Vector3(-0.2, 0.09, -0.01)
			_limb([crown, crown + Vector3(-0.02, 0.01, 0)], [0.06, 0.06], SKIN)
			_limb([crown + Vector3(-0.03, 0.02, 0.02), crown], [0.068, 0.05], LINEN * 0.9)
			hands = [
				p + Vector3(-0.07, -0.06, -0.06),
				p + Vector3(0.1, -0.07, -0.05),
				p + Vector3(0.05, -0.07, -0.07),
				p + Vector3(-0.02, -0.08, -0.06)
			]
		"hammer":
			var p := c + Vector3(0.3, -0.26, -0.26)
			_limb([p + Vector3(0, -0.02, 0.1), p + Vector3(0, 0.05, -0.28)], [0.016, 0.018], WOOD)
			var head := p + Vector3(0, 0.05, -0.27)
			_limb(
				[head + Vector3(0, 0.08, 0.01), head + Vector3(0, -0.08, -0.01)], [0.04, 0.04], IRON
			)
			var hip := c + Vector3(-0.21, -0.27, -0.08)
			hands = [hip, p, hip + Vector3(0.08, -0.02, 0), p + Vector3(0, 0.02, -0.07)]
		"axe":
			# Both hands on the head of a long axe set down in front of him.
			var p := Vector3(0, c.y - 0.1, -0.34)
			_limb([Vector3(0, 0, -0.37), p + Vector3(0, 0.14, 0)], [0.02, 0.022], WOOD)
			_axe_head(p + Vector3(0, 0.1, 0))
			hands = [
				p + Vector3(-0.05, 0.03, 0.05),
				p + Vector3(0.05, 0.07, 0.05),
				p + Vector3(0.03, 0.02, -0.02),
				p + Vector3(-0.03, 0.07, -0.02)
			]
		"lantern":
			var p := c + Vector3(0.24, 0.02, -0.4)
			_horn_lantern(p + Vector3(0, -0.06, -0.06))
			hands = [
				belt + Vector3(-0.06, 0.02, 0),
				p,
				belt + Vector3(0.05, 0, -0.02),
				p + Vector3(0, -0.04, -0.07)
			]
		"astrolabe":
			var p := c + Vector3(0.12, 0.14, -0.37)
			var o := p + Vector3(0, -0.13, -0.05)
			for k in range(14):
				var a := TAU * k / 14.0
				var b := TAU * (k + 1) / 14.0
				_limb(
					[
						o + Vector3(cos(a), sin(a), 0) * 0.095,
						o + Vector3(cos(b), sin(b), 0) * 0.095
					],
					[0.012, 0.012],
					BRASS,
					4
				)
			_limb(
				[o + Vector3(-0.07, -0.05, 0), o + Vector3(0.07, 0.05, 0)], [0.01, 0.01], BRASS, 4
			)
			hands = [
				o + Vector3(-0.13, -0.08, 0.04),
				p,
				o + Vector3(-0.05, -0.05, 0),
				p + Vector3(0, -0.03, -0.05)
			]
		"hold_hand":
			var side: float = look.get("hold", 1.0)
			var high := c + Vector3(side * 0.3, 0.16, -0.05)
			var other := Vector3(-side * 0.24, c.y - 0.36, -0.06)
			var pair: Array[Vector3] = [
				other, high, other + down, high + Vector3(side * 0.04, 0.09, 0)
			]
			if side < 0.0:
				pair = [high, other, high + Vector3(side * 0.04, 0.09, 0), other + down]
			hands = pair
		"lead":  # a child's hand in the left one
			var p := Vector3(-0.31, c.y - 0.3, -0.04)
			hands = [
				p,
				belt + Vector3(0.06, 0, 0),
				p + Vector3(-0.03, -0.12, 0),
				belt + Vector3(-0.06, 0, -0.02)
			]
		"knees":
			var p := Vector3(0, 0.545, -0.36)
			hands = [
				p + Vector3(-0.1, 0.03, 0.02),
				p + Vector3(0.1, 0.0, 0.0),
				p + Vector3(0.04, 0.02, -0.02),
				p + Vector3(-0.04, 0.0, -0.03)
			]
		"rest":
			hands = [rest_l, rest_r, rest_l + down, rest_r + down]
	return hands


func _blade(a: Vector3, tip: Vector3, w: float) -> void:
	var mid := a.lerp(tip, 0.35)
	_tube([[a, 0.014, 0.012], [mid, w, 0.012], [tip, 0.002, 0.002]], STEEL, {"sides": 6, "sub": 1})


func _axe_head(at: Vector3) -> void:
	# A broad bearded blade out to the side.
	var pts := [
		at + Vector3(0.02, 0.05, 0),
		at + Vector3(0.17, 0.14, 0),
		at + Vector3(0.2, -0.02, 0),
		at + Vector3(0.15, -0.17, 0),
		at + Vector3(0.02, -0.05, 0)
	]
	for z: float in [-0.012, 0.012]:
		for k in range(1, 4):
			_flat(pts[0] + Vector3(0, 0, z), pts[k], pts[k + 1], STEEL, Vector3(0, 0, z))


func _horn_lantern(at: Vector3) -> void:
	_limb([at, at + Vector3(0, -0.06, 0)], [0.008, 0.008], IRON, 4)
	_tube(
		[[at + Vector3(0, -0.06, 0), 0.01, 0.01], [at + Vector3(0, -0.13, 0), 0.085, 0.085]],
		IRON,
		{"sides": 6, "sub": 1}
	)
	# The horn panes are plain pale here; the light comes from the lamp beside it.
	_tube(
		[[at + Vector3(0, -0.13, 0), 0.066, 0.066], [at + Vector3(0, -0.29, 0), 0.066, 0.066]],
		Color(1.0, 0.72, 0.36),
		{"sides": 6, "sub": 1}
	)
	_tube(
		[[at + Vector3(0, -0.29, 0), 0.085, 0.085], [at + Vector3(0, -0.315, 0), 0.085, 0.085]],
		IRON,
		{"sides": 6, "sub": 1}
	)


# --- mantle, head and headgear ----------------------------------------------------


## The brat: a heavy woollen mantle round the shoulders with a rolled, shaggy collar,
## open down the front so that the body, belt and hands show.
func _mantle(pose: String, s: Array, col: Color) -> void:
	var n: Vector3 = s[2]
	var c: Vector3 = s[1]
	var rows := [
		[n + Vector3(0, 0.02, 0.01), 0.085, 0.085],
		[n + Vector3(0, -0.05, 0.015), 0.2, 0.125],
		[n + Vector3(0, -0.15, 0.03), 0.272, 0.165],
		[c + Vector3(0, -0.12, 0.05), 0.3, 0.19],
	]
	if pose == "stand":
		rows.append([Vector3(0, 0.75, 0.08), 0.31, 0.22])
		rows.append([Vector3(0, 0.24, 0.1), 0.35, 0.27])
	elif pose == "kneel":
		rows.append([Vector3(0, 0.36, 0.13), 0.31, 0.29])
		rows.append([Vector3(0, 0.1, 0.24), 0.36, 0.42])
		rows.append([Vector3(0, 0.02, 0.29), 0.41, 0.5])
	else:
		rows.append([Vector3(0, 0.38, 0.13), 0.31, 0.24])
		rows.append([Vector3(0, 0.12, 0.16), 0.33, 0.29])
		rows.append([Vector3(0, 0.02, 0.18), 0.37, 0.35])
	var gape := 0.95 if pose != "stand" else 0.85
	_tube(
		rows,
		col,
		{
			"from": gape,
			"to": TAU - gape,
			"fold": 0.1,
			"beat": 7.0,
			"loose_first": false,
			"flat": true,
			"hem": 0.6,
			"sides": 26
		}
	)
	# The collar, a thick roll of shaggy fleece.
	var roll := []
	var thick := []
	for k in range(17):
		var a := lerpf(0.5, TAU - 0.5, k / 16.0)
		roll.append(n + Vector3(sin(a) * 0.13, -0.03 - 0.05 * cos(a * 0.5) ** 2, -cos(a) * 0.11))
		thick.append(0.04 + 0.006 * (k % 2) + rng.randf() * 0.006)
	_limb(roll, thick, col * 1.18, 7)
	_limb(
		[n + Vector3(0.05, -0.1, -0.125), n + Vector3(0.05, -0.1, -0.14)], [0.025, 0.02], BRASS, 6
	)


func _head(s: Array, look: Dictionary) -> void:
	var turn := rng.randf_range(-0.35, 0.35)
	var nod: float = NOD[look["pose"]] + 0.25 * look.get("stoop", 0.0) + look.get("nod", 0.0)
	var o := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -nod), s[3])
	_limb([s[2] + Vector3(0, -0.03, 0.01), s[3] + Vector3(0, -0.05, 0.015)], [0.055, 0.052], SKIN)
	var face := [
		[Vector3(0, -0.122, -0.045), 0.022, 0.02],
		[Vector3(0, -0.1, -0.035), 0.044, 0.05],
		[Vector3(0, -0.05, -0.012), 0.063, 0.08],
		[Vector3(0, 0.01, -0.002), 0.072, 0.092],
		[Vector3(0, 0.065, 0.004), 0.071, 0.09],
		[Vector3(0, 0.108, 0.008), 0.048, 0.062],
		[Vector3(0, 0.124, 0.01), 0.012, 0.016],
	]
	_tube(face, SKIN, {"o": o, "flat": true, "sides": 11})
	# Nose, brows and the shadow of the eyes: just enough to say which way they look.
	_limb([o * Vector3(0, 0.022, -0.086), o * Vector3(0, -0.022, -0.106)], [0.009, 0.015], SKIN, 6)
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.03, 0.018, -0.081)
		_limb(
			[o * (eye + Vector3(-0.012, 0, 0)), o * (eye + Vector3(0.012, 0, 0))],
			[0.009, 0.009],
			SKIN * 0.3,
			4
		)
	var hair: Color = HAIR[look.get("hair", "brown")]
	var beard: float = look.get("beard", 0.0)
	if beard > 0.0:
		_tube(
			[
				[Vector3(0, -0.018, -0.03), 0.066, 0.068],
				[Vector3(0, -0.07, -0.045), 0.062, 0.07],
				[Vector3(0, -0.11 - 0.05 * beard, -0.055), 0.045, 0.045],
				[Vector3(0, -0.13 - 0.13 * beard, -0.05), 0.012, 0.012],
			],
			hair,
			{"o": o, "from": -1.75, "to": 1.75, "flat": true, "fold": 0.06, "beat": 9.0}
		)
	_headgear(String(look.get("head", "bare")), o, look, hair)


func _headgear(kind: String, o: Transform3D, look: Dictionary, hair: Color) -> void:
	var back := {"o": o, "from": 0.95, "to": TAU - 0.95, "flat": true, "fold": 0.03, "beat": 8.0}
	if kind in ["bare", "straw", "band"]:
		var low := -0.13 if kind != "band" else -0.2
		_tube(
			[
				[Vector3(0, low, 0.035), 0.06, 0.055],
				[Vector3(0, -0.05, 0.02), 0.081, 0.09],
				[Vector3(0, 0.03, 0.008), 0.084, 0.102],
			],
			hair,
			back
		)
		_tube(
			[
				[Vector3(0, 0.045, 0.01), 0.083, 0.101],
				[Vector3(0, 0.085, 0.01), 0.078, 0.095],
				[Vector3(0, 0.125, 0.012), 0.05, 0.062],
				[Vector3(0, 0.14, 0.014), 0.008, 0.01]
			],
			hair,
			{"o": o, "flat": true, "fold": 0.03, "beat": 7.0}
		)
	match kind:
		"hood", "cowl":
			var col: Color = look.get("mantle", look["kirtle"]) * 1.08
			back["from"] = 0.7
			back["to"] = TAU - 0.7
			_tube(
				[
					[Vector3(0, -0.2, 0.03), 0.14, 0.13],
					[Vector3(0, -0.1, 0.02), 0.095, 0.115],
					[Vector3(0, 0.0, 0.006), 0.098, 0.125],
					[Vector3(0, 0.08, 0.006), 0.095, 0.125],
				],
				col,
				back
			)
			_tube(
				[
					[Vector3(0, 0.078, 0.004), 0.096, 0.127],
					[Vector3(0, 0.125, 0.01), 0.075, 0.105],
					[Vector3(0, 0.155, 0.03), 0.035, 0.05],
					[Vector3(0, 0.162, 0.045), 0.004, 0.004]
				],
				col,
				{"o": o, "flat": true}
			)
		"veil":
			var cloth: Color = look.get("linen", LINEN)
			_tube(
				[
					[Vector3(0, -0.3, 0.07), 0.19, 0.11],
					[Vector3(0, -0.18, 0.05), 0.135, 0.105],
					[Vector3(0, -0.06, 0.02), 0.092, 0.108],
					[Vector3(0, 0.05, 0.006), 0.088, 0.108],
				],
				cloth,
				{"o": o, "from": 1.0, "to": TAU - 1.0, "flat": true, "fold": 0.09, "beat": 7.0}
			)
			_tube(
				[
					[Vector3(0, 0.048, 0.004), 0.087, 0.107],
					[Vector3(0, 0.11, 0.01), 0.07, 0.085],
					[Vector3(0, 0.14, 0.014), 0.008, 0.01]
				],
				cloth,
				{"o": o, "flat": true}
			)
			_tube(  # the wimple under the chin
				[
					[Vector3(0, -0.21, 0.0), 0.115, 0.1],
					[Vector3(0, -0.14, 0.0), 0.075, 0.08],
					[Vector3(0, -0.08, -0.008), 0.07, 0.088]
				],
				cloth * 0.92,
				{"o": o, "flat": true, "fold": 0.04, "beat": 6.0}
			)
		"roll":
			# The great linen headroll of an Irish goodwife.
			for k in range(3):
				var y := 0.055 + 0.042 * k
				_tube(
					[
						[Vector3(0, y - 0.03, 0.01), 0.085 - 0.012 * k, 0.1 - 0.012 * k],
						[Vector3(0, y, 0.01), 0.108 - 0.014 * k, 0.122 - 0.014 * k],
						[Vector3(0, y + 0.03, 0.012), 0.08 - 0.014 * k, 0.094 - 0.014 * k],
						[Vector3(0, y + 0.035, 0.012), 0.004, 0.004]
					],
					LINEN * (1.0 - 0.06 * (k % 2)),
					{"o": o, "flat": true, "fold": 0.03, "beat": 5.0}
				)
			_tube(
				[
					[Vector3(0, -0.12, 0.04), 0.062, 0.05],
					[Vector3(0, -0.03, 0.015), 0.08, 0.09],
					[Vector3(0, 0.04, 0.008), 0.08, 0.095]
				],
				hair,
				back
			)
		"coif":
			_tube(
				[
					[Vector3(0, -0.1, 0.012), 0.066, 0.075],
					[Vector3(0, -0.03, 0.008), 0.079, 0.096],
					[Vector3(0, 0.05, 0.008), 0.08, 0.1]
				],
				LINEN,
				back
			)
			_tube(
				[
					[Vector3(0, 0.048, 0.007), 0.08, 0.1],
					[Vector3(0, 0.11, 0.01), 0.062, 0.078],
					[Vector3(0, 0.137, 0.014), 0.006, 0.008]
				],
				LINEN,
				{"o": o, "flat": true}
			)
		"kettle", "bascinet":
			_mail_collar(o)
			var brim := kind == "kettle"
			var rows := [
				[Vector3(0, 0.03 if brim else -0.04, 0.005), 0.1, 0.118],
				[Vector3(0, 0.09, 0.005), 0.093, 0.112],
				[Vector3(0, 0.15, 0.01), 0.055, 0.068],
				[Vector3(0, 0.185 if brim else 0.215, 0.02), 0.006, 0.006]
			]
			if brim:
				rows.push_front([Vector3(0, 0.032, 0.005), 0.165, 0.185])
				rows.push_front([Vector3(0, 0.012, 0.005), 0.19, 0.21])
				_tube(rows, STEEL, {"o": o, "flat": true, "sides": 18})
			else:
				var open := rows.slice(0, 2)
				_tube(
					open, STEEL, {"o": o, "flat": true, "from": 0.62, "to": TAU - 0.62, "sides": 18}
				)
				_tube(rows.slice(1), STEEL, {"o": o, "flat": true, "sides": 18})
		"straw":
			_tube(
				[
					[Vector3(0, 0.03, 0.005), 0.23, 0.24],
					[Vector3(0, 0.055, 0.005), 0.16, 0.175],
					[Vector3(0, 0.065, 0.005), 0.092, 0.11],
					[Vector3(0, 0.15, 0.01), 0.075, 0.09],
					[Vector3(0, 0.165, 0.01), 0.006, 0.006]
				],
				Color(0.36, 0.26, 0.12),
				{"o": o, "flat": true, "sides": 18, "fold": 0.03, "beat": 3.0}
			)
		"band":
			_tube(
				[[Vector3(0, 0.05, 0.006), 0.087, 0.105], [Vector3(0, 0.078, 0.006), 0.085, 0.103]],
				BRASS,
				{"o": o, "flat": true, "sub": 1}
			)


func _mail_collar(o: Transform3D) -> void:
	_tube(
		[
			[Vector3(0, -0.26, 0.02), 0.2, 0.15],
			[Vector3(0, -0.2, 0.02), 0.175, 0.14],
			[Vector3(0, -0.11, 0.01), 0.085, 0.095],
			[Vector3(0, 0.0, 0.008), 0.088, 0.106]
		],
		IRON * 1.5,
		{"o": o, "from": 0.6, "to": TAU - 0.6, "flat": true, "fold": 0.03, "beat": 11.0}
	)


# --- shapes ------------------------------------------------------------------------


## The bend between two bones that end at `a` and `c`, on the side `pole` points to.
static func _joint(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var line := c - a
	var d := clampf(line.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var dir := line.normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var off := sqrt(maxf(l1 * l1 - along * along, 0.0))
	return a + dir * along + (pole - dir * pole.dot(dir)).normalized() * off


## A round limb through `pts`, closed and rounded at both ends.
func _limb(pts: Array, radii: Array, col: Color, sides := 6) -> void:
	var rows := []
	if coarse:
		for i in range(pts.size()):
			rows.append([pts[i], radii[i], radii[i]])
		_tube(rows, col, {"sides": sides, "sub": 1})
		return
	var first: Vector3 = ((pts[1] as Vector3) - pts[0]).normalized()
	rows.append([pts[0] - first * radii[0] * 0.6, radii[0] * 0.15, radii[0] * 0.15])
	rows.append([pts[0] - first * radii[0] * 0.35, radii[0] * 0.75, radii[0] * 0.75])
	for i in range(pts.size()):
		rows.append([pts[i], radii[i], radii[i]])
	var n := pts.size() - 1
	var end: Vector3 = ((pts[n] as Vector3) - pts[n - 1]).normalized()
	rows.append([pts[n] + end * radii[n] * 0.5, radii[n] * 0.75, radii[n] * 0.75])
	rows.append([pts[n] + end * radii[n] * 0.8, radii[n] * 0.12, radii[n] * 0.12])
	_tube(rows, col, {"sides": sides, "sub": 1})


## A smooth skin over rows of [middle, half width, half depth]. Options: `o` a frame;
## `flat` keeps every ring level; `from`/`to` leave it open like a cloak (0 is the
## front); `fold` and `beat` pleat it, looser toward the last row unless `loose_first`;
## `hem` darkens the last row; `sub` in-between rows per step; `sides`.
func _tube(rows: Array, col: Color, opt := {}) -> void:
	var o: Transform3D = opt.get("o", Transform3D())
	var sides: int = opt.get("sides", 13)
	var slim := 1.0
	if coarse:
		sides = maxi(4, sides / 2)
		slim = 0.84  # inside the real figure, or it would blot its own cloth
	var from: float = opt.get("from", 0.0)
	var to: float = opt.get("to", TAU)
	var closed := to - from > TAU - 0.001
	var fold: float = opt.get("fold", 0.0)
	var beat: float = opt.get("beat", 7.0)
	var pleats: bool = not opt.get("loose_first", true)
	var phase := rng.randf() * TAU if fold > 0.0 else 0.0
	var fine := _refine(rows, 1 if coarse else opt.get("sub", 2))
	var grid := []
	var tones := []
	for i in range(fine.size()):
		var t := float(i) / (fine.size() - 1)
		var mid: Vector3 = fine[i][0]
		var along: Vector3 = fine[mini(i + 1, fine.size() - 1)][0] - fine[maxi(i - 1, 0)][0]
		var side := Vector3.RIGHT
		var front := Vector3.FORWARD
		if not opt.get("flat", false):
			along = along.normalized()
			if absf(along.x) > 0.8:
				side = Vector3.UP.cross(along).normalized()
				front = side.cross(along).normalized()
			else:
				front = along.cross(Vector3.RIGHT).normalized()
				if front.z > 0.0:
					front = -front
				side = front.cross(along).normalized()
				if side.x < 0.0:
					side = -side
		var loose := fold * (t if pleats else 1.0)
		var ring := []
		var tone := []
		for j in range(sides + 1):
			var a := lerpf(from, to, float(j) / sides)
			var w := sin(a * beat + phase) + 0.35 * sin(a * (beat * 2.0 - 3.0) - phase + t * 2.0)
			if closed and j == sides:
				ring.append(ring[0])
				tone.append(tone[0])
				continue
			var grow := 1.0 + loose * w
			var at: Vector3 = (
				mid + (side * sin(a) * fine[i][1] + front * cos(a) * fine[i][2]) * grow * slim
			)
			ring.append(o * at)
			var shade := 1.0 + clampf(w * loose * 2.6, -0.4, 0.25)
			tone.append(shade * lerpf(1.0, opt.get("hem", 1.0), smoothstep(0.45, 1.0, t)))
		grid.append(ring)
		tones.append(tone)
	_skin(grid, tones, col, closed)


## Rows with `sub` steps between each pair, along a smooth curve through all of them.
static func _refine(rows: Array, sub: int) -> Array:
	if sub <= 1:
		return rows
	var out := []
	var last := rows.size() - 1
	for i in range(last):
		var p: Array = rows[maxi(i - 1, 0)]
		var a: Array = rows[i]
		var c: Array = rows[i + 1]
		var n: Array = rows[mini(i + 2, last)]
		for k in range(sub):
			var t := float(k) / sub
			(
				out
				. append(
					[
						(a[0] as Vector3).cubic_interpolate(c[0], p[0], n[0], t),
						maxf(cubic_interpolate(a[1], c[1], p[1], n[1], t), 0.002),
						maxf(cubic_interpolate(a[2], c[2], p[2], n[2], t), 0.002),
					]
				)
			)
	out.append(rows[last])
	return out


func _skin(grid: Array, tones: Array, col: Color, closed: bool) -> void:
	var rows := grid.size()
	var cols: int = grid[0].size() - 1
	var normals := []
	for i in range(rows):
		var mid := Vector3.ZERO
		for v: Vector3 in grid[i]:
			mid += v / (cols + 1)
		var row := []
		for j in range(cols + 1):
			var l := j - 1
			var r := j + 1
			if closed:
				l = (j % cols - 1 + cols) % cols
				r = (j % cols + 1) % cols
			var across: Vector3 = grid[i][mini(r, cols)] - grid[i][maxi(l, 0)]
			var up: Vector3 = grid[mini(i + 1, rows - 1)][j] - grid[maxi(i - 1, 0)][j]
			var n := up.cross(across)
			var away: Vector3 = grid[i][j] - mid
			if n.length_squared() < 1e-14:
				n = away if away.length_squared() > 1e-14 else Vector3.UP
			row.append(n.normalized())
		normals.append(row)
	# One sign for the whole sheet: most of it must look away from its own middle.
	var vote := 0.0
	for i in range(rows):
		var mid := Vector3.ZERO
		for v: Vector3 in grid[i]:
			mid += v / (cols + 1)
		for j in range(cols + 1):
			vote += (normals[i][j] as Vector3).dot((grid[i][j] - mid).normalized())
	var flip := -1.0 if vote < 0.0 else 1.0
	for i in range(rows - 1):
		for j in range(cols):
			for tri in [[[0, 0], [1, 1], [1, 0]], [[0, 0], [0, 1], [1, 1]]]:
				var p := []
				var want := Vector3.ZERO
				for q in tri:
					p.append(grid[i + q[0]][j + q[1]])
					want += normals[i + q[0]][j + q[1]] * flip
				var face: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
				if face.length_squared() < 1e-13:
					continue
				# Godot's front faces wind clockwise as seen from the front.
				var order: Array = tri if face.dot(want) < 0.0 else [tri[0], tri[2], tri[1]]
				for q in order:
					var tint := col * float(tones[i + q[0]][j + q[1]])
					tint.a = alpha
					st.set_normal(frame.basis * (normals[i + q[0]][j + q[1]] * flip))
					st.set_color(tint)
					st.add_vertex(frame * (grid[i + q[0]][j + q[1]] as Vector3))


func _flat(a: Vector3, b: Vector3, c: Vector3, col: Color, out: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	var pts := [a, c, b] if n.dot(out) > 0.0 else [a, b, c]
	for p in pts:
		st.set_normal(n if n.dot(out) > 0.0 else -n)
		st.set_color(col)
		st.add_vertex(p)
