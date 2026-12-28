extends RefCounted
## PLACEHOLDER people for zones whose layout does not yet say how each one looks
## (World & Levels tool, not shipped): hooded figures in rough cloaks, standing, sitting
## or kneeling. hospice_folk.gd falls back to them for a town without any "look", and the
## Thorn Abbey's survivors are drawn with them. A town moves on by giving its folk and
## keepers a "look" (see hospice_folk.gd). Original work.

const RINGS := {
	# height, depth radius, width radius, forward shift
	"stand":
	[
		[0.0, 0.27, 0.33, 0.0],
		[0.4, 0.24, 0.3, 0.0],
		[0.85, 0.19, 0.26, 0.0],
		[1.2, 0.17, 0.25, 0.0],
		[1.4, 0.14, 0.23, 0.02],
		[1.5, 0.07, 0.1, 0.03]
	],
	"sit":
	[
		[0.0, 0.42, 0.44, 0.1],
		[0.2, 0.4, 0.42, 0.08],
		[0.45, 0.28, 0.34, 0.0],
		[0.7, 0.2, 0.28, -0.02],
		[0.88, 0.15, 0.24, 0.0],
		[0.97, 0.07, 0.1, 0.03]
	],
	"kneel":
	[
		[0.0, 0.44, 0.26, -0.14],
		[0.2, 0.37, 0.26, -0.1],
		[0.45, 0.24, 0.26, -0.02],
		[0.8, 0.18, 0.25, 0.04],
		[1.0, 0.15, 0.24, 0.07],
		[1.1, 0.07, 0.1, 0.1]
	],
}
const HEAD := {
	"stand": Vector2(0.05, 1.63), "sit": Vector2(0.07, 1.1), "kneel": Vector2(0.17, 1.23)
}
const CLOAKS := {
	"woad": Color(0.0775, 0.116, 0.217),
	"grey": Color(0.155, 0.155, 0.155),
	"madder": Color(0.264, 0.062, 0.0434),
	"russet": Color(0.232, 0.116, 0.062),
	"undyed": Color(0.31, 0.264, 0.194),
	"saffron": Color(0.36, 0.17, 0.055),
	"night": Color(0.0543, 0.062, 0.147),
}
const SKIN := Color(0.27, 0.16, 0.11)
const WOOD := Color(0.2, 0.14, 0.09)
## Who keeps each open service (the stash is only a chest).
const KEEPERS := {
	"story": ["undyed", "stand"],
	"smith": ["russet", "stand"],
	"vendor": ["saffron", "stand"],
	"respec": ["night", "stand"],
}
const SEGMENTS := 30
const SUB := 4

var b: Object
var rng := RandomNumberGenerator.new()


func _init(builder: Object) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 1100


func build(holder: Node) -> void:
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.95
	cloth.metallic_specular = 0.2
	b.save_res(cloth, "folk_cloth")
	for f in b.z["town"]["folk"]:
		var staff: bool = f["role"] in ["gate_watch", "gallowglass"] or rng.randf() < 0.25
		_person(holder, f, String(f["cloak"]), String(f["pose"]), cloth, staff)
	for s in b.z["town"]["services"]:
		if s["open"] and KEEPERS.has(s["service"]):
			var k: Array = KEEPERS[s["service"]]
			_person(holder, s, k[0], k[1], cloth, s["service"] == "story")


func _person(
	holder: Node, entry: Dictionary, cloak: String, pose: String, m: Material, staff: bool
) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col: Color = CLOAKS[cloak]
	_mantle(st, RINGS[pose], col)
	var head: Vector2 = HEAD[pose]
	# Hood, thrown forward over a shadowed face; a shoulder cape's worth of drape.
	_ball(st, Vector3(0, head.y + 0.01, -head.x + 0.025), Vector3(0.125, 0.165, 0.135), col * 0.9)
	_ball(st, Vector3(0, head.y - 0.02, -head.x - 0.045), Vector3(0.078, 0.108, 0.085), SKIN)
	_ball(st, Vector3(0, head.y - 0.15, -head.x + 0.03), Vector3(0.17, 0.1, 0.15), col * 0.8)
	if pose == "kneel":
		_ball(st, Vector3(0, 0.86, -0.3), Vector3(0.05, 0.08, 0.05), SKIN)
	elif pose == "stand":
		_ball(st, Vector3(0.2, 1.14, -0.17), Vector3(0.065, 0.075, 0.17), col)
		_ball(st, Vector3(0.2, 1.15, -0.34), Vector3(0.038, 0.045, 0.045), SKIN)
		if staff:
			_pole(st, Vector3(0.2, 0.0, -0.39), Vector3(0.2, 1.85, -0.34), 0.022)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	mesh.surface_set_material(0, m)
	b.save_res(mesh, "mesh_folk_%s" % entry["id"])
	var x: float = entry["pos"][0]
	var y: float = entry["pos"][1]
	var to := Vector2(entry["face"][0] - x, entry["face"][1] - y)
	var size := 0.66 if entry.get("role", "") == "child" else rng.randf_range(0.95, 1.05)
	var basis := Basis(Vector3.UP, atan2(-to.x, to.y)).scaled(Vector3.ONE * size)
	var at := Vector3(x, float(b.h_at(x, y)) - 0.01, -y)
	var shape: Shape3D = b.call("_cyl", 0.33, 1.7)
	var lift := Transform3D(Basis(), Vector3(0, 0.85, 0))
	# The collider must not be scaled, so the size sits on the mesh alone.
	var node: Node3D = b.call(
		"_prop_body",
		holder,
		String(entry["id"]),
		mesh,
		Transform3D(basis.orthonormalized(), at),
		shape,
		lift
	)
	(node.get_node("Mesh") as Node3D).scale = Vector3.ONE * size


