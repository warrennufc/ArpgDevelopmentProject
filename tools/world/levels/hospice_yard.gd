extends "res://tools/world/levels/city_landmarks.gd"
## What fills the court of the Act 4 town between its people (World & Levels tool, not
## shipped; hospice_camp.gd extends this): a trestle laid for supper, washing, firewood,
## water casks, the sick asleep on straw, a pack pony and a wolfhound. One entry each in
## the layout's hospice "yard": [kind, x, y, yaw, solid radius]. Kinds are the _y_
## functions below; a solid one also needs its circle in "obstacles".
##
## References: Irish hobbies (small, deep-bodied, heavy-maned ponies) and rough-coated
## wolfhounds; the trestles, bowls and wicker panniers of 16th-century camp drawings.
## Original work.

const PEOPLE := preload("res://tools/world/levels/hospice_people.gd")
const TALLOW := Color(0.62, 0.57, 0.45, 0.0)
const CLAY := Color(0.36, 0.22, 0.14, 0.0)
const STRAW := Color(0.42, 0.35, 0.19, 0.0)
const BREAD := Color(0.4, 0.23, 0.09, 0.0)
const CLOTHS := [
	Color(0.36, 0.31, 0.23, 0.0),
	Color(0.26, 0.21, 0.15, 0.0),
	Color(0.23, 0.12, 0.07, 0.0),
	Color(0.25, 0.25, 0.24, 0.0)
]


func _build_yard(props: Node, yard: Array) -> void:
	for i in range(yard.size()):
		var e: Array = yard[i]
		_begin(Vector2(e[1], e[2]))
		call("_y_" + String(e[0]), Transform3D(Basis(Vector3.UP, e[3]), Vector3.ZERO))
		_end(props, "yard_%02d_%s" % [i, e[0]], float(e[4]))


## Smooth round shapes for animals and sleepers, drawn into this mesh.
func _soft(xf: Transform3D) -> RefCounted:
	var soft: RefCounted = PEOPLE.new()
	(soft.get("rng") as RandomNumberGenerator).seed = rng.randi()
	soft.set("st", st)
	soft.set("alpha", 0.0)  # plain cloth or hide in the town's stone material
	soft.set("frame", xf)
	return soft


## A sack, tied at the neck and slumped to one side, drawn with `soft`.
static func sack(soft: RefCounted, fat: float, col: Color) -> void:
	var rows := [
		[Vector3(0, 0.0, 0), fat * 0.85, fat * 0.8],
		[Vector3(0, 0.1, 0.01), fat * 1.12, fat],
		[Vector3(0.02, 0.24, 0.03), fat * 1.02, fat * 0.92],
		[Vector3(0.04, 0.37, 0.05), 0.05, 0.05],
		[Vector3(0.06, 0.44, 0.06), 0.095, 0.085]
	]
	soft.call("_tube", rows, col, {"flat": true, "fold": 0.09, "beat": 6.0, "sides": 10})


func _y_trestle(xf: Transform3D) -> void:
	for k in range(3):
		KIT.box(
			st,
			xf,
			Vector3(0, 0.76, -0.27 + 0.27 * k),
			Vector3(2.3, 0.055, 0.25),
			TIMBER * rng.randf_range(1.2, 1.7)
		)
	for x: float in [-0.85, 0.85]:
		for s: float in [-1.0, 1.0]:
			KIT.beam(
				st, xf * Vector3(x, 0, s * 0.42), xf * Vector3(x, 0.74, s * 0.12), 0.07, TIMBER
			)
	for s: float in [-1.0, 1.0]:
		KIT.box(st, xf, Vector3(0.05 * s, 0.42, s * 0.8), Vector3(2.0, 0.05, 0.26), TIMBER * 1.5)
		for x: float in [-0.8, 0.8]:
			KIT.box(st, xf, Vector3(x, 0.2, s * 0.8), Vector3(0.07, 0.42, 0.22), TIMBER)
	for k in range(6):  # bowls down both sides
		var at := Vector3(-0.8 + 0.32 * k, 0.79, 0.24 if k % 2 else -0.24)
		KIT.prism(st, xf, at, 0.05, 0.1, 0.06, 9, CLAY, CLAY * 0.35)
	for at: Vector3 in [
		Vector3(-0.45, 0.84, 0.0), Vector3(-0.2, 0.84, 0.04), Vector3(0.62, 0.84, 0)
	]:
		KIT.prism(st, xf, at - Vector3(0, 0.05, 0), 0.13, 0.12, 0.05, 10, BREAD, BREAD)
		KIT.prism(st, xf, at, 0.12, 0.06, 0.055, 10, BREAD * 1.2, BREAD * 1.3)
	KIT.prism(st, xf, Vector3(0.25, 0.79, 0.02), 0.08, 0.11, 0.14, 9, CLAY, CLAY)
	KIT.prism(st, xf, Vector3(0.25, 0.93, 0.02), 0.11, 0.05, 0.12, 9, CLAY, CLAY * 0.3)


