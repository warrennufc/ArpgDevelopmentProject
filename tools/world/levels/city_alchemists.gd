extends RefCounted
## The Solasi alchemists' hall and the head of their yard (World & Levels tool, not shipped;
## called by rathsolas_field.gd): the first place where the player learns what the Solasi
## do. They blow glass and distil, and the night the star broke their works broke with it.
##
## References: the forest-glass furnace at Glasshouse near Shinrone in Offaly (a low vault
## of fireclay, its pots set inside, one stoke-hole), the copper alembics on brick hearths
## in the medieval distilling books (onion head, long neck, cooling cask), the hooded assay
## furnaces and pot rows of Biringuccio's yards, and stepped gables with a big round working
## door as on Irish tower-house halls. Original work; the sun with a lens in it is ours.
##
## Three groups, all off the floor of the fight: the burst glass furnace with its pots,
## cullet and sand (west), the two stills (north-east), and the lean-to with its benches
## against the hall's east side. Plan offsets (dx east, dy north) are metres from the
## middle of the hall's front, which lies in the plane z = 0.
##
## Colour alpha 0 is a bare face in city_stone.gdshader, 0.21 a dressed stone, 0.5 render
## over stone, 1 rubble, 0.12 slates.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const FACADE := preload("res://tools/world/levels/city_facade.gd")
const ROOMS := preload("res://tools/world/levels/city_rooms.gd")

const RENDER := Color(0.55, 0.45, 0.4, 0.5)
const STONE := Color(0.4, 0.38, 0.35, 1.0)
const STONE_DARK := Color(0.27, 0.25, 0.23, 1.0)
const DRESSED := Color(0.5, 0.47, 0.42, 0.21)
const PALE := Color(0.62, 0.58, 0.5, 0.21)
const SLATE := Color(0.14, 0.145, 0.165, 0.12)
const IRON := Color(0.1, 0.095, 0.095, 0.0)
const TIMBER := Color(0.24, 0.17, 0.11, 0.0)
const BOARD := Color(0.4, 0.32, 0.23, 0.0)
const CHAR := Color(0.06, 0.05, 0.045, 0.0)
const SPLIT := Color(0.5, 0.38, 0.24, 0.0)
const COPPER := Color(0.5, 0.22, 0.11, 0.0)
const SHINE := Color(1.0, 0.74, 0.5, 0.0)
const TARNISH := Color(0.23, 0.4, 0.34, 0.0)
const ASH := Color(0.2, 0.185, 0.18, 0.0)
const SOOT := Color(0.045, 0.04, 0.04, 0.0)
const BRICK := Color(0.42, 0.25, 0.18, 0.0)
const FIRECLAY := Color(0.56, 0.44, 0.35, 0.0)
const GILT := Color(0.58, 0.45, 0.2, 0.0)
const SAND := Color(0.72, 0.6, 0.42, 0.0)
const PAPER := Color(0.8, 0.74, 0.6, 0.0)
const DARK := Color(0.014, 0.013, 0.015, 0.0)
const COAL := Color(1.0, 0.4, 0.1, 0.0)
## Blown forest glass is dull and opaque at this distance.
const BLOWN: Array[Color] = [
	Color(0.24, 0.35, 0.28, 0.0),
	Color(0.3, 0.38, 0.38, 0.0),
	Color(0.36, 0.28, 0.16, 0.0),
	Color(0.19, 0.27, 0.25, 0.0)
]
## Star-glass colours (star_glass.gdshader): red is its light, alpha below 1 its frost.
const SPILT := Color(0.17, 0.19, 0.185, 0.0)
const LIP := Color(0.115, 0.12, 0.12, 0.0)
const GLINT := Color(0.97, 0.0, 0.0, 1.0)
const SHARD := Color(0.4, 0.0, 0.0, 0.86)

## Half the front, its eaves, and how far back the hall runs, in metres.
const HALF := 7.5
const EAVES := 7.2
const DEEP := 9.0
const RIDGE := 10.3
const DOOR := [-1.4, 1.4, 0.0, 3.5, true]
const LOW_WINDOWS := [[-6.35, -5.15, 1.0, 3.3, true], [-3.95, -2.75, 1.0, 3.3, true]]
## The furnace against the front: its middle, how far it stands out, half its width.
const HEARTH_X := 4.7
const HEARTH_OUT := 1.5
const HEARTH_HALF := 1.5
const HERE := Transform3D.IDENTITY
## What burns here and shines on the yard: where, and how strongly.
const FIRES := [
	[Vector3(0, 1.5, -0.2), 1.5],
	[Vector3(4.7, 1.3, 1.2), 0.5],
	[Vector3(-5.75, 2.1, -0.2), 0.4],
	[Vector3(-3.35, 2.1, -0.2), 0.4]
]
## Which way the camera stands: metal is painted brightest there.
const TO_EYE := Vector3(0.5, 0.66, 0.56)

var lm: RefCounted
## Everything but the front itself: it is handed on with the fire's light on it.
var st := SurfaceTool.new()
var rng: RandomNumberGenerator


func _init(landmark: RefCounted) -> void:
	lm = landmark
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	rng = landmark.get("rng")


static func hall(landmark: RefCounted) -> void:
	var works: RefCounted = new(landmark)
	works.call("build")


func build() -> void:
	_shell()
	_apron()
	_door()
	_windows()
	_sun_panel()
	_roof()
	_furnace()
	_lean_to()
	_irons()
	_glass_furnace()
	_pot_row()
	_bins()
	_flask_table()
	_stills()
	_wood_stack()
	_barrow()
	_on_the_floor()
	_hand_on()


## Gives all of it to the surface that fire shines on (FIRELIT in city_stone.gdshaderinc),
## each corner with the light that reaches it from the door, the windows and the furnace.
func _hand_on() -> void:
	var lit: SurfaceTool = lm.call("_lit")
	var all := st.commit_to_arrays()
	var spots: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var facing: PackedVector3Array = all[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = all[Mesh.ARRAY_COLOR]
	var mirrored: PackedVector2Array = all[Mesh.ARRAY_TEX_UV]
	for i in range(spots.size()):
		lit.set_uv(Vector2(maxf(firelight(spots[i], facing[i]), mirrored[i].x), 0.0))
		lit.set_normal(facing[i])
		lit.set_color(cols[i])
		lit.add_vertex(spots[i])


## How strongly metal mirrors the fires toward the camera, from a hammered face.
static func mirror(col: Color, n: Vector3, hammer: float) -> Vector2:
	if col != COPPER:
		return Vector2.ZERO
	var high := pow(maxf(n.dot(TO_EYE), 0.0), 11.0) * (0.7 + 0.3 * hammer)
	var rim := pow(maxf(n.dot(Vector3(-0.72, 0.1, 0.69)), 0.0), 7.0) * 0.5
	return Vector2(maxf(high, rim) * 0.52, 0.0)


static func firelight(p: Vector3, n: Vector3) -> float:
	var sum := 0.0
	for f: Array in FIRES:
		var way: Vector3 = f[0] - p
		var far := maxf(way.length(), 1.1)
		sum += float(f[1]) * maxf(n.dot(way / far) + 0.12, 0.0) / (far * far)
	# Stone that frames an opening is lit by what comes out past it, as the wall is.
	if p.z > -0.05 and p.z < 0.6 and n.z > -0.5:
		for cut: Array in [DOOR] + LOW_WINDOWS:
			var off := Vector2(maxf(cut[0] - p.x, p.x - cut[1]), maxf(cut[2] - p.y, p.y - cut[3]))
			sum = maxf(sum, 0.5 * pow(clampf(1.0 - maxf(off.x, off.y) / 0.9, 0.0, 1.0), 2.0))
	return minf(sqrt(sum), 0.72)


## A place on the ground at a plan offset, turned by yaw.
func at(dx: float, dy: float, yaw := 0.0, up := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), lm.call("gp", dx, dy, up))


