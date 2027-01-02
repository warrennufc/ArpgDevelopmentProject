class_name EachUisceBody
extends RefCounted
## PLACEHOLDER blockout of the each-uisce: a gaunt black horse with a kelp
## mane and tail and an anchor-chain bridle. Art replaces it.

const HIDE := Color(0.3, 0.37, 0.39)
const HIDE_PALE := Color(0.38, 0.46, 0.46)
const HOOF := Color(0.5, 0.52, 0.47)
const KELP: Array[Color] = [
	Color(0.29, 0.32, 0.17), Color(0.24, 0.29, 0.16), Color(0.36, 0.37, 0.21)
]
const IRON := Color(0.5, 0.52, 0.54, 0.0)
const EYE := Color(0.713, 1.0, 0.227)

var _cast := SkinnedBlockout.new()
var _horse: EachUisce


func build(horse: EachUisce, flesh: Material) -> void:
	_horse = horse
	_build_trunk()
	_build_neck()
	_build_head()
	for leg in 4:
		if leg < 2:
			_build_foreleg(leg)
		else:
			_build_hindleg(leg)
	_build_mane()
	_build_tail()
	_build_chain()
	horse.dress(_cast.build(flesh))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = EYE
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var eyes := SkinnedBlockout.new()
	for side: float in [-1.0, 1.0]:
		eyes.add_ball(
			Vector3(side * 0.088, 1.93, -1.235), Vector3(0.022, 0.03, 0.038), horse.head, EYE
		)
	horse.eyes = horse.dress(eyes.build(glow), true)


func _build_trunk() -> void:
	# z, y, half width, half depth, share of the chest bone (0 = pelvis).
	var rings := [
		[0.93, 1.38, 0.07, 0.09, 0.0],
		[0.86, 1.36, 0.17, 0.19, 0.0],
		[0.7, 1.34, 0.245, 0.27, 0.0],
		[0.48, 1.34, 0.255, 0.28, 0.1],
		[0.24, 1.33, 0.22, 0.25, 0.35],
		[0.0, 1.29, 0.25, 0.3, 0.6],
		[-0.24, 1.27, 0.26, 0.34, 0.85],
		[-0.46, 1.28, 0.24, 0.35, 1.0],
		[-0.62, 1.28, 0.21, 0.29, 1.0],
		[-0.76, 1.27, 0.16, 0.2, 1.0],
		[-0.83, 1.26, 0.07, 0.09, 1.0],
	]
	var centres := PackedVector3Array()
	var sizes := PackedVector2Array()
	var bones := PackedInt32Array()
	var blends := PackedFloat32Array()
	var colors := PackedColorArray()
	for ring: Array in rings:
		centres.append(Vector3(0.0, ring[1], ring[0]))
		sizes.append(Vector2(ring[2], ring[3]))
		bones.append_array([_horse.pelvis, _horse.chest])
		blends.append(ring[4])
		colors.append(HIDE)
	_cast.add_tube(centres, sizes, Vector3.RIGHT, bones, blends, colors)
	# Starved: hip points and a ridge of spine stand out.
	for side: float in [-1.0, 1.0]:
		_cast.add_ball(
			Vector3(side * 0.165, 1.52, 0.44), Vector3(0.075, 0.06, 0.1), _horse.pelvis, HIDE
		)
	for i in 7:
		var at := Vector3(0.0, 1.6 - 0.02 * absf(i - 3.0) + 0.012 * (i % 2), 0.6 - 0.16 * i)
		var bone := _horse.pelvis if i < 3 else _horse.chest
		_cast.add_ball(at, Vector3(0.03, 0.035, 0.05), bone, HIDE_PALE)