## Shirts and sheets on a line between two crutch poles, along local x.
func _y_washing(xf: Transform3D) -> void:
	var a := xf * Vector3(-2.2, 1.9, 0)
	var c := xf * Vector3(2.2, 1.9, 0)
	for e: float in [-2.2, 2.2]:
		KIT.beam(st, xf * Vector3(e, -0.2, 0), xf * Vector3(e, 1.95, 0), 0.08, TIMBER)
		KIT.beam(st, xf * Vector3(e * 1.35, 0, 0.1), xf * Vector3(e, 1.9, 0), 0.02, STRAW)
	var line := func(t: float) -> Vector3: return a.lerp(c, t) - Vector3(0, 0.22 * sin(PI * t), 0)
	for k in range(12):
		KIT.beam(st, line.call(k / 12.0), line.call((k + 1) / 12.0), 0.018, STRAW)
	var out := xf.basis * Vector3.BACK
	var t := 0.07
	for piece in range(5):
		var wide := rng.randf_range(0.11, 0.17)
		var drop := rng.randf_range(0.65, 1.05)
		var col: Color = [LINEN, CLOTHS[0], LINEN, CLOTHS[2], CLOTHS[3]][piece]
		var phase := rng.randf() * TAU
		var cols := 8
		var hang := func(i: int, j: int) -> Vector3:
			var u := float(i) / cols
			var v := j / 3.0
			var blow := sin(u * 9.0 + phase) * 0.06 * v + 0.1 * v * v
			return line.call(t + wide * u) + Vector3(0, -drop * v, 0) + out * blow
		for i in range(cols):
			var tone: Color = col * (0.86 + 0.2 * absf(sin(i * 1.7 + phase)))
			for j in range(3):
				var p: Vector3 = hang.call(i, j)
				var q: Vector3 = hang.call(i + 1, j)
				var r: Vector3 = hang.call(i + 1, j + 1)
				var s: Vector3 = hang.call(i, j + 1)
				KIT.quad(st, p, q, r, s, tone, out)
				KIT.quad(st, p, q, r, s, tone * 0.6, -out)
		t += wide + 0.03


func _y_firewood(xf: Transform3D) -> void:
	for row in range(4):
		for k in range(8 - row):
			var x := -0.72 + 0.2 * k + 0.1 * row
			var lie := Transform3D(
				xf.basis * Basis(Vector3.RIGHT, PI * 0.5),
				xf * Vector3(x, 0.1 + 0.175 * row, rng.randf_range(-0.05, 0.05) - 0.4)
			)
			var tone := TIMBER * rng.randf_range(0.8, 1.3)
			KIT.prism(st, lie, Vector3.ZERO, 0.095, 0.095, 0.8, 7, tone, CLOTHS[0] * 1.1)
	KIT.prism(st, xf, Vector3(1.25, 0, 0.2), 0.26, 0.24, 0.42, 10, TIMBER, CLOTHS[0])
	KIT.beam(st, xf * Vector3(1.22, 0.4, 0.2), xf * Vector3(1.6, 0.86, 0.3), 0.04, TIMBER * 1.6)
	KIT.box(
		st,
		Transform3D(xf.basis * Basis(Vector3(0, 0, 1), -0.7), xf * Vector3(1.24, 0.46, 0.2)),
		Vector3.ZERO,
		Vector3(0.06, 0.16, 0.05),
		IRON * 1.8
	)


func _y_casks(xf: Transform3D) -> void:
	for c: Vector3 in [Vector3(0, 0.82, 0.0), Vector3(0.62, 0.7, 0.16)]:
		var foot := xf * Vector3(c.x, 0, c.z)
		var up := Transform3D(Basis(Vector3.UP, c.x * 4.0), foot)
		KIT.prism(st, up, Vector3.ZERO, 0.25, 0.31, c.y * 0.5, 12, TIMBER * 1.3, TIMBER)
		KIT.prism(
			st, up, Vector3(0, c.y * 0.5, 0), 0.31, 0.26, c.y * 0.5, 12, TIMBER * 1.4, IRON * 0.7
		)
		for h: float in [0.16, 0.8]:
			KIT.prism(st, up, Vector3(0, c.y * h, 0), 0.305, 0.31, 0.05, 12, IRON, IRON)
	KIT.prism(st, xf, Vector3(0.3, 0, 0.5), 0.13, 0.17, 0.26, 10, TIMBER * 1.5, IRON * 0.6)


