extends "res://tests/test_case.gd"
## A walled field with its own walking map, for the tests of click to move round
## corners (spec 0001, "Click to move finds its way"). Real player, real ticks.

const TICK_RATES: Array[int] = [60, 120]
const CLICK := Player.ControlScheme.CLICK_TO_MOVE
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
const WALL_HEIGHT := 2.0
## As tools/world/levels/build_zone.gd bakes the zones.
const MARGIN := 0.5
const HALF := 14.0

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


## Puts the hero at the origin of a field with these convex walls, seen from above
## as x and z, and waits for its map.
func open_field(hz: int, walls: Array[PackedVector2Array], mapped := true) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, CLICK, hz)
	var source := NavigationMeshSourceGeometryData3D.new()
	var floor_faces := PackedVector3Array()
	for corner: Vector2 in [
		Vector2(-1, -1),
		Vector2(1, -1),
		Vector2(1, 1),
		Vector2(-1, -1),
		Vector2(1, 1),
		Vector2(-1, 1)
	]:
		floor_faces.append(Vector3(corner.x, 0, corner.y) * HALF)
	source.add_faces(floor_faces, Transform3D.IDENTITY)
	for wall in walls:
		_build(wall)
		var outline := PackedVector3Array()
		for corner in wall:
			outline.append(Vector3(corner.x, 0, corner.y))
		source.add_projected_obstruction(outline, -0.5, WALL_HEIGHT, false)
	if mapped:
		await _map(source)
	stage.aim_at(Vector3(0, 0, -5))
	await stage.settle()
	return stage.player


func box(x0: float, z0: float, x1: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])


## A quick click on the ground. Returns on the tick that reads it.
func click(at: Vector3) -> void:
	stage.aim_at(at)
	stage.mouse(true)
	await stage.ticks(1)
	stage.mouse(false)


func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func gap(at: Vector3) -> float:
	return flat(stage.player.global_position - at).length()


func life(mob: Node) -> float:
	return (mob.get_node("Health") as Health).life


func _build(wall: PackedVector2Array) -> void:
	var points := PackedVector3Array()
	for corner in wall:
		points.append(Vector3(corner.x, 0, corner.y))
		points.append(Vector3(corner.x, WALL_HEIGHT, corner.y))
	var prism := ConvexPolygonShape3D.new()
	prism.points = points
	var shape := CollisionShape3D.new()
	shape.shape = prism
	var body := StaticBody3D.new()
	body.add_child(shape)
	stage.add_child(body)


func _map(source: NavigationMeshSourceGeometryData3D) -> void:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.agent_radius = MARGIN
	mesh.agent_height = 2.0
	mesh.agent_max_climb = 0.25
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	stage.add_child(region)
	var map := region.get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			var owner := NavigationServer3D.map_get_closest_point_owner(map, Vector3.ZERO)
			if Player.is_live_region(map, owner) and owner == region.get_rid():
				return
		await tree.physics_frame
	fail("the field never joined the navigation map")