func _build_neck() -> void:
	var at := _horse
	(
		_cast
		. add_tube(
			PackedVector3Array(
				[
					Vector3(0.0, 1.22, -0.42),
					Vector3(0.0, 1.38, -0.6),
					Vector3(0.0, 1.55, -0.75),
					EachUisce.NECK_MID,
					Vector3(0.0, 1.88, -1.02),
					EachUisce.POLL,
					EachUisce.POLL + Vector3(0.0, 0.04, -0.05),
				]
			),
			PackedVector2Array(
				[
					Vector2(0.14, 0.24),
					Vector2(0.135, 0.25),
					Vector2(0.105, 0.205),
					Vector2(0.088, 0.165),
					Vector2(0.078, 0.135),
					Vector2(0.075, 0.105),
					Vector2(0.05, 0.05),
				]
			),
			Vector3.RIGHT,
			PackedInt32Array(
				[
					at.chest,
					at.neck,
					at.chest,
					at.neck,
					at.chest,
					at.neck,
					at.neck,
					at.neck_top,
					at.neck_top,
					at.head,
					at.neck_top,
					at.head,
					at.neck_top,
					at.head
				]
			),
			PackedFloat32Array([0.0, 0.35, 0.85, 0.5, 0.0, 0.6, 1.0]),
			PackedColorArray([HIDE, HIDE, HIDE, HIDE, HIDE, HIDE, HIDE])
		)
	)


func _build_head() -> void:
	var along := EachUisce.MUZZLE - EachUisce.POLL
	var under := Vector3(0.0, -0.66, 0.75)
	var centres := PackedVector3Array()
	var stops: Array[float] = [-0.08, 0.06, 0.25, 0.45, 0.68, 0.88, 1.0, 1.05]
	for stop in stops:
		centres.append(EachUisce.POLL + along * stop)
	var sizes := PackedVector2Array(
		[
			Vector2(0.05, 0.05),
			Vector2(0.088, 0.115),
			Vector2(0.095, 0.145),
			Vector2(0.078, 0.115),
			Vector2(0.056, 0.078),
			Vector2(0.06, 0.072),
			Vector2(0.05, 0.058),
			Vector2(0.025, 0.03),
		]
	)
	_cast.add_rod(centres, sizes, Vector3.RIGHT, _horse.head, HIDE)
	var chin := PackedVector3Array()
	for stop: float in [0.3, 0.6, 0.86, 0.96]:
		chin.append(EachUisce.POLL + along * stop + under * (0.115 - 0.045 * stop))
	_cast.add_rod(
		chin,
		PackedVector2Array(
			[Vector2(0.06, 0.05), Vector2(0.042, 0.035), Vector2(0.04, 0.03), Vector2(0.02, 0.015)]
		),
		Vector3.RIGHT,
		_horse.jaw,
		HIDE_PALE
	)
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * EachUisce.EAR.x, EachUisce.EAR.y, EachUisce.EAR.z)
		_cast.add_rod(
			PackedVector3Array(
				[
					root,
					root + Vector3(side * 0.02, 0.09, 0.0),
					root + Vector3(side * 0.015, 0.2, 0.05)
				]
			),
			PackedVector2Array(
				[Vector2(0.03, 0.025), Vector2(0.036, 0.022), Vector2(0.004, 0.004)]
			),
			Vector3.RIGHT,
			_horse.ears + int(side > 0.0),
			HIDE
		)
	# The bridle: anchor chain round the muzzle, up the cheeks and over the poll.
	_ring_of_links(EachUisce.POLL + along * 0.72, along, 0.075, 0.095, 9)
	_ring_of_links(EachUisce.POLL + along * 0.1 + Vector3.UP * 0.01, along, 0.105, 0.14, 11)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var at := EachUisce.POLL + along * (0.2 + 0.14 * i) + Vector3(side * 0.1, 0.0, 0.0)
			at.x -= side * 0.012 * i
			_link(aim_link(at, along, i), _horse.head, 0.1)


func _build_foreleg(leg: int) -> void:
	var spec := _horse.data.legs[leg]
	_build_limb(
		leg,
		# Bone, place along it, half width, half depth.
		[
			[0, -0.16, 0.03, 0.05],
			[0, -0.11, 0.07, 0.11],
			[0, 0.04, 0.1, 0.155],
			[0, spec.upper * 0.7, 0.09, 0.15],
			[1, 0.02, 0.082, 0.12],
			[1, spec.middle * 0.35, 0.068, 0.085],
			[1, spec.middle * 0.8, 0.046, 0.052],
			[2, 0.0, 0.056, 0.062],
			[2, spec.lower * 0.3, 0.038, 0.045],
			[2, spec.lower * 0.8, 0.036, 0.043],
			[3, 0.0, 0.048, 0.055],
			[3, spec.tip * 0.4, 0.04, 0.045],
		]
	)