func _box(o: Transform3D, c: Vector3, s: Vector3, col: Color) -> void:
	KIT.box(st, o, c, s, col)


## The same colour a little darker or lighter, so no two boards or bricks match.
func _vary(col: Color, by := 0.18) -> Color:
	var k := rng.randf_range(1.0 - by, 1.0 + by)
	return Color(col.r * k, col.g * k, col.b * k, col.a)


## Painted light on a round body: dark where it turns to the ground; copper also takes a
## shine toward the camera and green tarnish where rain lies.
static func paint(col: Color, n: Vector3, hammer: float) -> Color:
	var k := lerpf(0.5, 1.08, smoothstep(-0.7, 0.6, n.y)) * (0.84 + 0.32 * hammer)
	var out := Color(col.r * k, col.g * k, col.b * k, col.a)
	if col != COPPER:
		return out
	var toward := maxf(n.dot(TO_EYE), 0.0)
	# Metal is dark where it mirrors the ground and bright in one hard patch.
	out = out * lerpf(0.55, 1.1, smoothstep(0.25, 0.85, toward))
	var green := smoothstep(0.6, 0.98, n.y) * (0.3 + 0.7 * hammer)
	out = out.lerp(TARNISH, green * 0.85)
	var shine := pow(toward, 14.0) * (0.5 + 0.5 * hammer) * (1.0 - green)
	out = out.lerp(SHINE, shine)
	out.a = col.a
	return out


## A lathe-turned body round the local Y of `o`, [radius, height] from foot to lip. A
## profile may turn in over its lip and go down inside. Smooth but at hard corners.
func turned(o: Transform3D, prof: Array, col: Color, sides := 10, tool: SurfaceTool = null) -> void:
	tool = st if tool == null else tool
	prof = _rounded(prof) if col == COPPER and prof.size() > 4 else prof
	var slant: Array[Vector2] = []
	for k in range(prof.size() - 1):
		var run := Vector2(prof[k + 1][1] - prof[k][1], prof[k][0] - prof[k + 1][0])
		slant.append(run.normalized())
	for k in range(prof.size() - 1):
		var ends: Array[Vector2] = []
		for j: int in [k - 1, k + 1]:
			var other := slant[clampi(j, 0, slant.size() - 1)]
			var soft := other.dot(slant[k]) > 0.6
			ends.append((slant[k] + other).normalized() if soft else slant[k])
		for i in range(sides):
			var hammer := rng.randf()
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var a: float = TAU * (i + q[0]) / sides
				var d := Vector3(cos(a), 0.0, sin(a))
				var p: Array = prof[k + q[1]]
				var n := o.basis * (d * ends[q[1]].x + Vector3.UP * ends[q[1]].y)
				n = n.normalized()
				tool.set_normal(n)
				tool.set_color(paint(col, n, hammer) if tool == st else col)
				tool.set_uv(mirror(col, n, hammer))
				tool.add_vertex(o * (d * float(p[0]) + Vector3.UP * float(p[1])))
	tool.set_uv(Vector2.ZERO)


## The same profile with a point more between any two, on the curve through them: copper
## bellies show no corners and have small enough faces to look hammered.
static func _rounded(prof: Array) -> Array:
	var p: Array[Vector2] = []
	for q: Array in prof:
		p.append(Vector2(q[0], q[1]))
	var out: Array = [prof[0]]
	for k in range(p.size() - 1):
		var a := p[maxi(k - 1, 0)]
		var b := p[mini(k + 2, p.size() - 1)]
		var mid := p[k].cubic_interpolate(p[k + 1], a, b, 0.5)
		out.append([mid.x, mid.y])
		out.append(prof[k + 1])
	return out