## Someone the infirmary has no bed for, asleep under a blanket.
func _y_sleeper(xf: Transform3D) -> void:
	KIT.box(st, xf, Vector3(0, 0.06, 0), Vector3(0.9, 0.13, 2.0), STRAW * 0.85)
	var soft := _soft(xf)
	var cloth: Color = CLOTHS[rng.randi() % 4]
	soft.call(
		"_tube",
		[
			[Vector3(0.02, 0.16, -0.56), 0.25, 0.13],
			[Vector3(0.03, 0.18, -0.3), 0.29, 0.17],
			[Vector3(0.05, 0.17, 0.1), 0.25, 0.16],
			[Vector3(0.1, 0.2, 0.42), 0.24, 0.17],
			[Vector3(0.03, 0.15, 0.85), 0.2, 0.11],
			[Vector3(0.02, 0.13, 0.97), 0.05, 0.04]
		],
		cloth,
		{"fold": 0.07, "beat": 5.0}
	)
	soft.call("_limb", [Vector3(0, 0.2, -0.76), Vector3(0.01, 0.2, -0.7)], [0.1, 0.09], PEOPLE.SKIN)
	soft.call(
		"_limb",
		[Vector3(-0.02, 0.21, -0.82), Vector3(0, 0.23, -0.74)],
		[0.1, 0.1],
		PEOPLE.HAIR["grey" if rng.randf() < 0.5 else "brown"]
	)
	KIT.box(st, xf, Vector3(0, 0.13, -0.8), Vector3(0.5, 0.06, 0.32), LINEN * 0.8)


## A pilgrims' pack pony, head low, tied to a ring stone.
func _y_pony(xf: Transform3D) -> void:
	var soft := _soft(xf)
	var coat := Color(0.15, 0.1, 0.066)
	var dark := Color(0.035, 0.027, 0.024)
	(
		soft
		. call(
			"_tube",
			[
				[Vector3(0, 0.98, 0.72), 0.07, 0.1],
				[Vector3(0, 0.99, 0.62), 0.21, 0.23],
				[Vector3(0, 0.95, 0.32), 0.265, 0.27],
				[Vector3(0, 0.91, -0.05), 0.27, 0.28],
				[Vector3(0, 0.96, -0.42), 0.23, 0.265],
				[Vector3(0, 1.09, -0.62), 0.16, 0.24],
				[Vector3(0, 1.3, -0.8), 0.115, 0.19],
				[Vector3(0, 1.46, -0.94), 0.09, 0.13],
			],
			coat,
			{"sides": 14}
		)
	)
	soft.call(
		"_tube",
		[
			[Vector3(0, 1.56, -0.92), 0.05, 0.05],
			[Vector3(0, 1.5, -1.0), 0.1, 0.12],
			[Vector3(0, 1.38, -1.12), 0.09, 0.105],
			[Vector3(0, 1.21, -1.25), 0.064, 0.072],
			[Vector3(0, 1.14, -1.29), 0.062, 0.064],
			[Vector3(0, 1.1, -1.3), 0.02, 0.02]
		],
		coat * 1.1,
		{"sides": 12}
	)
	for s: float in [-1.0, 1.0]:
		soft.call(
			"_limb",
			[Vector3(s * 0.06, 1.58, -0.93), Vector3(s * 0.085, 1.7, -0.91)],
			[0.035, 0.012],
			coat,
			5
		)
		var fore := -0.42 - 0.05 * s
		soft.call(
			"_limb",
			[
				Vector3(s * 0.14, 0.86, -0.42),
				Vector3(s * 0.14, 0.44, fore),
				Vector3(s * 0.14, 0.09, fore)
			],
			[0.12, 0.07, 0.056],
			coat * 0.8
		)
		soft.call(
			"_limb",
			[
				Vector3(s * 0.14, 0.92, 0.5),
				Vector3(s * 0.15, 0.5, 0.62 + 0.05 * s),
				Vector3(s * 0.15, 0.09, 0.56 + 0.05 * s)
			],
			[0.17, 0.076, 0.056],
			coat * 0.8
		)
		for z: float in [fore, 0.56 + 0.05 * s]:
			soft.call(
				"_limb",
				[Vector3(s * 0.145, 0.09, z), Vector3(s * 0.145, 0.03, z - 0.02)],
				[0.07, 0.08],
				dark
			)
		# Wicker panniers either side, roped over a folded blanket.
		var basket := [
			[Vector3(s * 0.45, 0.72, 0.1), 0.14, 0.22],
			[Vector3(s * 0.47, 0.88, 0.1), 0.17, 0.28],
			[Vector3(s * 0.46, 1.1, 0.1), 0.18, 0.3]
		]
		soft.call("_tube", basket, STRAW * 0.75, {"flat": true, "fold": 0.03, "beat": 14.0})
		for k in range(3):
			var at := Vector3(s * 0.46, 1.13, -0.06 + 0.16 * k)
			soft.call(
				"_limb",
				[at, at + Vector3(0, 0.02, 0.05)],
				[0.095, 0.08],
				CLOTHS[(k + int(s) + 1) % 4]
			)
	var blanket := [
		[Vector3(0, 0.94, -0.2), 0.285, 0.295],
		[Vector3(0, 0.94, 0.1), 0.29, 0.297],
		[Vector3(0, 0.95, 0.4), 0.28, 0.292]
	]
	soft.call("_tube", blanket, Color(0.26, 0.055, 0.04), {"from": -1.75, "to": 1.75})
	soft.call(
		"_limb",
		[Vector3(0, 1.03, 0.72), Vector3(0, 0.8, 0.86), Vector3(0, 0.38, 0.84)],
		[0.05, 0.085, 0.05],
		dark
	)
	var mane := [  # heavy, over the crest and down the near side
		[Vector3(0.02, 1.2, -0.46), 0.03, 0.05],
		[Vector3(0.05, 1.3, -0.58), 0.09, 0.11],
		[Vector3(0.06, 1.45, -0.73), 0.085, 0.13],
		[Vector3(0.05, 1.58, -0.87), 0.07, 0.1],
		[Vector3(0.0, 1.6, -0.99), 0.05, 0.06]
	]
	soft.call("_tube", mane, dark, {"fold": 0.12, "beat": 7.0})
	KIT.beam(st, xf * Vector3(0, 1.18, -1.26), xf * Vector3(0.1, 0.12, -1.75), 0.02, STRAW)
	KIT.rubble(st, xf * Vector3(0.1, 0.08, -1.8), Vector3(0.24, 0.16, 0.22), STONE_DARK, rng)


