extends RefCounted
## The way-stone of the coast, for all three Act 1 zones (World & Levels tool, not
## shipped): a standing slab the sea has worn, with a niche cut in it at the height of the heart,
## with the ember sitting in the niche. Ogham runs up one edge; whoever got ashore has
## hitched a ship's cable round it with net floats. A kerb of flags lies trodden into the
## ground at its foot. It faces the fixed camera. PLACEHOLDER (issue #125) until World &
## Levels has one shared waypoint scene. Original work.

const YARD := preload("res://tools/world/levels/ballywrack_buildings.gd")
const KIT := YARD.KIT

var st: SurfaceTool
var rng := RandomNumberGenerator.new()


## Gives the stand-in stone from build_zone.gd this look and seats its ember.
func build(b: Object, m_stone: Material, stone: MeshInstance3D) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 125
	var pale := YARD.BLOCK * Color(1.12, 1.1, 1.04, 1.0)
	var m := Transform3D(
		Basis(Vector3.UP, PI * 0.25 + 0.14).rotated(Vector3.BACK, 0.035), Vector3.ZERO
	)
	# Foot, waist, two cheeks round the niche, its back, and the head, broken off on the
	# skew. Each piece is a little narrower than the last, as the sea has left it.
	var dark := pale * Color(0.8, 0.8, 0.8, 1.0)
	KIT.column(st, m, -0.47, 0.5, -0.25, 0.24, -0.4, 0.62, 0.55, dark, pale)
	KIT.column(st, m, -0.43, 0.45, -0.22, 0.22, 0.5, 1.28, 1.34, pale, pale)
	KIT.column(st, m, -0.41, -0.15, -0.2, 0.21, 1.26, 1.86, 1.8, pale, pale)
	KIT.column(st, m, 0.17, 0.4, -0.21, 0.19, 1.3, 1.82, 1.88, pale, pale)
	KIT.column(st, m, -0.18, 0.2, -0.2, -0.1, 1.28, 1.84, 1.84, YARD.TAR, YARD.TAR)
	KIT.column(st, m, -0.38, 0.37, -0.19, 0.19, 1.8, 2.24, 2.16, pale, pale)
	KIT.column(st, m, -0.33, 0.16, -0.17, 0.16, 2.12, 2.62, 2.34, pale, pale)
	# Lumps and spalls that break its straight edges.
	for at: Vector3 in [
		Vector3(-0.44, 0.1, 0.18),
		Vector3(0.46, 0.35, 0.14),
		Vector3(0.43, 1.12, 0.12),
		Vector3(-0.39, 1.95, 0.1),
		Vector3(0.22, 2.2, 0.05),
		Vector3(-0.1, 2.42, 0.0)
	]:
		var r := rng.randf_range(0.1, 0.16)
		KIT.rock(st, m * at, Vector3(r, r * 1.5, r), pale, rng)
	# Ogham across the near edge, read from the foot up.
	var y := 0.3
	for group: int in [3, 1, 4, 2]:
		for k in range(group):
			KIT.beam(
				st, m * Vector3(-0.41, y, 0.222), m * Vector3(-0.2, y, 0.222), 0.04, YARD.NOTCH
			)
			y += 0.07
		y += 0.09
	# The cable: four turns, each lying a little across the last, and its loose end.
	for turn in range(4):
		var was := Vector3.ZERO
		for k in range(17):
			var a := TAU * k / 16.0
			var out := Vector3(cos(a) * 0.5, 0.92 + turn * 0.062, sin(a) * 0.29)
			out.x = clampf(out.x, -0.45, 0.48)
			out.z = clampf(out.z, -0.25, 0.25)
			out.y += 0.03 * sin(a * 2.0 + turn * 1.7)
			if k > 0:
				KIT.beam(st, m * was, m * out, 0.055, YARD.ROPE * (0.8 + 0.12 * (turn % 3)))
			was = out
	KIT.beam(st, m * Vector3(0.3, 0.94, 0.26), m * Vector3(0.36, 0.3, 0.33), 0.05, YARD.ROPE * 0.9)
	for k in range(3):
		var hang := Vector3(0.32 + 0.05 * k, 0.72 - 0.19 * k, 0.32)
		KIT.rock(
			st, m * hang, Vector3(0.085, 0.085, 0.075), YARD.OAK.lerp(YARD.GREY_OAK, 0.4 * k), rng
		)
	_kerb(pale)
	var mesh := st.commit()
	mesh.surface_set_material(0, m_stone)
	stone.mesh = b.save_res(mesh, "mesh_waypoint_stone")
	var ember := stone.get_parent().get_node("Ember") as Node3D
	ember.position = m * Vector3(0.01, 1.52, 0.1)


## Split flags round the way-stone, level with the ground, one long gone.
func _kerb(tone: Color) -> void:
	var flags := 11
	for k in range(flags):
		if k == 8:
			continue
		var a0 := TAU * (k + rng.randf_range(0.03, 0.1)) / flags
		var a1 := TAU * (k + rng.randf_range(0.9, 0.97)) / flags
		var near := rng.randf_range(0.9, 1.02)
		var far := rng.randf_range(1.4, 1.7)
		var top := rng.randf_range(0.05, 0.11)
		var own := tone * rng.randf_range(0.8, 1.05)
		own.a = tone.a
		var ring := []
		for q in [[a0, near], [a0, far], [(a0 + a1) * 0.5, far + 0.09], [a1, far], [a1, near]]:
			ring.append(Vector3(cos(q[0]) * q[1], top, sin(q[0]) * q[1]))
		var mid: Vector3 = (ring[0] + ring[2] + ring[4]) / 3.0
		for i in range(5):
			var p: Vector3 = ring[i]
			var e: Vector3 = ring[(i + 1) % 5]
			var down := Vector3(0, -0.4, 0)
			KIT.tri(st, mid, p, e, own, Vector3.UP)
			KIT.quad(st, p, e, e + down, p + down, own, (p + e) * 0.5 - mid)