## A round bar or pipe through `pts`, its radius going from r0 to r1.
func bar(pts: Array[Vector3], r0: float, r1: float, sides: int, col: Color) -> void:
	var side := Vector3.ZERO
	var last := pts.size() - 1
	var rings: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	for i in range(pts.size()):
		var along := (pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for k in range(sides + 1):
			var o := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			ring.append(pts[i] + o * lerpf(r0, r1, float(i) / last))
			out.append(o)
		rings.append(ring)
		outs.append(out)
	for i in range(last):
		for k in range(sides):
			var hammer := rng.randf()
			var v := [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
			var n := [outs[i][k], outs[i][k + 1], outs[i + 1][k + 1], outs[i + 1][k]]
			var turn := ((v[1] - v[0]) as Vector3).cross(v[2] - v[0]).dot(n[0] + n[2]) > 0.0
			for j: int in [0, 2, 1, 0, 3, 2] if turn else [0, 1, 2, 0, 2, 3]:
				st.set_normal(n[j])
				st.set_color(paint(col, n[j], hammer))
				st.set_uv(mirror(col, n[j], hammer))
				st.add_vertex(v[j])
	st.set_uv(Vector2.ZERO)
	for k in range(sides):
		KIT.tri(st, rings[last][k], rings[last][k + 1], pts[last], DARK, pts[last] - pts[last - 1])


static func curve(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(n + 1):
		out.append(a.bezier_interpolate(b, c, d, float(i) / n))
	return out


## One course of a brick drum or dome: bricks with open joints, left out where `gone`
## (angle -> bool) says so, their inner faces black with soot.
func _course(o: Transform3D, r: Vector2, y: Vector2, col: Color, gone: Callable) -> void:
	var count := maxi(6, roundi(TAU * r.x / 0.46))
	var shift := rng.randf()
	for k in range(count):
		var a0 := TAU * (k + shift + 0.035) / count
		var a1 := TAU * (k + shift + 0.965) / count
		if gone.call(fposmod((a0 + a1) * 0.5, TAU)):
			continue
		var out := rng.randf_range(-0.02, 0.025)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var up0 := Vector3(0, y.x, 0)
		var up1 := Vector3(0, y.y - 0.02, 0)
		var v: Array[Vector3] = []
		for thick: float in [0.0, 0.3]:
			for p: Array in [[d0, r.x, up0], [d1, r.x, up0], [d1, r.y, up1], [d0, r.y, up1]]:
				v.append(o * ((p[0] as Vector3) * (float(p[1]) + out - thick) + p[2]))
		var tone := _vary(col, 0.2)
		var face := o.basis * (d0 + d1)
		KIT.quad(st, v[0], v[1], v[2], v[3], tone, face)
		KIT.quad(st, v[3], v[2], v[6], v[7], tone * Color(1.12, 1.12, 1.12, 1.0), o.basis.y)
		KIT.quad(st, v[1], v[2], v[6], v[5], tone * 0.7, o.basis * (d1 - d0))
		KIT.quad(st, v[0], v[3], v[7], v[4], tone * 0.7, o.basis * (d0 - d1))
		KIT.quad(st, v[4], v[5], v[6], v[7], SOOT.lerp(tone, 0.25), -face)


## A ring of dressed wedge stones round the arch of an opening, standing `out` from the
## wall and `wide` broad, with its keystone.
func _arch_ring(cut: Array, wide: float, out: float, stones: int, col: Color, o := HERE) -> void:
	var halves := FACADE.arch(cut)
	var line: Array[Vector2] = []
	for pair: Array in halves:
		line.append(pair[0])
	halves.reverse()
	for pair: Array in halves.slice(1):
		line.append(pair[1])
	var hub := Vector2((cut[0] + cut[1]) * 0.5, FACADE.springing(cut))
	for k in range(stones):
		var key := k == stones / 2
		var reach := wide * (1.3 if key else 1.0)
		var z := out * (1.5 if key else 1.0)
		var p: Array[Vector3] = []
		for t: float in [(k + 0.03) / stones, (k + 0.97) / stones]:
			var s := t * (line.size() - 1)
			var i := mini(int(s), line.size() - 2)
			var on := line[i].lerp(line[i + 1], s - i)
			var away := on + (on - hub).normalized() * reach
			p.append_array([o * Vector3(on.x, on.y, z), o * Vector3(away.x, away.y, z)])
		var tone := _vary(col, 0.12)
		var back := Vector3(0, 0, -z)
		var from := o * Vector3(hub.x, hub.y, 0)
		KIT.quad(st, p[0], p[2], p[3], p[1], tone, Vector3.BACK)
		KIT.quad(st, p[1], p[3], p[3] + back, p[1] + back, tone, p[1] + p[3] - from * 2.0)
		KIT.quad(st, p[2], p[3], p[3] + back, p[2] + back, tone, p[3] - p[1])
		KIT.quad(st, p[0], p[1], p[1] + back, p[0] + back, tone, p[1] - p[3])


func _shell() -> void:
	# The gable climbs in steps; on the east side the stack's fall has broken two of them.
	var edges := [-HALF, -6.2, -5.0, -3.8, -2.6, -1.4, 1.4, 2.6, 3.8, 6.2, HALF]
	var highs := [EAVES, 8.1, 9.0, 9.9, 10.8, 11.7, 10.6, 9.1, 8.1, EAVES]
	var tops := []
	for k in range(highs.size()):
		tops.append([edges[k], edges[k + 1], highs[k], highs[k]])
		if k > 5 and k < 9:
			continue  # no copings left where the gable broke
		var c := Vector3((edges[k] + edges[k + 1]) * 0.5, highs[k] + 0.1, -0.35)
		_box(HERE, c, Vector3(edges[k + 1] - edges[k] + 0.1, 0.22, 0.95), _vary(PALE, 0.1))
	var holes := [
		DOOR,
		[-6.2, -5.3, 4.85, 6.3, true],
		[-3.8, -2.9, 4.85, 6.3, true],
		[2.0, 2.8, 4.85, 6.2, true, false]
	]
	holes.append_array(LOW_WINDOWS)
	lm.call("_front", tops, holes, RENDER, true, -1.5, 0.7)
	# The east side, which the camera sees: a cold workshop behind two windows and a door.
	var east := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(HALF, 0, -0.7))
	var side: RefCounted = FACADE.new(st, null, east, STONE, STONE_DARK)
	side.set("thick", 0.7)
	var cold := [[1.0, 2.0, 5.0, 6.3, true], [3.4, 4.4, 5.0, 6.3, true], [5.8, 6.8, 5.0, 6.3, true]]
	side.call("build", [[0.0, DEEP - 0.7, EAVES, EAVES]], cold)
	ROOMS.new(st, null, null, "hall", 7).fill(side)
	var back := Vector3(0, 2.85, -DEEP + 0.35)
	_box(HERE, back, Vector3(HALF * 2.0, 8.7, 0.7), STONE_DARK)
	_box(HERE, Vector3(-HALF + 0.35, 2.85, -DEEP * 0.5), Vector3(0.7, 8.7, DEEP - 1.4), STONE)
	# A clasping buttress on the corner by the furnace.
	_box(HERE, Vector3(6.95, 2.9, 0.05), Vector3(1.2, 7.6, 0.4), STONE)
	_box(HERE, Vector3(6.95, 6.75, 0.08), Vector3(1.3, 0.16, 0.5), PALE)
	# Dressed quoins, long and short by turns, up both corners.
	for k in range(13):
		var long := k % 2 == 0
		var y := -0.05 + k * 0.56
		for sx: float in [-1.0, 1.0]:
			var w := 0.72 if long else 0.44
			var c := Vector3(sx * (HALF + 0.05 - w * 0.5), y + 0.26, -0.34)
			_box(HERE, c, Vector3(w, 0.53, 0.8 if long else 0.9), _vary(DRESSED, 0.12))


func _door() -> void:
	# The floor over the workshop has come down into the fire behind the door.
	for k in range(5):
		var x := -1.3 + k * 0.5
		var far := Vector3(x + 0.9 - 0.3 * (k % 3), 0.55 + 0.4 * (k * 2 % 3), -0.6)
		KIT.beam(st, Vector3(x - 0.15, 0.1, -0.24 - 0.05 * (k % 3)), far, 0.22, CHAR)
	_arch_ring(DOOR, 0.5, 0.2, 13, PALE)
	_arch_ring([-1.9, 1.9, 0.0, 4.0, true], 0.12, 0.32, 17, DRESSED)
	var spring := FACADE.springing(DOOR)
	for sx: float in [-1.0, 1.0]:
		for k in range(5):
			var h := spring / 5.0
			var w := 0.56 if k % 2 == 0 else 0.42
			var c := Vector3(sx * (1.4 + w * 0.5), (k + 0.5) * h, 0.1)
			_box(HERE, c, Vector3(w, h - 0.025, 0.22), _vary(PALE, 0.12))
		_box(HERE, Vector3(sx * 1.68, spring + 0.02, 0.15), Vector3(0.66, 0.16, 0.34), PALE)
	# One leaf of the great door stands thrown back against the wall, the other is down.
	var leaf := at(-2.3, -0.5, -0.3)
	_leaf(leaf, 2.35)
	var down := at(0.35, -1.5, 0.5, 0.1)
	_leaf(Transform3D(down.basis * Basis(Vector3.RIGHT, -PI * 0.5), down.origin), 2.3)
	# A worn threshold and one step.
	_box(HERE, Vector3(0, -0.02, 0.22), Vector3(3.9, 0.2, 0.75), DRESSED)
	# Iron brackets either side, each with a dead lamp of the Solasi.
	for x: float in [-2.35, 2.45]:
		var arm: Array[Vector3] = []
		for p: Array in [
			[3.0, 0.02], [3.35, 0.1], [3.65, 0.35], [3.8, 0.7], [3.72, 0.95], [3.5, 1.0]
		]:
			arm.append(Vector3(x, p[0], p[1]))
		bar(arm, 0.05, 0.03, 5, IRON)
		KIT.beam(st, Vector3(x, 3.6, 0.0), Vector3(x, 3.75, 0.75), 0.05, IRON)
		_box(HERE, Vector3(x, 3.4, 0.03), Vector3(0.16, 0.9, 0.05), IRON)
		_lamp(Vector3(x, 3.05, 1.0))


func _leaf(o: Transform3D, tall: float) -> void:
	for k in range(5):
		var w := 0.29
		var c := Vector3(-0.58 + k * w, tall * 0.5 - 0.06 * (k * 3 % 4), 0)
		_box(o, c, Vector3(w - 0.02, tall, 0.09), _vary(TIMBER, 0.25))
	for y: float in [0.45, tall - 0.55]:
		_box(o, Vector3(0, y, 0.06), Vector3(1.4, 0.12, 0.04), IRON)


func _lamp(c: Vector3) -> void:
	var o := Transform3D(Basis(), c)
	turned(o, [[0.05, 0.5], [0.13, 0.4], [0.16, 0.34]], IRON, 8)
	var globe := [[0.0, -0.02], [0.13, 0.04], [0.2, 0.16], [0.16, 0.3], [0.1, 0.36]]
	turned(o, globe, Color(0.25, 0, 0, 0.9), 8, lm.call("_glass"))


func _windows() -> void:
	# A moulded string course: a fillet, a hollow's shade and the weathered top.
	for part: Array in [[4.16, 0.12, 0.14], [4.3, 0.16, 0.26], [4.4, 0.05, 0.34]]:
		var size := Vector3(HALF * 2.0 + part[2] * 0.6, part[1], part[2])
		_box(HERE, Vector3(0, part[0], part[2] * 0.5), size, DRESSED)
	for x: float in [-5.75, -3.35]:
		_arch_ring([x - 0.62, x + 0.62, 1.0, 3.32, true], 0.3, 0.14, 7, DRESSED)
		_box(HERE, Vector3(x, 0.9, 0.12), Vector3(1.75, 0.2, 0.34), PALE)
		_arch_ring([x - 0.47, x + 0.47, 4.85, 6.32, true], 0.22, 0.12, 5, DRESSED)
		_box(HERE, Vector3(x, 4.77, 0.1), Vector3(1.3, 0.16, 0.28), PALE)
	_arch_ring([1.98, 2.82, 4.85, 6.22, true], 0.22, 0.12, 5, DRESSED)


## The sign of the house: a sun of sixteen rays with a burning-lens for its heart.
func _sun_panel() -> void:
	var c := Vector3(0, 5.55, 0)
	_box(HERE, c + Vector3(0, 0, 0.04), Vector3(2.2, 2.0, 0.14), _vary(DRESSED, 0.02))
	for s: float in [-1.0, 1.0]:
		_box(HERE, c + Vector3(s * 1.15, 0, 0.1), Vector3(0.2, 2.3, 0.3), PALE)
		_box(HERE, c + Vector3(0, s * 1.06, 0.1), Vector3(2.5, 0.2, 0.32), PALE)
	_box(HERE, c + Vector3(0, 1.26, 0.16), Vector3(2.8, 0.14, 0.46), PALE)
	var hub := c + Vector3(0, 0, 0.11)
	for k in range(16):
		var a := TAU * k / 16.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-out.y, out.x, 0) * (0.085 if k % 2 == 0 else 0.06)
		var tip := hub + out * (0.9 if k % 2 == 0 else 0.68)
		var foot := hub + out * 0.4
		var ridge := foot + Vector3(0, 0, 0.13)
		KIT.tri(st, foot - side, tip, ridge, GILT, -side + Vector3.BACK * 0.1)
		KIT.tri(st, foot + side, tip, ridge, GILT * 0.75, side + Vector3.BACK * 0.1)
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub)
	turned(face, [[0.42, 0.0], [0.42, 0.12], [0.36, 0.17], [0.31, 0.12]], GILT, 18)
	var lens := [[0.31, 0.1], [0.24, 0.17], [0.13, 0.21], [0.0, 0.225]]
	turned(face, lens, Color(0.85, 0, 0, 0.9), 14, lm.call("_glass"))