## A wolfhound lying by the fire with its head up.
func _y_hound(xf: Transform3D) -> void:
	var soft := _soft(xf)
	var coat := Color(0.31, 0.21, 0.13)
	soft.call(
		"_tube",
		[
			[Vector3(0.06, 0.17, 0.5), 0.07, 0.08],
			[Vector3(0.05, 0.22, 0.4), 0.2, 0.2],
			[Vector3(0.0, 0.21, 0.12), 0.175, 0.185],
			[Vector3(0, 0.25, -0.18), 0.19, 0.225],
			[Vector3(0, 0.4, -0.34), 0.13, 0.16],
			[Vector3(0, 0.57, -0.42), 0.09, 0.1]
		],
		coat,
		{"fold": 0.05, "beat": 9.0, "sides": 14}
	)
	soft.call(
		"_limb",
		[Vector3(0, 0.65, -0.41), Vector3(0, 0.66, -0.54), Vector3(0, 0.6, -0.74)],
		[0.095, 0.09, 0.048],
		coat * 1.12
	)
	for s: float in [-1.0, 1.0]:
		soft.call(
			"_limb",
			[Vector3(s * 0.07, 0.72, -0.44), Vector3(s * 0.115, 0.62, -0.42)],
			[0.04, 0.026],
			coat * 0.6,
			5
		)
		soft.call(
			"_limb",
			[
				Vector3(s * 0.11, 0.16, -0.22),
				Vector3(s * 0.12, 0.05, -0.36),
				Vector3(s * 0.1, 0.04, -0.68)
			],
			[0.07, 0.045, 0.036],
			coat
		)
		soft.call(
			"_limb",
			[
				Vector3(s * 0.13, 0.17, 0.36),
				Vector3(s * 0.2, 0.12, 0.12),
				Vector3(s * 0.21, 0.04, 0.32)
			],
			[0.1, 0.06, 0.036],
			coat
		)
	soft.call(
		"_limb",
		[Vector3(0.06, 0.13, 0.52), Vector3(0.27, 0.06, 0.55), Vector3(0.36, 0.05, 0.28)],
		[0.045, 0.04, 0.028],
		coat
	)