func _build_hindleg(leg: int) -> void:
	var spec := _horse.data.legs[leg]
	_build_limb(
		leg,
		[
			[0, -0.2, 0.04, 0.07],
			[0, -0.1, 0.09, 0.16],
			[0, 0.08, 0.12, 0.2],
			[0, spec.upper * 0.65, 0.11, 0.18],
			[1, 0.0, 0.092, 0.13],
			[1, spec.middle * 0.35, 0.072, 0.095],
			[1, spec.middle * 0.8, 0.044, 0.055],
			[2, 0.0, 0.052, 0.072],
			[2, spec.lower * 0.25, 0.041, 0.055],
			[2, spec.lower * 0.8, 0.037, 0.045],
			[3, 0.0, 0.049, 0.056],
			[3, spec.tip * 0.4, 0.041, 0.046],
		]
	)


func _build_limb(leg: int, rings: Array) -> void:
	var spec := _horse.data.legs[leg]
	var first := _horse.leg_bone(leg)
	var centres := PackedVector3Array()
	var sizes := PackedVector2Array()
	var bones := PackedInt32Array()
	var blends := PackedFloat32Array()
	var colors := PackedColorArray()
	var lengths: Array[float] = [spec.upper, spec.middle, spec.lower, spec.tip]
	for ring: Array in rings:
		var k: int = ring[0]
		var place := _horse.skeleton.get_bone_rest(first + k)
		centres.append(place * Vector3(0.0, ring[1], 0.0))
		sizes.append(Vector2(ring[2], ring[3]))
		var share: float = ring[1] / lengths[k]
		# Rings on a joint follow both bones; near one, mostly their own.
		var above := k > 0 and share < 0.1
		bones.append_array([first + maxi(k - 1, 0) if above else first + k, first + k])
		blends.append(0.5 if above else 0.0)
		colors.append(HIDE if k < 2 else HIDE.lerp(HIDE_PALE, 0.5))
	_cast.add_tube(centres, sizes, Vector3.RIGHT, bones, blends, colors)
	# A flat-soled hoof under the pastern, wider at the ground.
	var pastern := _horse.skeleton.get_bone_rest(first + 3)
	var sole := pastern * Vector3(0.0, spec.tip, 0.0)
	var toe := Vector3(0.0, 0.0, -0.02)
	(
		_cast
		. add_rod(
			PackedVector3Array(
				[
					sole + Vector3(0.0, 0.1, 0.03) + toe,
					sole + Vector3(0.0, 0.085, 0.022) + toe,
					sole + Vector3(0.0, 0.0, 0.0) + toe,
				]
			),
			PackedVector2Array([Vector2(0.036, 0.04), Vector2(0.05, 0.055), Vector2(0.066, 0.078)]),
			Vector3.RIGHT,
			first + 3,
			HOOF
		)
	)
	# Feathering of weed over the heel.
	for i in 3:
		var side := (i - 1) * 0.045
		_ribbon(
			[
				pastern.origin + Vector3(side * 0.6, 0.03, 0.035),
				pastern.origin.lerp(sole, 0.5) + Vector3(side, 0.0, 0.06),
				sole + Vector3(side * 1.3, 0.035, 0.075)
			],
			0.028,
			PackedInt32Array([first + 2, first + 3, first + 3]),
			KELP[2]
		)


func _build_mane() -> void:
	for i in 15:
		var t := i / 14.0
		var root := Vector3(0.0, 1.62, -0.42).lerp(EachUisce.POLL + Vector3(0.0, 0.1, 0.0), t)
		root += Vector3(0.0, 0.07 * sin(PI * t), 0.07 * sin(PI * t))
		var side := 1.0 if i % 3 != 0 else -1.0
		var long := 0.34 + 0.13 * fposmod(i * 0.618, 1.0)
		var bone := _horse.neck if t < 0.5 else _horse.neck_top
		if t < 0.12:
			bone = _horse.chest
		# The loose ends swing with the lock they belong to.
		var lock := _horse.mane + mini(i * EachUisce.MANE_LOCKS / 15, EachUisce.MANE_LOCKS - 1)
		_ribbon(
			[
				root,
				root + Vector3(side * 0.09, -0.02, 0.03),
				root + Vector3(side * 0.13, -long * 0.6, 0.05),
				root + Vector3(side * (0.13 + 0.03 * (i % 2)), -long, 0.09)
			],
			0.034,
			PackedInt32Array([bone, bone, lock, lock]),
			KELP[i % 3]
		)
	for i in 3:
		var root := EachUisce.POLL + Vector3((i - 1) * 0.035, 0.1, -0.03)
		_ribbon(
			[root, root + Vector3(0.0, -0.01, -0.1), root + Vector3((i - 1) * 0.02, -0.17, -0.21)],
			0.026,
			PackedInt32Array([_horse.head, _horse.head, _horse.head]),
			KELP[i]
		)