## Burned open over the furnace; slates hold at the back and on the far side.
func _roof() -> void:
	for k in range(8):
		var z := -0.95 - k * 1.05
		var eave := Vector3(HALF + 0.4, EAVES - 0.1, z)
		var ridge := Vector3(0, RIDGE, z)
		KIT.beam(st, eave, eave.lerp(ridge, 1.0 if k % 3 != 1 else 0.6), 0.17, CHAR)
		var deep := Vector3(0, 0, -1.05)
		var west := Vector3(-HALF - 0.4, EAVES, z)
		KIT.quad(st, west, west + deep, ridge + deep, ridge, SLATE, Vector3(-0.4, 1, 0))
		if k > 2:
			var top := eave.lerp(ridge, rng.randf_range(0.3, 0.55) if k < 6 else 1.0)
			var up := Vector3(0, 0.14, 0)
			KIT.quad(
				st,
				eave + up,
				eave + deep + up,
				top + deep + up,
				top + up,
				SLATE,
				Vector3(0.4, 1, 0)
			)
	KIT.beam(st, Vector3(0, RIDGE, -3.4), Vector3(0, RIDGE, -DEEP), 0.24, CHAR)


## The furnace they worked at from the yard: a hooded mouth, still red, and the great stack.
func _furnace() -> void:
	var o := Transform3D(Basis(), Vector3(HEARTH_X, 0, HEARTH_OUT))
	var w := HEARTH_HALF
	var breast: RefCounted = FACADE.new(st, lm.call("_lit"), o, STONE, STONE_DARK)
	breast.set("thick", 0.55)
	breast.call("build", [[-w, w, 2.7, 2.7]], [[-0.75, 0.75, 0.8, 1.95, true]])
	var room: RefCounted = ROOMS.new(st, lm.call("_fire"), lm.call("_lit"), "hall", 3)
	for cut: Array in breast.get("openings"):
		room.call("_burning", breast, cut, cut[3])
	for s: float in [-1.0, 1.0]:
		var flank := Vector3(s * (w - 0.15), 0.6, -0.75)
		_box(o, flank, Vector3(0.3, 4.2, HEARTH_OUT - 0.02), STONE)
		for k in range(5):
			var c := Vector3(s * (w - 0.17), 0.24 + k * 0.54, -0.05)
			var size := Vector3(0.44 if k % 2 == 0 else 0.34, 0.51, 0.3)
			_box(o, c, size, _vary(DRESSED, 0.12))
	_arch_ring([-0.77, 0.77, 0.8, 1.97, true], 0.3, 0.09, 9, BRICK, o)
	# The ledge they rested the pots on, with what was raked out of the fire.
	_box(o, Vector3(0, 0.68, 0.25), Vector3(2.3, 0.2, 0.6), PALE)
	_box(o, Vector3(0, 0.3, 0.14), Vector3(1.9, 0.6, 0.3), STONE)
	for k in range(9):
		var p := o * Vector3(rng.randf_range(-0.6, 0.6), 0.82, rng.randf_range(0.02, 0.34))
		var tool: SurfaceTool = lm.call("_fire") if k % 3 == 0 else st
		KIT.rock(tool, p, Vector3(0.1, 0.06, 0.09), COAL if k % 3 == 0 else CHAR, rng)
	_hood(o)
	_stack()


## A hood of beaten copper on two corbels, black with smoke underneath.
func _hood(o: Transform3D) -> void:
	var low := 2.18
	var lip: Array[Vector3] = []
	var top: Array[Vector3] = []
	for p: Array in [[-1.25, -0.02], [-1.0, 0.72], [1.0, 0.72], [1.25, -0.02]]:
		lip.append(o * Vector3(p[0], low, p[1]))
		top.append(o * Vector3(p[0] * 0.5, 3.05, minf(p[1], 0.22)))
	for k in range(3):
		var out := (lip[k] + lip[k + 1]) * 0.5 - o * Vector3(0, low, 0) + Vector3.UP * 0.5
		var tone := paint(COPPER, out.normalized(), 0.3 + 0.3 * k)
		KIT.quad(st, lip[k], lip[k + 1], top[k + 1], top[k], tone, out)
		KIT.beam(st, lip[k], lip[k + 1], 0.09, IRON)
	KIT.quad(st, top[0], top[1], top[2], top[3], TARNISH, Vector3.UP)
	for s: float in [-1.0, 1.0]:
		_box(o, Vector3(s * 1.12, 2.02, 0.14), Vector3(0.24, 0.3, 0.44), PALE)


