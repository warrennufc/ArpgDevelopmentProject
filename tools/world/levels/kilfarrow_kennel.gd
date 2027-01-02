extends RefCounted
## The open kennel down Kilfarrow's market street (World & Levels tool, not shipped): a
## shallow channel worn into the cobbles, its bed black with silt, edged with long kerb
## slabs of every length that have sunk, cracked and gone missing. Carts have crossed it
## till nothing is left of it there; a slab and a pair of planks bridge it before the
## burnt house and the physic bench. The water is the ground's own and comes and goes
## (dress_kilfarrow._gathers reads the same numbers). Laid flat: nothing to trip on.
##
## Reference: the kennels of Irish and English towns about 1500 (Kilkenny's Butter Slip,
## Shaftesbury's Gold Hill edge drains); concept pack
## 2026-12-21-act3-kilfarrow-abbey-town, 02. Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const SPLIT := preload("res://tools/world/levels/split_stone.gd")
## Close to the cobbles' own lightness, or the kerbs read as paint. Alpha: one dressed block.
const KERB := Color(0.165, 0.158, 0.152, 0.25)
const SILT := Color(0.035, 0.035, 0.042, 0.0)
const PLANK := Color(0.15, 0.13, 0.11, 0.0)
## Half the channel, kerb to kerb, metres.
const HALF := 0.34

var yard: Object
var rng: RandomNumberGenerator
var line := Curve2D.new()
var long := 0.0


func _init(town_yard: Object) -> void:
	yard = town_yard
	rng = town_yard.rng


## 1 inside the stretches [[from, to], ...] of a run (metres), 0 outside, soft at the ends.
static func within(at: float, stretches: Array) -> float:
	var out := 0.0
	for q: Array in stretches:
		out = maxf(out, minf(smoothstep(-0.5, 0.5, at - q[0]), smoothstep(-0.5, 0.5, q[1] - at)))
	return out


func build(town: Dictionary) -> void:
	var here := Vector2(yard.xf.origin.x, -yard.xf.origin.z)
	for p: Array in town["gutter"]:
		line.add_point(Vector2(p[0] - here.x, here.y - p[1]))
	for i in range(1, line.point_count - 1):
		var lean := (line.get_point_position(i + 1) - line.get_point_position(i - 1)) * 0.17
		line.set_point_in(i, -lean)
		line.set_point_out(i, lean)
	long = line.get_baked_length()
	var gone: Array = town["gutter_gone"]
	_bed(gone, town["gutter_water"])
	for side: float in [-1.0, 1.0]:
		_kerb(side, gone)
	for q: Array in town["gutter_bridges"]:
		if q[1] == "slab":
			_slab_bridge(float(q[0]))
		else:
			_planks(float(q[0]))
	_drain()


## The run at `at` metres: its place, and the way along it.
func _spot(at: float) -> Array:
	var c := line.sample_baked(clampf(at, 0.0, long))
	var from := line.sample_baked(clampf(at - 0.15, 0.0, long))
	return [c, (line.sample_baked(clampf(at + 0.15, 0.0, long)) - from).normalized()]


## A frame lying on the ground at `at` metres, `off` across: x along the run, y up.
func _lying(at: float, off: float, turn: float, tip: float, lift: float) -> Transform3D:
	var spot := _spot(at)
	var along: Vector2 = spot[1]
	var c: Vector2 = spot[0] + Vector2(-along.y, along.x) * off
	var ahead := c + along * 0.3
	var fall: float = yard.ground(ahead.x, ahead.y) - yard.ground(c.x, c.y)
	var turned := Basis(Vector3.UP, -along.angle() + turn) * Basis(Vector3.BACK, atan2(fall, 0.3))
	return Transform3D(turned * Basis(Vector3.RIGHT, tip), yard.on_ground(c.x, c.y, lift))


## The silt: a dark ragged ribbon that narrows where carts have filled the channel and
## lies open where the ground's own water stands in it.
func _bed(gone: Array, water: Array) -> void:
	const STEP := 0.22
	var at := 0.0
	var last := []
	while at < long:
		var there := (1.0 - within(at, gone)) * (1.0 - within(at, water))
		var row := []
		if there > 0.12:
			var spot := _spot(at)
			var side := Vector2(-spot[1].y, spot[1].x)
			for s: float in [-1.0, 1.0]:
				var wide := HALF * there * rng.randf_range(0.62, 1.12)
				var p: Vector2 = spot[0] + side * s * wide
				row.append(yard.on_ground(p.x, p.y, 0.014))
			var mid: Vector2 = spot[0] + side * rng.randf_range(-0.05, 0.05)
			row.insert(1, yard.on_ground(mid.x, mid.y, 0.01))
			if last:
				for k in range(2):
					var tone: Color = yard.vary(SILT, 0.35)
					KIT.quad(yard.st, last[k], last[k + 1], row[k + 1], row[k], tone, Vector3.UP)
			if rng.randf() < 0.4:  # a cobble still shows through it
				var t := _lying(at, rng.randf_range(-0.16, 0.16), rng.randf() * 3.0, 0.0, 0.0)
				var size := Vector3(rng.randf_range(0.1, 0.19), 0.07, rng.randf_range(0.08, 0.13))
				yard.call("_sett", t, size, yard.vary(yard.dim(KERB, 0.6), 0.3))
		last = row
		at += STEP


