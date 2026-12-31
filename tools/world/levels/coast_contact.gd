extends RefCounted
## Contact shade for the Act 1 coast (World & Levels tool, not shipped): soft
## dark pools where stones, wreckage and landmarks meet the ground. Called by
## coast_light.gd once the props stand, and read off their meshes, so it follows
## any change to the layout or the dressing. Original work.

const SHADE_SHADER := preload("res://assets/shaders/world/contact_shade.gdshader")
## Scattered pieces that sit on the ground (grasses are left to SSAO).
const SCATTER := ["FieldStones", "Cobbles", "Driftwood", "Wrack", "BasaltColumns", "Gorse"]
## Metres above the ground within which a prop counts as touching it.
const TOUCH := 0.45
const CELL := 0.9
## Basalt columns merged into one mesh run on down into the ground, further on a slope.
const ROCK_FOOT := 1.2

var b: Object
## How dark the pools are, how far they reach past a prop's foot (times its size, plus
## metres). A zone with many small things on pale ground wants less, or each sits in soot.
var strength := 0.5
var reach := 1.4
var margin := 0.3


func build(builder: Object) -> void:
	b = builder
	var spots: Array[Transform3D] = []
	for node in b.zroot.get_node("Foliage").get_children():
		var mmi := node as MultiMeshInstance3D
		if mmi != null and String(mmi.name).get_slice("_", 0) in SCATTER:
			_under_scatter(mmi.multimesh, spots)
		var rock := node as MeshInstance3D
		if rock != null and String(rock.name).begins_with("BasaltRock"):
			_under_mesh(rock.mesh, rock.transform, ROCK_FOOT, spots)
	for node in b.zroot.get_node("Props").get_children():
		var prop := node as Node3D
		if prop != null and prop.visible and prop.has_node("Mesh"):
			_under_mesh(
				(prop.get_node("Mesh") as MeshInstance3D).mesh, prop.transform, TOUCH, spots
			)
	var m := ShaderMaterial.new()
	m.shader = SHADE_SHADER
	m.render_priority = -1
	m.set_shader_parameter("strength", strength)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.orientation = PlaneMesh.FACE_Y
	q.material = m
	b.save_res(q, "contact_shade")
	var holder: Node = b.add(b.zroot, Node3D.new(), "ContactShade")
	b.call("_scatter", holder, "Contact", q, spots, false)
	print("contact shade: %d pools" % spots.size())


func _under_scatter(mm: MultiMesh, spots: Array[Transform3D]) -> void:
	var box := mm.mesh.get_aabb()
	for i in range(mm.instance_count):
		var t := mm.get_instance_transform(i)
		var mid := t * box.get_center()
		var sx := t.basis.x.length() * box.size.x
		var sz := t.basis.z.length() * box.size.z
		_add(spots, mid.x, mid.z, t.basis.x, Vector2(sx, sz) * 1.35)


func _under_mesh(mesh: Mesh, place: Transform3D, touch: float, spots: Array[Transform3D]) -> void:
	## One disc per grid cell in which the mesh comes down to the ground.
	var cells := {}
	for s in range(mesh.get_surface_count()):
		var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var p := place * v
			if absf(p.y - float(b.h_at(p.x, -p.z))) > touch:
				continue
			var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			var at := Vector2(p.x, p.z)
			var foot: Rect2 = cells.get(key, Rect2(at, Vector2.ZERO))
			cells[key] = foot.expand(at)
	for key: Vector2i in cells:
		var foot: Rect2 = cells[key]
		var mid := foot.get_center()
		# Thin things (an oar, a rope) get a small smudge, a hull a broad one.
		_add(spots, mid.x, mid.y, Vector3.RIGHT, foot.size * reach + Vector2.ONE * margin)


func _add(spots: Array[Transform3D], x: float, z: float, along: Vector3, size: Vector2) -> void:
	var h: float = b.h_at(x, -z)
	if float(b.field_at(b.sd_pool, x, -z)) < 0.3:
		return  # standing in water
	var slope_x: float = float(b.h_at(x + 0.5, -z)) - float(b.h_at(x - 0.5, -z))
	var slope_z: float = float(b.h_at(x, -z - 0.5)) - float(b.h_at(x, -z + 0.5))
	var up := Vector3(-slope_x, 1.0, -slope_z).normalized()
	var fwd := along.cross(up).normalized()
	var side := up.cross(fwd).normalized()
	var basis := Basis(side * size.x, up, fwd * -size.y)
	spots.append(Transform3D(basis, Vector3(x, h + 0.03, z)))