## From the breast a sloping shoulder, then the shaft, high over the gable.
func _stack() -> void:
	var w := HEARTH_HALF
	var rings := [
		[2.7, -w, w, 0.0, HEARTH_OUT], [4.5, -0.9, 0.9, 0.0, 0.95], [12.2, -0.74, 0.74, 0.1, 0.84]
	]
	# Above the gable the shaft's back shows no face to the camera; its sides run deeper.
	for k in range(2):
		var a := _ring(rings[k])
		var b := _ring(rings[k + 1])
		for f: Array in [[3, 2, Vector3.BACK], [2, 1, Vector3.RIGHT], [0, 3, Vector3.LEFT]]:
			KIT.quad(st, a[f[0]], a[f[1]], b[f[1]], b[f[0]], STONE, f[2] + Vector3.UP * 0.1)
	for band: Array in [[2.72, 1.58, 1.62, 0.18], [4.55, 1.02, 1.12, 0.2], [8.9, 0.95, 1.06, 0.2]]:
		var c := Vector3(HEARTH_X, band[0], band[2] * 0.5 - 0.02)
		_box(HERE, c, Vector3(band[1] * 2.0, band[3], band[2]), DRESSED)
	# The pots on the head of it: one whole side is gone.
	var head := Transform3D(Basis(), Vector3(HEARTH_X, 12.2, 0.42))
	_box(head, Vector3(0, 0.1, 0), Vector3(1.9, 0.26, 1.2), PALE)
	_box(head, Vector3(0, 0.235, 0), Vector3(1.1, 0.02, 0.6), DARK)
	for p: Array in [[-0.66, 0.0, 0.5], [-0.3, -0.4, 0.5], [0.3, -0.4, 0.34], [-0.25, 0.4, 0.3]]:
		var size := Vector3(0.36, p[2], 0.85 if absf(p[1]) < 0.1 else 0.28)
		_box(head, Vector3(p[0], 0.23 + p[2] * 0.5, p[1]), size, _vary(STONE, 0.1))


func _ring(r: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Array in [[1, 3], [2, 3], [2, 4], [1, 4]]:
		out.append(Vector3(HEARTH_X + r[p[0]], r[0], r[p[1]]))
	return out


## Boards on oak posts against the east wall, and under them the benches where the glass
## was cut, ground and packed. They left in the middle of it.
func _lean_to() -> void:
	var near := 0.9
	var far := 7.3
	var edge := HALF + 2.75
	var low := 2.55
	var high := 3.75
	for y: float in [near + 0.1, (near + far) * 0.5, far - 0.1]:
		var foot: Vector3 = at(edge, y).origin
		var head := Vector3(edge, low, -y)
		KIT.beam(st, foot - Vector3(0, 0.2, 0), head, 0.2, TIMBER)
		_box(HERE, foot + Vector3(0, 0.06, 0), Vector3(0.42, 0.24, 0.42), DRESSED)
		var knee := head + Vector3(0, -0.65, 0)
		KIT.beam(st, knee, head + Vector3(0, 0, 0.6 if y > 2.0 else -0.6), 0.12, TIMBER)
		KIT.beam(st, head, Vector3(HALF, high - 0.08, -y), 0.15, TIMBER)
	KIT.beam(st, Vector3(edge, low, -near + 0.2), Vector3(edge, low, -far - 0.2), 0.18, TIMBER)
	var count := 17
	for k in range(count):
		if k in [5, 11, 12]:
			continue
		var z := -lerpf(near - 0.2, far + 0.2, (k + 0.5) / count)
		var run := rng.randf_range(0.2, 0.5)
		var slip := 0.5 if k == 6 else 0.0
		var a := Vector3(HALF + 0.05 + slip, high + 0.05 - slip * 0.4, z)
		var b := Vector3(edge + run + slip, low + 0.12 - run * 0.4 - slip * 0.4, z)
		var h := Vector3(0, 0.0, (far - near + 0.4) / count * 0.47)
		var tone := _vary(BOARD, 0.28)
		KIT.quad(st, a - h, a + h, b + h, b - h, tone, Vector3(0.4, 1, 0))
		var under := Vector3(0, -0.06, 0)
		KIT.quad(st, b - h, b + h, b + h + under, b - h + under, tone * 0.7, Vector3.RIGHT)
		KIT.quad(st, a + h, b + h, b + h + under, a + h + under, tone * 0.6, Vector3.BACK)
	_bench(at(HALF + 1.35, 2.5, PI * 0.5), 2.3)
	_bench(at(HALF + 1.35, 5.5, PI * 0.5), 2.2)
	_flask_rack(Transform3D(Basis(Vector3.UP, PI * 0.5), at(HALF + 0.35, 4.1).origin), 2.6)


func _bench(o: Transform3D, long: float) -> void:
	_box(o, Vector3(0, 0.82, 0), Vector3(long, 0.1, 0.8), _vary(BOARD, 0.1))
	for s: float in [-1.0, 1.0]:
		_box(o, Vector3(s * (long * 0.5 - 0.2), 0.4, 0), Vector3(0.12, 0.8, 0.66), TIMBER)
	_box(o, Vector3(0, 0.25, 0), Vector3(long - 0.4, 0.06, 0.12), TIMBER)
	# A slab to roll the hot glass on, tongs, and the last day's work.
	_box(o, Vector3(-long * 0.27, 0.9, 0.05), Vector3(0.75, 0.07, 0.5), Color(0.5, 0.5, 0.52, 0.0))
	KIT.beam(st, o * Vector3(0.1, 0.9, 0.25), o * Vector3(0.65, 0.9, 0.05), 0.04, IRON)
	for k in range(4):
		_flask(o * Vector3(long * (0.1 + 0.11 * k), 0.87, -0.18 + 0.1 * (k % 2)), k + 1, 1.0)


## A blown vessel, one of four shapes: globe flask, tall bottle, squat jar, beaker.
func _flask(foot: Vector3, kind: int, size: float, lying := false) -> void:
	var shapes := [
		[[0.05, 0.0], [0.13, 0.04], [0.16, 0.14], [0.11, 0.24], [0.04, 0.3], [0.035, 0.44]],
		[[0.09, 0.0], [0.1, 0.05], [0.1, 0.26], [0.04, 0.34], [0.035, 0.5]],
		[[0.08, 0.0], [0.15, 0.05], [0.16, 0.18], [0.1, 0.25], [0.12, 0.29]],
		[[0.06, 0.0], [0.08, 0.1], [0.11, 0.26]]
	]
	var prof: Array = (shapes[kind % 4] as Array).duplicate()
	var lip: Array = prof[-1]
	prof.append([float(lip[0]) + 0.02, float(lip[1]) + 0.02])
	prof.append([float(lip[0]) * 0.4, float(lip[1]) - 0.02])
	var turn := Basis(Vector3.UP, rng.randf() * TAU)
	if lying:
		turn = turn * Basis(Vector3.RIGHT, PI * 0.5)
		foot.y += 0.13 * size
	var o := Transform3D(turn.scaled(Vector3.ONE * size), foot)
	turned(o, prof, _vary(BLOWN[rng.randi() % BLOWN.size()], 0.2), 7)


## Shelves of finished flasks, the gaps where some have fallen.
func _flask_rack(o: Transform3D, wide: float) -> void:
	for s: float in [-1.0, 1.0]:
		_box(o, Vector3(s * wide * 0.5, 1.0, 0), Vector3(0.1, 2.05, 0.46), TIMBER)
	_box(o, Vector3(0, 1.0, -0.2), Vector3(wide, 1.9, 0.04), _vary(TIMBER, 0.1) * 0.6)
	for y: float in [0.35, 0.95, 1.55]:
		_box(o, Vector3(0, y, 0), Vector3(wide, 0.06, 0.46), BOARD)
		var count := int(wide / 0.34)
		for k in range(count):
			if rng.randf() < 0.18:
				continue
			var x := (k + 0.5) / count * wide - wide * 0.5
			var spot := Vector3(x, y + 0.03, rng.randf_range(-0.02, 0.1))
			_flask(o * spot, rng.randi(), 1.05, rng.randf() < 0.12)


## The blowing-irons on their stand at the furnace's side, a gather of glass on two.
func _irons() -> void:
	var o := at(6.85, -0.85, 0.15)
	for s: float in [-0.5, 0.5]:
		KIT.beam(st, o * Vector3(s, 0, 0.25), o * Vector3(s, 1.15, 0), 0.08, TIMBER)
		KIT.beam(st, o * Vector3(s, 0, -0.25), o * Vector3(s, 1.15, 0), 0.08, TIMBER)
	KIT.beam(st, o * Vector3(-0.62, 1.12, 0), o * Vector3(0.62, 1.12, 0), 0.09, TIMBER)
	for k in range(5):
		var x := -0.42 + k * 0.2
		var head := o * Vector3(x + 0.05, 1.75 + 0.1 * (k % 2), -0.28)
		var rod: Array[Vector3] = [o * Vector3(x, 0.03, 0.42), head]
		bar(rod, 0.024, 0.024, 5, IRON * 1.6)
		if k % 2 == 0:
			var gather := [[0.02, -0.12], [0.11, -0.06], [0.13, 0.05], [0.06, 0.16]]
			turned(Transform3D(Basis(), head), gather, _vary(BLOWN[k % 4]), 7)


## A beehive of fireclay bricks. Star-glass grew in its pots and burst it on the side of
## the yard; the bricks lie where they were thrown.
func _glass_furnace() -> void:
	var o := at(-7.0, -3.4)
	var burst := PI * 0.27
	KIT.prism(st, o, Vector3(0, -0.6, 0), 2.05, 2.0, 0.95, 18, STONE, STONE_DARK)
	KIT.prism(st, o, Vector3(0, 0.3, 0), 1.6, 1.5, 0.08, 14, SOOT, SOOT)
	var courses := 11
	for k in range(courses):
		var y := Vector2(k, k + 1) * 0.265 + Vector2(0.33, 0.33)
		var r := Vector2(_dome(y.x - 0.33), _dome(y.y - 0.33))
		# The breach: narrow at the sill, wide over it, open to the crown.
		var open := 0.28 + 0.13 * k if k < 5 else 0.95 + 0.07 * (k - 5)
		var torn := Vector2(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.14, 0.14))
		var gone := func(a: float) -> bool:
			if k in [2, 3] and absf(a - 2.35) < 0.28:
				return true  # a working hole
			return a > burst - open + torn.x and a < burst + open + torn.y
		var tone := FIRECLAY.lerp(BRICK, 0.25).lerp(SOOT, 0.06 * k)
		_course(o, r, y, tone, gone)
	# An iron strap burst open with it.
	var strap: Array[Vector3] = []
	for k in range(15):
		var a := burst + 0.85 + (TAU - 1.7) * k / 14.0
		strap.append(o * (Vector3(cos(a), 0, sin(a)) * 1.83 + Vector3(0, 1.28, 0)))
	strap.append(o * (Vector3(cos(burst - 0.72), 0, sin(burst - 0.72)) * 2.25 + Vector3(0, 1.1, 0)))
	bar(strap, 0.055, 0.045, 4, IRON)
	_grown(o, burst)
	for k in range(22):
		var a := burst + rng.randf_range(-0.85, 0.85)
		var away := rng.randf_range(2.1, 2.75)
		var p := Vector2(cos(a), -sin(a)) * away + Vector2(-7.0, -3.4)
		var turn := at(p.x, p.y, rng.randf() * TAU, 0.07)
		turn.basis = turn.basis * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
		_box(turn, Vector3.ZERO, Vector3(0.4, 0.2, 0.26), _vary(FIRECLAY.lerp(BRICK, 0.4), 0.25))


