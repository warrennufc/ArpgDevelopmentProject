extends RefCounted
## Dressed stonework of the Act 4 town (World & Levels tool, not shipped): the Last
## Lantern's worn steps and clustered shaft, and the waypoint pillar in the court.
## Every slab and drum is a piece of its own with a joint round it and a rounded edge
## that catches the light, because at the game camera a drawn pattern on one big block
## reads as more paving.
##
## References: the lanterns of the dead at Fenioux and Cellefrouin (clustered shaft on
## round steps, joints at every course) and the stepped bases of Irish market crosses.
## Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const PALE := Color(0.5, 0.465, 0.395, 0.0)
const JOINT := Color(0.1, 0.09, 0.08, 0.0)
const WAX := Color(0.62, 0.57, 0.45, 0.0)
const IRON := Color(0.05, 0.05, 0.055, 0.0)
## Half height of the opening in the waypoint pillar, and its middle above the ground.
const NICHE := 0.24
const NICHE_Y := 1.5


## One eight-sided step: `h` high, `r` across the corners, sixteen slabs round it.
static func step(
	st: SurfaceTool, y: float, r: float, h: float, rng: RandomNumberGenerator, stone := PALE
) -> void:
	KIT.prism(
		st, Transform3D(), Vector3(0, y - 0.2, 0), r - 0.05, r - 0.05, h + 0.17, 8, JOINT, JOINT
	)
	var n := 16
	for k in range(n):
		var gap := 0.012 / r
		var a0 := TAU * k / n + gap
		var a1 := TAU * (k + 1) / n - gap
		# Corners stand at r, the middle of each side a little nearer.
		var r0 := r * (1.0 if k % 2 == 0 else cos(PI / 8.0))
		var r1 := r * (1.0 if k % 2 == 1 else cos(PI / 8.0))
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var top := y + h + rng.randf_range(-0.012, 0.012)
		var tone := stone * rng.randf_range(0.84, 1.1)
		var out := d0 + d1
		var up := Vector3(0, top, 0)
		var lip := Vector3(0, top - 0.045, 0)
		var foot := Vector3(0, y - 0.15, 0)
		var worn := 0.02 * float(k % 3 == 1)  # hollowed where feet have climbed
		KIT.quad(
			st,
			d0 * r * 0.42 + up,
			d1 * r * 0.42 + up,
			d1 * (r1 - 0.04) + up - Vector3(0, worn, 0),
			d0 * (r0 - 0.04) + up,
			tone,
			Vector3.UP
		)
		KIT.quad(
			st,
			d0 * (r0 - 0.04) + up,
			d1 * (r1 - 0.04) + up - Vector3(0, worn, 0),
			d1 * r1 + lip,
			d0 * r0 + lip,
			tone * 1.16,
			out + Vector3.UP
		)
		KIT.quad(
			st,
			d0 * r0 + lip,
			d1 * r1 + lip,
			d1 * (r1 - 0.015) + foot,
			d0 * (r0 - 0.015) + foot,
			tone * 0.82,
			out
		)


## Eight rolls round a core, laid in drums; returns the height it reaches.
static func shaft(
	st: SurfaceTool, y: float, h: float, drums: int, rng: RandomNumberGenerator
) -> float:
	KIT.prism(st, Transform3D(), Vector3(0, y, 0), 0.26, 0.25, h, 10, JOINT, JOINT)
	for d in range(drums):
		var y0 := y + h * d / drums
		var tall := h / drums - 0.014
		var tone := PALE * rng.randf_range(0.86, 1.06)
		var slim := lerpf(1.0, 0.93, float(d) / drums)
		KIT.prism(
			st,
			Transform3D(),
			Vector3(0, y0, 0),
			0.285 * slim,
			0.285 * slim,
			tall,
			16,
			tone * 0.7,
			tone
		)
		for k in range(8):
			var a := TAU * (k + 0.5) / 8.0
			var at := Vector3(cos(a) * 0.29, 0, sin(a) * 0.29) * slim + Vector3(0, y0, 0)
			KIT.prism(st, Transform3D(), at, 0.082, 0.08, tall, 8, tone, tone)
	return y + h


## A moulded band: a roll between two thin fillets.
static func band(st: SurfaceTool, y: float, r: float, h: float) -> void:
	for f: Vector3 in [
		Vector3(0.0, 0.88, 0.96), Vector3(0.28, 1.0, 1.0), Vector3(0.72, 0.97, 0.85)
	]:
		KIT.prism(
			st,
			Transform3D(Basis(Vector3.UP, PI / 8.0), Vector3.ZERO),
			Vector3(0, y + h * f.x, 0),
			r * f.y,
			r * f.z,
			h * 0.3,
			16,
			PALE * (1.1 if f.x > 0.2 else 0.9),
			PALE
		)


## What candles leave behind: a pool on the step, and runs over its edge.
static func wax(
	st: SurfaceTool, at: Vector3, out: Vector3, edge: float, rng: RandomNumberGenerator
) -> void:
	KIT.prism(st, Transform3D(), at, 0.11, 0.08, 0.014, 9, WAX, WAX)
	if rng.randf() < 0.6:
		var over := out * edge
		var lip := Vector3(over.x, at.y - 0.04, over.z)
		KIT.beam(
			st, lip + out * 0.006, lip + Vector3(0, -rng.randf_range(0.05, 0.17), 0), 0.03, WAX
		)