## A long cloak: the profile rings joined smoothly, with folds that open out
## toward the hem. The person looks along -Z.
func _mantle(st: SurfaceTool, rings: Array, col: Color) -> void:
	var phase := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var top: float = rings[rings.size() - 1][0]
	var grid := []
	for i in range((rings.size() - 1) * SUB + 1):
		var k := mini(i / SUB, rings.size() - 2)
		var t := float(i) / SUB - k
		t = lerpf(t, t * t * (3.0 - 2.0 * t), 0.5)
		var a: Array = rings[k]
		var c: Array = rings[k + 1]
		var y := lerpf(a[0], c[0], t)
		var fold := 0.1 * pow(1.0 - y / top, 0.8)
		var row := []
		for j in range(SEGMENTS + 1):
			var ang := TAU * (j % SEGMENTS) / SEGMENTS
			var f: float = (
				1.0
				+ (
					fold
					* (
						sin(ang * 6.0 + phase[0])
						+ 0.6 * sin(ang * 11.0 + phase[1] + y * 2.0)
						+ 0.4 * sin(ang * 3.0 + phase[2])
					)
				)
			)
			var depth := lerpf(a[1], c[1], t) * f
			var width := lerpf(a[2], c[2], t) * f
			row.append(Vector3(width * sin(ang), y, -lerpf(a[3], c[3], t) - depth * cos(ang)))
		grid.append(row)
	_skin(st, grid, col, 0.62)


func _ball(st: SurfaceTool, c: Vector3, r: Vector3, col: Color) -> void:
	var grid := []
	for i in range(9):
		var v := -PI * 0.5 + PI * i / 8.0
		var row := []
		for j in range(13):
			var a := TAU * (j % 12) / 12.0
			row.append(c + Vector3(cos(v) * sin(a), sin(v), -cos(v) * cos(a)) * r)
		grid.append(row)
	_skin(st, grid, col, 1.0)


func _pole(st: SurfaceTool, a: Vector3, c: Vector3, r: float) -> void:
	var grid := []
	for p in [a, c]:
		var row := []
		for j in range(7):
			var ang := TAU * (j % 6) / 6.0
			row.append(p + Vector3(sin(ang), 0, -cos(ang)) * r)
		grid.append(row)
	_skin(st, grid, WOOD, 1.0)


## A smooth sheet over a grid of rings (bottom to top), a little darker at the hem.
func _skin(st: SurfaceTool, grid: Array, col: Color, hem: float) -> void:
	var rows := grid.size()
	var cols: int = grid[0].size() - 1
	var normals := []
	for i in range(rows):
		var row := []
		for j in range(cols + 1):
			var jj := j % cols
			var across: Vector3 = grid[i][(jj + 1) % cols] - grid[i][(jj - 1 + cols) % cols]
			var up: Vector3 = grid[mini(i + 1, rows - 1)][jj] - grid[maxi(i - 1, 0)][jj]
			var n := up.cross(across)
			if n.length_squared() < 1e-12:
				n = Vector3.UP if i > 0 else Vector3.DOWN
			row.append(n.normalized())
		normals.append(row)
	for i in range(rows - 1):
		for j in range(cols):
			for q in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				var ii: int = i + q[0]
				var jj: int = j + q[1]
				st.set_normal(normals[ii][jj])
				st.set_color(col * lerpf(hem, 1.0, minf(float(ii) / (rows * 0.35), 1.0)))
				st.add_vertex(grid[ii][jj])