static func _dome(y: float) -> float:
	return 1.82 * pow(maxf(1.0 - pow(y / 3.25, 2.2), 0.0), 0.55)


func _grown(o: Transform3D, burst: float) -> void:
	var glass: SurfaceTool = lm.call("_glass")
	# From one side of the breach across: how far it leans out and how long it grew. The
	# tallest pushed the crown off; the rest crowd out over the sill into the yard.
	var lean := [1.5, 0.5, 1.0, 2.1, 0.22, 1.5, 0.75, 2.4, 1.2]
	var long := [1.5, 2.2, 2.7, 2.6, 3.5, 3.3, 2.5, 2.2, 1.8]
	for k in range(9):
		var a := burst - 0.72 + k * 0.18
		var out := Vector3(cos(a), 0, sin(a))
		var vein := Color(0.95 if k in [3, 4, 5] else 0.35, 0, 0, 1)
		var root: Vector3 = o * (out * 0.45 + Vector3(0, 0.5 + 0.2 * (k % 3), 0))
		var dir := out * float(lean[k]) + Vector3.UP
		KIT.crystal(glass, root, dir, long[k], 0.08 + 0.085 * long[k], vein, rng.randf() * TAU)


## A crucible: thick fireclay, its inside glazed dark, `full` of cold glass or empty.
func _pot(o: Transform3D, size: float, full: bool) -> void:
	var big := o.scaled_local(Vector3.ONE * size)
	var clay := _vary(FIRECLAY.lerp(SOOT, rng.randf() * 0.25), 0.12)
	turned(big, [[0.2, 0.0], [0.27, 0.12], [0.33, 0.5], [0.35, 0.56], [0.27, 0.56]], clay, 11)
	turned(big, [[0.27, 0.56], [0.25, 0.4]], clay * 0.45, 11)
	var inside := BLOWN[0] * 0.8 if full else DARK
	KIT.prism(st, big, Vector3(0, 0.38, 0), 0.25, 0.25, 0.03, 9, inside, inside)


## New pots drying in two tiers along the wall, and three that were knocked off.
func _pot_row() -> void:
	var y := -0.62
	for k in range(5):
		_pot(at(-6.75 + k * 0.76, y, k * 1.1), 1.0, k == 2)
	var shelf := at(-5.6, y)
	_box(shelf, Vector3(0, 0.62, 0), Vector3(3.1, 0.08, 0.5), BOARD)
	for k: int in [0, 1, 3]:
		_pot(at(-6.7 + k * 0.72, y, k * 2.0, 0.66), 0.92, false)
	for p: Array in [[-3.0, -1.35, 0.4, true], [-4.0, -1.55, 2.2, false]]:
		var tipped := at(p[0], p[1], p[2], 0.3)
		tipped.basis = tipped.basis * Basis(Vector3.RIGHT, PI * 0.47)
		_pot(tipped, 1.0, false)
		if p[3]:
			var way := (tipped.basis.y * Vector3(1, 0, 1)).normalized()
			_pour(Vector2(p[0] + way.x * 0.5, p[1] - way.z * 0.5), way, 1.15, 0.5)