func _build_tail() -> void:
	var t := _horse.tail
	for i in 9:
		var side := (i - 4) * 0.024
		var deep := 0.03 * (i % 3) - 0.02
		var long := 0.98 - 0.1 * absf(i - 4.0) * 0.5 - 0.05 * (i % 2)
		var root := EachUisce.DOCK + Vector3(side * 0.6, 0.0, 0.05 + deep)
		_ribbon(
			[
				root,
				root + Vector3(side * 0.6, -0.16, 0.03),
				root + Vector3(side * 1.2, -0.42 * long, 0.03),
				root + Vector3(side * 1.4, -0.72 * long, 0.02),
				root + Vector3(side * 0.8, -long, 0.0)
			],
			0.04,
			PackedInt32Array([t, t, t + 1, t + 2, t + 2]),
			KELP[i % 3]
		)


## The trailing length of chain ends in a broken anchor fluke: the hook.
func _build_chain() -> void:
	for i in EachUisce.CHAIN_LINKS:
		var rest := _horse.skeleton.get_bone_rest(_horse.chain + i)
		var place := rest * Transform3D(Basis(Vector3.UP, PI * 0.5 * i), Vector3(0.0, 0.065, 0.0))
		_link(place, _horse.chain + i, 0.17)
	var bone := _horse.chain + EachUisce.CHAIN_LINKS - 1
	var end := _horse.skeleton.get_bone_rest(bone)
	var hook := PackedVector3Array()
	var sizes := PackedVector2Array()
	for i in 9:
		var a := lerpf(-0.6, 3.4, i / 8.0)
		hook.append(end * Vector3(0.13 - cos(a) * 0.13, 0.13 + sin(a) * 0.12, 0.0))
		var thick := 0.034 if i < 6 else 0.05 - 0.02 * (i - 6)
		sizes.append(Vector2(thick, thick))
	_cast.add_rod(hook, sizes, Vector3.BACK, bone, IRON)


static func aim_link(at: Vector3, along: Vector3, turn: int) -> Transform3D:
	var place := ProceduralCreature.aim(at, at + along, Vector3(0.2, 1.0, 0.3))
	return place * Transform3D(Basis(Vector3.UP, PI * 0.5 * (turn % 2)), Vector3.ZERO)


func _ring_of_links(centre: Vector3, along: Vector3, wide: float, deep: float, count: int) -> void:
	var up := Vector3.RIGHT.cross(along.normalized())
	for i in count:
		var a := TAU * i / count
		var at := centre + Vector3.RIGHT * (cos(a) * wide) + up * (sin(a) * deep)
		var tangent := Vector3.RIGHT * (-sin(a) * wide) + up * (cos(a) * deep)
		_link(aim_link(at, tangent, i), _horse.head, 0.075)


## One stud-less chain link, long axis along the place's +Y.
func _link(place: Transform3D, bone: int, long: float) -> void:
	var centres := PackedVector3Array()
	var sizes := PackedVector2Array()
	for i in 9:
		var a := TAU * i / 8.0
		centres.append(place * Vector3(cos(a) * long * 0.3, sin(a) * long * 0.45, 0.0))
		sizes.append(Vector2(long, long) * 0.115)
	_cast.add_rod(centres, sizes, place.basis.z, bone, IRON)


## A flat strand of kelp through points.
func _ribbon(points: Array, wide: float, bones: PackedInt32Array, color: Color) -> void:
	var centres := PackedVector3Array()
	var sizes := PackedVector2Array()
	var pairs := PackedInt32Array()
	var blends := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in points.size():
		centres.append(points[i])
		var end := i == points.size() - 1
		sizes.append(Vector2(0.007, wide * (0.25 if end else 1.0)))
		pairs.append_array([bones[maxi(i - 1, 0)], bones[i]])
		blends.append(0.7)
		colors.append(color)
	_cast.add_tube(centres, sizes, Vector3.RIGHT, pairs, blends, colors)
