extends RefCounted
## Lamplit walls of the Hospice of the Last Lantern (World & Levels tool, not shipped).
##
## The hall and the chapel are the only roofs in Rathsolas with people under them. Their
## windows used to be bright squares laid on the wall. Here the wall is cut
## (city_facade.gd): leaded glass stands deep in a splayed reveal, lamplight lies on the
## jambs and the sill, and the ward door stands open on a floor with beds. The light is
## steady and has no soot, unlike a burning house. Original work.
##
## Reference: the concept view docs/art/inspiration/2026-12-25-act4-hospice-last-lantern
## (tall lancets whose jambs glow, small high windows in limewash), and the plain lancets
## with moulded hoods of the hospital of St John at Newtown Trim.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const FACADE := preload("res://tools/world/levels/city_facade.gd")
const ASHLAR := Color(0.52, 0.49, 0.43, 1.0)
const LEAD := Color(0.035, 0.032, 0.032, 0.0)
const IRON := Color(0.07, 0.065, 0.06, 0.0)
const FLOOR := Color(0.4, 0.36, 0.3, 0.0)
const OAK := Color(0.2, 0.13, 0.08, 0.0)
const WOOL := Color(0.36, 0.12, 0.09, 0.0)
const LINEN := Color(0.62, 0.57, 0.47, 0.0)
const DARK := Color(0.012, 0.011, 0.012, 0.0)
## Glass between the lamp and the eye: hottest low down, where the lamps stand.
const PANE_LOW := Color(1.0, 0.72, 0.38, 0.0)
const PANE_HIGH := Color(0.88, 0.42, 0.13, 0.0)
## How strongly lamplight lies on the stone, against a house fire's 1.
const LAMPLIGHT := 0.58
## Side of a pane between its leads, in metres.
const QUARREL := 0.235
const COME := 0.022

var stone: SurfaceTool
var pane: SurfaceTool
var lit: SurfaceTool
var rng: RandomNumberGenerator


func _init(
	stone_tool: SurfaceTool,
	pane_tool: SurfaceTool,
	lit_tool: SurfaceTool,
	dice: RandomNumberGenerator
) -> void:
	stone = stone_tool
	pane = pane_tool
	lit = lit_tool
	rng = dice


## A wall along local x with its face at z, cut open where `holes` says (city_facade.gd's
## openings; a sixth entry false = no light behind it).
func wall(profile: Array, holes: Array, z: float, thick: float, col: Color) -> RefCounted:
	var at := Transform3D(Basis(), Vector3(0, 0, z))
	var out: RefCounted = FACADE.new(stone, lit, at, col, col * 0.6)
	out.set("thick", thick)
	out.set("warmth", LAMPLIGHT)
	out.set("soot", 0.0)
	out.call("build", profile, holes)
	for cut: Array in out.get("openings"):
		_surround(at, cut)
	return out


## Dressed stone round an opening: jambs, a sloped sill, and a hood mould on its arch.
func _surround(at: Transform3D, cut: Array) -> void:
	var warm := 0.42 if FACADE.is_lit(cut) else 0.0
	var spring: float = FACADE.springing(cut)
	lit.set_uv(Vector2(warm, 0.0))
	var y: float = cut[2]
	var side := 1
	while y < spring - 0.12:
		# Long and short stones by turns, as they are bonded into the wall.
		var tall := minf(0.34, spring - y)
		var wide := 0.3 if side % 2 == 0 else 0.17
		for s: float in [-1.0, 1.0]:
			var x: float = cut[0] - wide * 0.5 if s < 0.0 else cut[1] + wide * 0.5
			var block := Vector3(wide, tall - 0.02, 0.05)
			KIT.box(lit, at, Vector3(x, y + tall * 0.5, 0.012), block, ASHLAR)
		y += tall
		side += 1
	var curve := FACADE.arch(cut)
	lit.set_uv(Vector2(warm * 0.6, 0.0))
	for s in range(2):
		var from := Vector3.ZERO
		for k in range(curve.size()):
			var p: Vector2 = curve[k][s]
			var middle := Vector2((cut[0] + cut[1]) * 0.5, spring)
			var out := p + (p - middle).normalized() * 0.16
			var to := at * Vector3(out.x, out.y, 0.05)
			if k > 0:
				KIT.beam(lit, from, to, 0.13, ASHLAR)
			from = to
	if float(cut[2]) > 0.05:
		var sill := Vector3((cut[0] + cut[1]) * 0.5, float(cut[2]) - 0.07, 0.05)
		KIT.box(lit, at, sill, Vector3(cut[1] - cut[0] + 0.36, 0.14, 0.2), ASHLAR)