## Act 4's waypoint: the stump of a market cross on one worn step, an ember burning
## behind iron bars in the opening cut through it, facing the fixed camera. PLACEHOLDER
## (issue #125) until World & Levels has one shared waypoint scene.
static func waypoint(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	step(st, -0.16, 1.05, 0.3, rng)
	var m := Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO)
	var low := NICHE_Y - NICHE
	var high := NICHE_Y + NICHE
	KIT.box(st, m, Vector3(0, 0.3, 0), Vector3(0.78, 0.36, 0.7), PALE * 0.92)
	KIT.box(st, m, Vector3(0, 0.52, 0), Vector3(0.68, 0.09, 0.6), PALE * 1.12)
	KIT.column(st, m, -0.27, 0.27, -0.23, 0.23, 0.55, low, low, PALE, PALE)
	KIT.column(st, m, -0.27, -0.15, -0.225, 0.225, low, high, high, PALE * 0.95, PALE)
	KIT.column(st, m, 0.15, 0.27, -0.225, 0.225, low, high, high, PALE * 1.05, PALE)
	KIT.column(st, m, -0.16, 0.16, -0.225, -0.13, low, high, high, JOINT, JOINT)
	KIT.column(st, m, -0.27, 0.27, -0.23, 0.23, high, high + 0.34, high + 0.34, PALE, PALE)
	# A gabled cap over it, one end of the ridge knocked off.
	KIT.box(st, m, Vector3(0, high + 0.38, 0), Vector3(0.66, 0.1, 0.58), PALE * 1.12)
	KIT.column(
		st, m, -0.27, 0.0, -0.23, 0.23, high + 0.42, high + 0.46, high + 0.76, PALE, PALE * 1.2
	)
	KIT.column(
		st, m, 0.0, 0.27, -0.23, 0.23, high + 0.42, high + 0.76, high + 0.46, PALE, PALE * 0.95
	)
	KIT.beam(
		st, m * Vector3(0, high + 0.76, -0.12), m * Vector3(0, high + 0.76, 0.24), 0.07, PALE * 1.1
	)
	for x: float in [-0.07, 0.07]:
		KIT.beam(st, m * Vector3(x, low - 0.02, 0.2), m * Vector3(x, high + 0.02, 0.2), 0.028, IRON)
	# Knotwork worn to a few raised bands on the face.
	for k in range(5):
		var y := 0.66 + k * 0.115
		var lean := 0.05 if k % 2 == 0 else -0.05
		KIT.beam(
			st,
			m * Vector3(-0.17, y - lean, 0.232),
			m * Vector3(0.17, y + lean, 0.232),
			0.02,
			PALE * 1.1
		)
	# Flags let into the court round it, worn level.
	for k in range(9):
		if k == 6:
			continue
		var a0 := TAU * (k + rng.randf_range(0.03, 0.09)) / 9.0
		var a1 := TAU * (k + rng.randf_range(0.91, 0.97)) / 9.0
		var near := rng.randf_range(1.12, 1.2)
		var far := rng.randf_range(1.62, 1.85)
		var top := Vector3(0, rng.randf_range(0.05, 0.08), 0)
		var tone := PALE * rng.randf_range(0.7, 0.88)
		var p: Array[Vector3] = []
		for q: Vector2 in [
			Vector2(a0, near), Vector2(a0, far), Vector2(a1, far), Vector2(a1, near)
		]:
			p.append(Vector3(cos(q.x) * q.y, 0, sin(q.x) * q.y))
		var mid := (p[0] + p[2]) * 0.5
		KIT.quad(st, p[0] + top, p[1] + top, p[2] + top, p[3] + top, tone, Vector3.UP)
		for i in range(4):
			var e := p[(i + 1) % 4]
			var down := Vector3(0, -0.2, 0)
			KIT.quad(
				st, p[i] + top, e + top, e + down, p[i] + down, tone * 0.7, (p[i] + e) * 0.5 - mid
			)


## The pillar as a mesh of its own, for the zone builder's waypoint (its dresser's
## waypoint_mesh hook).
static func waypoint_mesh(b: Object, stone: Material) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var own := RandomNumberGenerator.new()
	own.seed = 171
	waypoint(st, own)
	var mesh := st.commit()
	mesh.surface_set_material(0, stone)
	return b.save_res(mesh, "mesh_waypoint_stone")


## The ember lies in the opening of the pillar, behind the bars.
static func seat_ember(b: Object, props: Node) -> void:
	var ember := props.get_node("WaypointStone/Ember") as MeshInstance3D
	var deep := Vector3(sin(PI * 0.25), 0.0, cos(PI * 0.25)) * 0.03
	ember.position = Vector3(0, NICHE_Y - 0.1, 0) + deep
	ember.scale = Vector3(0.85, 1.1, 0.85)
	var glow := (ember.mesh as SphereMesh).material as StandardMaterial3D
	glow.emission_energy_multiplier = 1.8
	b.save_res(ember.mesh, "mesh_waypoint_ember")