## Glass that ran out and froze: a tongue with a ragged, rounded lip, flat enough to step
## on, clouded as it cooled.
func _pour(from: Vector2, way: Vector3, long: float, wide: float) -> void:
	var steps := maxi(5, int(long / 0.2))
	var side := Vector2(-way.z, -way.x)
	var go := Vector2(way.x, -way.z)
	var rows: Array = []
	for k in range(steps + 1):
		var t := float(k) / steps
		var mid := from + go * long * t + side * sin(t * 3.4 + from.x) * 0.1 * long * t
		var half := wide * (1.0 - 0.4 * t) * sqrt(maxf(1.0 - pow(t, 5.0), 0.0)) + 0.015
		var row: Array[Vector3] = []
		var left := half * (1.0 + 0.4 * sin(t * long * 5.1 + from.y))
		var right := half * (1.0 + 0.4 * sin(t * long * 6.7 + from.x))
		for q: Array in [[-left, 0.01], [-left * 0.7, 0.05], [right * 0.7, 0.05], [right, 0.01]]:
			var p: Vector2 = mid + side * q[0]
			row.append(lm.call("gp", p.x, p.y, q[1]))
		rows.append(row)
	for k in range(steps):
		for j in range(3):
			var far: Array[Vector3] = rows[k + 1]
			var near: Array[Vector3] = rows[k]
			var col := SPILT if j == 1 else LIP
			col *= 1.0 + 0.16 * sin(k * 2.3)
			KIT.quad(st, near[j], near[j + 1], far[j + 1], far[j], col, Vector3.UP)


## The day's flasks set out to cool beside the door: nobody came back for them.
func _flask_table() -> void:
	var o := at(-1.3, -2.85, 0.12)
	_box(o, Vector3(0, 0.78, 0), Vector3(1.5, 0.09, 0.75), BOARD)
	_box(o, Vector3(0, 1.12, -0.24), Vector3(1.5, 0.07, 0.3), BOARD)
	for s: float in [-0.64, 0.64]:
		_box(o, Vector3(s, 0.56, -0.24), Vector3(0.1, 1.12, 0.28), TIMBER)
		_box(o, Vector3(s, 0.38, 0.26), Vector3(0.1, 0.76, 0.1), TIMBER)
	for k in range(8):
		var back := k < 4
		var x := -0.52 + 0.35 * (k % 4) + (0.0 if back else 0.06)
		var spot := o * Vector3(x, 1.16 if back else 0.83, -0.24 if back else 0.17)
		_flask(spot, k if back else k + 2, 1.25, k == 6)


## Flags laid before the door and the furnace, where a cart was loaded: the light of the
## fire lies on them.
func _apron() -> void:
	for k in range(60):
		var q := Vector2(k % 12, k / 12)
		var c := Vector2(-2.3 + q.x * 0.78 + 0.39 * (k / 12 % 2), -0.7 - q.y * 0.6)
		if (q.y > 2 and rng.randf() < 0.3 + 0.25 * (q.y - 3)) or (c.x > 3.1 and c.y > -1.6):
			continue
		var v: Array[Vector3] = []
		for e: Array in [[-1, 1], [1, 1], [1, -1], [-1, -1]]:
			var h := 0.05 + rng.randf() * 0.015
			v.append(lm.call("gp", c.x + e[0] * 0.37, c.y + e[1] * 0.28, h))
		KIT.quad(st, v[0], v[1], v[2], v[3], _vary(DRESSED, 0.16), Vector3.UP)


## Two bays of old boards: cullet to melt again, and white sand.
func _bins() -> void:
	var o := at(-3.75, -2.95, 0.12)
	for z: float in [-0.68, 0.68]:
		for k in range(3 if z < 0.0 else 2):
			var c := Vector3(0, 0.14 + k * 0.27, z)
			_box(o, c, Vector3(3.0, 0.25, 0.07), _vary(BOARD, 0.25))
	for x: float in [-1.47, 0.05, 1.47]:
		_box(o, Vector3(x, 0.36, 0), Vector3(0.08, 0.74, 1.36), _vary(TIMBER, 0.2))
		_box(o, Vector3(x, 0.45, 0.74), Vector3(0.12, 0.9, 0.1), TIMBER)
	_heap(o * Transform3D(Basis(), Vector3(0.76, 0.1, 0)), SAND, 0.66)
	var shovel := o * Vector3(0.9, 0.62, 0.1)
	KIT.beam(st, shovel, shovel + Vector3(0.45, 1.05, -0.35), 0.05, SPLIT)
	_heap(o * Transform3D(Basis(), Vector3(-0.71, 0.1, 0)), BLOWN[3], 0.68)
	var glass: SurfaceTool = lm.call("_glass")
	for k in range(64):
		var x := rng.randf_range(-1.0, 1.0)
		var z := rng.randf_range(-1.0, 1.0)
		var h := 0.25 + 0.55 * (1.0 - maxf(absf(x), absf(z)))
		var c := o * Vector3(-0.71 + x * 0.6, h, z * 0.55)
		_sherd(glass if k % 2 == 0 else st, c, rng.randf_range(0.1, 0.24), k)


func _heap(o: Transform3D, col: Color, half: float) -> void:
	var big := o.scaled_local(Vector3(half, 0.62, 0.63))
	KIT.prism(st, big, Vector3(0, -0.1, 0), 1.05, 0.55, 0.75, 9, col, col)
	KIT.cone(st, big, Vector3(0, 0.65, 0), 0.55, 0.4, 9, _vary(col, 0.06))


## One piece of broken glass: a bent plate standing in the heap.
func _sherd(tool: SurfaceTool, c: Vector3, r: float, k: int) -> void:
	var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-1, 1))
	var col := GLINT if k % 16 == 0 else SHARD
	if tool == st:
		col = _vary(BLOWN[k % 4], 0.3) * 1.25
		col.a = 0.0
	var v: Array[Vector3] = []
	for q: Array in [[-1, 0, 0], [0.9, 0, -0.3], [0.2, 0.3, 1], [-0.3, 0.4, -0.9]]:
		v.append(c + turn * Vector3(q[0], q[1], q[2]) * r)
	KIT.tri(tool, v[0], v[1], v[2], col, Vector3.UP)
	KIT.tri(tool, v[0], v[1], v[3], col, Vector3.UP)


## Two great copper stills on brick hearths. The west one stands with its neck in its
## cooling cask; the other was thrown off its hearth and its neck torn out.
func _stills() -> void:
	var whole := at(3.5, -3.25, 0.0)
	_hearth(whole, false)
	var up := whole.translated_local(Vector3(0, 0.84, 0))
	_still(up)
	var from := up * Vector3(-0.1, 2.5, 0)
	var into := up * Vector3(-1.95, 0.35, 0.1)
	var neck: Array[Vector3] = [up * Vector3(0.05, 2.15, 0.0)]
	var high := up * Vector3(-0.7, 2.95, 0.02)
	neck.append_array(curve(from, high, up * Vector3(-1.45, 2.0, 0.05), into, 9))
	bar(neck, 0.24, 0.085, 10, COPPER)
	_cask(whole.translated_local(Vector3(-1.95, 0.0, 0.1)))

	_hearth(at(6.95, -3.1, 1.0), true)
	# It lies on its belly and head, sloping down to the east.
	var foot: Vector3 = lm.call("gp", 8.0, -3.05, 0.98)
	var tip: Vector3 = lm.call("gp", 10.15, -2.35, 0.5)
	var along := (tip - foot).normalized()
	var side := along.cross(Vector3.UP).normalized()
	_still(Transform3D(Basis(side, along, side.cross(along)), foot))
	var a: Vector3 = lm.call("gp", 8.7, -4.0, 0.14)
	var b: Vector3 = lm.call("gp", 10.3, -3.55, 0.12)
	var hump := a.lerp(b, 0.4) + Vector3(0, 0.75, 0)
	var torn := curve(a, hump, a.lerp(b, 0.7) + Vector3(0, 0.1, 0.25), b, 8)
	bar(torn, 0.19, 0.08, 9, COPPER)