## Leaded glass across an opening, `deep` metres behind the wall's face: small square
## panes, no two alike, a few cracked out and stopped with rag or board, on iron bars.
func glaze(z: float, cut: Array, deep: float) -> void:
	var wide: float = cut[1] - cut[0]
	var foot: float = cut[2]
	var tall: float = cut[3] - cut[2]
	var spring: float = FACADE.springing(cut)
	var back := z - deep
	KIT.quad(
		stone,
		Vector3(cut[0], foot, back),
		Vector3(cut[1], foot, back),
		Vector3(cut[1], cut[3], back),
		Vector3(cut[0], cut[3], back),
		LEAD,
		Vector3.BACK
	)
	var cols := maxi(3, roundi(wide / QUARREL))
	var rows := maxi(4, roundi(tall / QUARREL))
	for i in range(cols):
		for j in range(rows):
			var up := (j + 0.5) / rows
			var x0: float = cut[0] + wide * i / cols + COME * 0.5
			var x1: float = cut[0] + wide * (i + 1) / cols - COME * 0.5
			var y0 := foot + tall * j / rows + COME * 0.5
			var y1 := foot + tall * (j + 1) / rows - COME * 0.5
			var half := _half_at(cut, spring, y1)
			var middle: float = (cut[0] + cut[1]) * 0.5
			x0 = maxf(x0, middle - half)
			x1 = minf(x1, middle + half)
			# The lamps stand low in the ward and near its middle: the glass is brightest there.
			var off := absf((i + 0.5) / cols - 0.5) * 2.0
			var tone := PANE_LOW.lerp(PANE_HIGH, clampf(up * 0.95 + off * off * 0.25, 0.0, 1.0))
			tone *= rng.randf_range(0.72, 1.06)
			if rng.randf() < 0.035:
				tone = PANE_HIGH * 0.12
			tone.a = 0.0
			if x1 - x0 < 0.03:
				continue
			KIT.quad(
				pane,
				Vector3(x0, y0, back + 0.012),
				Vector3(x1, y0, back + 0.012),
				Vector3(x1, y1, back + 0.012),
				Vector3(x0, y1, back + 0.012),
				tone,
				Vector3.BACK
			)
	var y := foot + 0.5
	while y < spring:
		var bar := Vector3((cut[0] + cut[1]) * 0.5, y, back + 0.05)
		KIT.box(stone, Transform3D(), bar, Vector3(wide, 0.035, 0.035), IRON)
		y += 0.55


## Half the width of an opening at height y.
static func _half_at(cut: Array, spring: float, y: float) -> float:
	var half: float = (cut[1] - cut[0]) * 0.5
	if y <= spring:
		return half
	var t := asin(clampf((y - spring) / maxf(float(cut[3]) - spring, 0.01), 0.0, 1.0)) / (PI * 0.5)
	return half * (1.0 - t * t)


## What is seen through the open ward door: a flagged floor in lamplight, the feet of two
## rows of beds, and a hanging lamp. `z` is the inside face of the wall, `up` the floor.
func ward(cut: Array, z: float, up: float) -> void:
	var middle: float = (cut[0] + cut[1]) * 0.5
	var lamp := Vector3(middle - 1.5, up + 2.0, z - 1.0)
	const N := 9
	const SIDE := 0.62
	for i in range(N):
		for j in range(8):
			var a := Vector3(middle + (i - N * 0.5) * SIDE, up + 0.02, z - j * SIDE)
			var c := a + Vector3(SIDE * 0.96, 0.0, -SIDE * 0.96)
			var near := Vector2(a.x + SIDE * 0.5 - lamp.x, a.z - SIDE * 0.5 - lamp.z).length()
			lit.set_uv(Vector2(clampf(0.72 - near * 0.13, 0.05, 1.0), 0.0))
			var tone := FLOOR * rng.randf_range(0.82, 1.1)
			tone.a = 0.0
			KIT.quad(lit, a, Vector3(c.x, a.y, a.z), c, Vector3(a.x, a.y, c.z), tone, Vector3.UP)
	KIT.quad(
		stone,
		Vector3(middle - 3.4, up, z),
		Vector3(middle + 3.4, up, z),
		Vector3(middle + 3.4, up, z - 5.4),
		Vector3(middle - 3.4, up, z - 5.4),
		DARK,
		Vector3.UP
	)
	for bed: Array in [[-2.5, -1.35, WOOL], [-1.1, -2.3, Color(0.17, 0.2, 0.27, 0.0)]]:
		_bed(Vector3(middle + bed[0], up, z + bed[1]), bed[2], lamp)
	KIT.beam(stone, lamp + Vector3(0, 0.24, 0), lamp + Vector3(0, 2.4, 0), 0.03, IRON)
	KIT.box(pane, Transform3D(), lamp, Vector3(0.2, 0.3, 0.2), PANE_LOW)
	KIT.cone(stone, Transform3D(), lamp + Vector3(0, 0.15, 0), 0.19, 0.16, 6, IRON)


func _bed(at: Vector3, blanket: Color, lamp: Vector3) -> void:
	var near := Vector2(at.x - lamp.x, at.z - lamp.z).length()
	lit.set_uv(Vector2(clampf(0.78 - near * 0.14, 0.1, 1.0), 0.0))
	KIT.box(lit, Transform3D(), at + Vector3(0, 0.24, 0), Vector3(0.95, 0.2, 2.0), OAK)
	for sx: float in [-0.43, 0.43]:
		for sz: float in [-0.95, 0.95]:
			KIT.box(lit, Transform3D(), at + Vector3(sx, 0.35, sz), Vector3(0.09, 0.7, 0.09), OAK)
	KIT.box(lit, Transform3D(), at + Vector3(0, 0.42, 0.2), Vector3(0.86, 0.2, 1.5), blanket)
	KIT.box(lit, Transform3D(), at + Vector3(0, 0.45, -0.72), Vector3(0.7, 0.16, 0.36), LINEN)
