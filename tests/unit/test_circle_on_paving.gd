extends "res://tests/test_case.gd"
## The red attack circle shows on paving up to AttackRing.TALLEST above the ground that
## the feet feel (#444). This holds every zone to it: where a pack waits, no flagstones,
## boards or steps stand so high that they would hide the circle again.
## Tests draw nothing, so it measures the stones themselves, round one circle per pack.

## How many places on the outline are measured, and how many of 10 may lie too deep.
const PLACES := 40
const MAY_HIDE := 0.1
## Up to here, in metres, a level top is paving. Higher up it is a table or a wall:
## nobody takes that for the ground, and it may stand in front of the circle.
const HIGHEST_STEP := 0.6
const LEVEL := 0.8
## Looked at in the game and fine: boulders, not paving, stand at the circle's side.
const BOULDERS := {"wrack_mothers_lair.tscn p12_causeway_seal": 0.2}

var _solid := {}


func test_no_paving_hides_the_circle_in_act_1() -> void:
	await _check_act("act1")


func test_no_paving_hides_the_circle_in_act_2() -> void:
	await _check_act("act2")


func test_no_paving_hides_the_circle_in_act_3() -> void:
	await _check_act("act3")


func test_no_paving_hides_the_circle_in_act_4() -> void:
	await _check_act("act4")


func test_it_finds_stones_that_are_too_tall() -> void:
	var zone := Node3D.new()
	tree.root.add_child(zone)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	var body := StaticBody3D.new()
	body.add_child(floor_shape)
	zone.add_child(body)
	var stone := MeshInstance3D.new()
	stone.mesh = BoxMesh.new()
	zone.add_child(stone)
	await tree.physics_frame
	await tree.physics_frame
	for look: Array in [[0.2, false], [0.3, true], [0.5, true], [1.5, false]]:
		(stone.mesh as BoxMesh).size = Vector3(3.0, look[0] * 2.0, 3.0)
		_solid.clear()
		assert_eq(_hidden(zone, Vector3.ZERO) > MAY_HIDE, look[1], "%.1f m high" % look[0])
	zone.free()


func _check_act(act: String) -> void:
	var fights := 0
	for file in DirAccess.get_files_at("res://scenes/zones/" + act):
		if not file.ends_with(".tscn"):
			continue
		var zone := (load("res://scenes/zones/%s/%s" % [act, file]) as PackedScene).instantiate()
		tree.root.add_child(zone)
		await tree.physics_frame
		await tree.physics_frame
		_solid.clear()
		for pack: Node3D in zone.get_node("Markers/Packs").get_children():
			var share := _hidden(zone, pack.global_position)
			fights += 1
			var fight := "%s %s" % [file, pack.name]
			var limit: float = BOULDERS.get(fight, MAY_HIDE)
			assert_true(share <= limit, "%s: %.0f%% hidden" % [fight, share * 100])
		zone.free()
	assert_true(fights > 20, "%s: %d fights measured" % [act, fights])


## The share of a circle's outline round [param at] that lies too deep under paving.
func _hidden(zone: Node3D, at: Vector3) -> float:
	var near := _near(zone, AABB(at - Vector3(1.1, 2.0, 1.1), Vector3(2.2, 4.0, 2.2)))
	var space := zone.get_world_3d().direct_space_state
	var hidden := 0
	for i in PLACES:
		var place := at + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / PLACES)
		var ray := PhysicsRayQueryParameters3D.create(
			place + Vector3.UP * 1.5, place + Vector3.DOWN * 2.0, AttackRing.WORLD
		)
		var ground := space.intersect_ray(ray)
		if ground and _paving(near, ground["position"]) > AttackRing.TALLEST:
			hidden += 1
	return float(hidden) / PLACES


## How high the highest level top of up to HIGHEST_STEP stands over [param ground].
func _paving(near: Array[Array], ground: Vector3) -> float:
	var highest := 0.0
	var from := ground + Vector3.UP * HIGHEST_STEP
	for piece: Array in near:
		var into: Transform3D = piece[1]
		var hit := (piece[0] as TriangleMesh).intersect_ray(into * from, into.basis * Vector3.DOWN)
		if hit.is_empty():
			continue
		var place := into.affine_inverse() * (hit["position"] as Vector3)
		var up := (into.basis.transposed() * (hit["normal"] as Vector3)).normalized()
		if absf(up.y) > LEVEL:
			highest = maxf(highest, place.y - ground.y)
	return highest


## Everything drawn that reaches into [param box]: its triangles, and the way into them.
func _near(zone: Node3D, box: AABB) -> Array[Array]:
	var found: Array[Array] = []
	for part: MeshInstance3D in zone.find_children("*", "MeshInstance3D", true, false):
		if part.mesh and not _see_through(part.get_active_material(0)):
			_add(found, part.mesh, part.global_transform, box)
	for part: MultiMeshInstance3D in zone.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := part.multimesh.mesh
		if _see_through(
			part.material_override if part.material_override else mesh.surface_get_material(0)
		):
			continue
		for i in part.multimesh.instance_count:
			var place := part.global_transform * MultiMeshPlaces.transform_of(part.multimesh, i)
			_add(found, mesh, place, box)
	return found


func _add(found: Array[Array], mesh: Mesh, place: Transform3D, box: AABB) -> void:
	if not (place * mesh.get_aabb()).intersects(box):
		return
	if not _solid.has(mesh):
		_solid[mesh] = mesh.generate_triangle_mesh()
	if _solid[mesh] != null:
		found.append([_solid[mesh], place.affine_inverse()])


## Mist, water and flames are not in the picture's depth: nothing is painted on them,
## and the circle shows through them.
func _see_through(paint: Material) -> bool:
	if paint is BaseMaterial3D:
		return (paint as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
	if paint is ShaderMaterial:
		return RegEx.create_from_string("\\bALPHA\\s*[*+-]?=").search(paint.shader.code) != null
	return false