func _still(o: Transform3D) -> void:
	# The pot, black from the fire underneath; the seam; the onion head.
	turned(o, [[0.0, 0.0], [0.72, 0.02], [0.96, 0.18]], SOOT.lerp(COPPER, 0.15), 18)
	var pot := [[0.96, 0.18], [1.06, 0.42], [1.06, 0.68], [0.95, 0.95], [0.72, 1.18], [0.42, 1.32]]
	turned(o, pot, COPPER, 18)
	var flange := [[0.42, 1.3], [0.5, 1.32], [0.5, 1.4], [0.36, 1.42]]
	turned(o, flange, COPPER, 16)
	var head := [[0.34, 1.42], [0.46, 1.54], [0.57, 1.76], [0.53, 1.98], [0.34, 2.2], [0.0, 2.32]]
	turned(o, head, COPPER, 16)
	turned(o, [[1.07, 0.5], [1.11, 0.52], [1.11, 0.62], [1.07, 0.64]], COPPER, 18)
	for row: Array in [[1.115, 0.57, 22], [0.505, 1.36, 11]]:
		for k in range(int(row[2])):
			var a := TAU * k / float(row[2])
			var out := Vector3(cos(a), 0, sin(a))
			var c := out * float(row[0]) + Vector3(0, row[1], 0)
			_rivet(o * c, o.basis * out, 0.045)
	for s: float in [-1.0, 1.0]:
		var near := o * Vector3(-0.2, 1.12, s * 1.3)
		var far := o * Vector3(0.2, 1.12, s * 1.3)
		var ring := curve(
			o * Vector3(-0.22, 0.98, s * 0.9), near, far, o * Vector3(0.22, 0.98, s * 0.9), 5
		)
		bar(ring, 0.045, 0.045, 5, COPPER)


func _rivet(c: Vector3, out: Vector3, r: float) -> void:
	out = out.normalized()
	var turn := Basis(Quaternion(Vector3.UP, out)) if out.y > -0.99 else Basis(Vector3.RIGHT, PI)
	KIT.cone(st, Transform3D(turn, c), Vector3.ZERO, r, r * 0.8, 4, paint(COPPER, out, 1.0) * 1.5)


## A round brick hearth with its stoke-hole to the yard; `spilt` has lost its rim where
## the still went over.
func _hearth(o: Transform3D, spilt: bool) -> void:
	var hole := PI * 0.3 if not spilt else PI * 0.3 + 1.0
	KIT.prism(st, o, Vector3(0, -0.4, 0), 0.9, 0.86, 1.18, 14, SOOT, ASH if spilt else SOOT)
	for k in range(5):
		var gone := func(a: float) -> bool:
			if k < 3 and absf(a - hole) < 0.3:
				return true
			return spilt and k > 2 and (a > 5.2 or a < 1.5 - 0.5 * (4 - k))
		var y := Vector2(k, k + 1) * 0.185 - Vector2(0.06, 0.06)
		_course(o, Vector2(1.2, 1.18), y, BRICK, gone)
	var out := Vector3(cos(hole), 0, sin(hole))
	for k in range(6):
		var c := (
			out * rng.randf_range(0.95, 1.5) + out.cross(Vector3.UP) * rng.randf_range(-0.3, 0.3)
		)
		KIT.rock(st, o * (c + Vector3(0, 0.05, 0)), Vector3(0.15, 0.07, 0.12), CHAR, rng)


func _cask(o: Transform3D) -> void:
	var wood := [[0.46, 0.0], [0.56, 0.3], [0.58, 0.55], [0.5, 1.06], [0.44, 1.06], [0.46, 0.9]]
	turned(o, wood, TIMBER * 1.25, 14)
	KIT.prism(st, o, Vector3(0, 0.88, 0), 0.47, 0.47, 0.03, 12, DARK, Color(0.05, 0.06, 0.085, 0.0))
	for h: Array in [[0.18, 0.54], [0.72, 0.58], [0.95, 0.54]]:
		turned(o, [[h[1], h[0]], [h[1] + 0.02, h[0]], [h[1] + 0.01, h[0] + 0.08]], IRON * 1.5, 14)


## Split logs for the furnace, stacked at the corner with their pale ends to the yard.
func _wood_stack() -> void:
	var o := at(9.0, 0.1, 0.06)
	for row in range(5):
		var count := 9 - row
		for k in range(count):
			if row == 4 and k > 2:
				continue
			var c := Vector3((k - (count - 1) * 0.5) * 0.27, 0.12 + row * 0.22, 0.0)
			c.z = rng.randf_range(-0.07, 0.07)
			_log(o * Transform3D(Basis(Vector3.BACK, rng.randf() * TAU), c), 0.16, 1.0)
	for s: float in [-1.0, 1.0]:
		KIT.beam(st, o * Vector3(s * 1.34, -0.1, 0), o * Vector3(s * 1.4, 1.3, 0), 0.1, TIMBER)
	for p: Array in [[7.2, -1.75, 0.5], [7.75, -1.6, 2.2]]:
		_log(at(p[0], p[1], p[2], 0.1), 0.15, 0.9)


## A split log, lying along the local Z.
func _log(o: Transform3D, r: float, long: float) -> void:
	var turn := o * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -long * 0.5))
	var bark := _vary(TIMBER, 0.25) if rng.randf() < 0.5 else _vary(SPLIT, 0.2) * 0.8
	KIT.prism(st, turn, Vector3.ZERO, r, r * 1.05, long, 4, bark, _vary(SPLIT, 0.2))


## On the west edge: a hand-barrow of pots that two people were carrying away.
func _barrow() -> void:
	var o := at(-11.3, -15.4, 0.75, 0.16)
	for s: float in [-0.36, 0.36]:
		KIT.beam(st, o * Vector3(-1.35, 0.05, s), o * Vector3(1.35, 0.0, s), 0.09, TIMBER)
	for k in range(6):
		var c := Vector3(-0.7 + k * 0.28, 0.07, 0)
		_box(o, c, Vector3(0.24, 0.05, 0.95), _vary(BOARD, 0.25))
	_pot(o.translated_local(Vector3(-0.45, 0.09, 0.05)), 0.95, true)
	_pot(o.translated_local(Vector3(0.25, 0.09, -0.1)), 0.95, false)
	var off := at(-10.75, -14.75, 2.4, 0.3)
	off.basis = off.basis * Basis(Vector3.RIGHT, PI * 0.47)
	_pot(off, 0.95, false)


## What he walks over: slag that ran from the burst furnace and froze at the kerb,
## and a few leaves of somebody's notes.
func _on_the_floor() -> void:
	_pour(Vector2(-5.6, -4.9), Vector3(0.45, 0, 0.9), 1.7, 0.7)
	for p: Array in [[-0.9, -4.6], [-0.6, -4.85], [-0.2, -4.7], [0.5, -5.9], [1.9, -5.3]]:
		var o := at(p[0], p[1], rng.randf() * TAU, 0.025)
		for x: float in [-0.07, 0.07]:
			_box(o, Vector3(x, 0.0, 0), Vector3(0.14, 0.014, 0.34), _vary(PAPER, 0.15))