## One side's kerb: long slabs, some cracked across, some sunk, tipped or gone.
func _kerb(side: float, gone: Array) -> void:
	var at := rng.randf_range(0.0, 0.5)
	while at < long - 0.4:
		var size := rng.randf_range(0.55, 1.5)
		if rng.randf() < 0.2:
			size = rng.randf_range(0.28, 0.5)
		size = minf(size, long - at - 0.1)
		var mid := at + size * 0.5
		at += size + rng.randf_range(0.02, 0.06)
		if rng.randf() < 0.55 * within(mid, gone) + 0.45 * floorf(within(mid, gone) + 0.4):
			continue
		if rng.randf() < 0.09:  # taken for somebody's doorstep
			at += rng.randf_range(0.0, 0.7)
			continue
		var wide := rng.randf_range(0.11, 0.185)
		if rng.randf() < 0.28 and size > 0.8:  # cracked by a wheel, one half sunk
			var cut := size * rng.randf_range(0.35, 0.65)
			_slab(mid - (size - cut) * 0.5, side, Vector2(cut, wide), 0.0)
			_slab(mid + cut * 0.5, side, Vector2(size - cut, wide), -0.022)
		else:
			_slab(mid, side, Vector2(size, wide), 0.0 if rng.randf() < 0.75 else -0.02)


func _slab(at: float, side: float, size: Vector2, sink: float) -> void:
	var off := side * (HALF + size.y * 0.7 + rng.randf_range(-0.045, 0.06))
	var tip := side * rng.randf_range(0.0, 0.11)
	var t := _lying(at, off, rng.randf_range(-0.06, 0.06), tip, sink - 0.035)
	var half := Vector3(size.x * 0.5 - 0.012, 0.07, size.y)
	_stone(t, half, yard.vary(KERB, 0.2))


func _stone(t: Transform3D, half: Vector3, tone: Color) -> void:
	var planes := SPLIT.weathered(SPLIT.block(half, rng, 0.07, 3, 0.3), 0.03, rng)
	var skin := func(_p: Vector3, n: Vector3, _i: int) -> Color:
		return yard.dim(tone, lerpf(0.5, 1.0, smoothstep(0.1, 0.9, n.y)))
	SPLIT.draw(yard.st, t, planes, skin)


## One great slab across, worn hollow by the feet of a house that is not there any more.
func _slab_bridge(at: float) -> void:
	var t := _lying(at, 0.0, rng.randf_range(-0.12, 0.12), 0.0, 0.0)
	_stone(t, Vector3(0.37, 0.055, 0.68), yard.dim(KERB, 0.98))
	_stone(
		t * Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.53, -0.006, 0.05)),
		Vector3(0.17, 0.05, 0.56),
		KERB
	)


func _planks(at: float) -> void:
	var t := _lying(at, 0.0, 0.1, 0.0, 0.035)
	for k in range(3):
		var turn := Basis(Vector3.UP, rng.randf_range(-0.05, 0.05))
		var board := t * Transform3D(turn, Vector3(-0.27 + k * 0.27, 0, rng.randf_range(-0.1, 0.1)))
		var size := Vector3(rng.randf_range(0.2, 0.25), 0.05, rng.randf_range(1.35, 1.6))
		yard.box(board, Vector3.ZERO, size, yard.vary(PLANK, 0.2))


## Where it leaves: a barred mouth under two stones in the foot of the wall.
func _drain() -> void:
	var mouth := line.sample_baked(long)
	var t := Transform3D(Basis(), yard.on_ground(mouth.x, mouth.y, 0.0))
	yard.box(t, Vector3(0, 0.18, -0.12), Vector3(0.62, 0.42, 0.1), yard.NIGHT)
	for x: float in [-0.44, 0.44]:
		yard.box(t, Vector3(x, 0.2, 0), Vector3(0.3, 0.5, 0.34), yard.vary(yard.DRESSED, 0.15))
	yard.box(t, Vector3(0, 0.5, 0), Vector3(1.3, 0.24, 0.36), yard.vary(yard.DRESSED, 0.1))
	for k in range(4):
		yard.box(t, Vector3(-0.21 + k * 0.14, 0.2, 0.05), Vector3(0.035, 0.42, 0.035), yard.IRON)
