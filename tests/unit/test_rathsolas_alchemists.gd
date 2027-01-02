extends "res://tests/test_case.gd"
## The Solasi alchemists' hall and the head of their yard (layout landmark
## "alchemists_hall", tools/world/levels/city_alchemists.gd). The rare pack is fought right
## before it: whatever stands there keeps off the floor, and the floor stays flat.

const ZONE := "res://scenes/zones/act4/rathsolas.tscn"
const PIECE := "Props/LM_alchemists_hall"
const BUDGET := 35000
## A thing under this height (metres over the floor beside it) is stepped over.
const STEP := 0.2
## Nothing that stands may come nearer to the walkable floor than this.
const CLEAR := 0.3
## The middle of the yard, kept bare: plan place and radius.
const YARD := Vector2(104, 220)
const BARE := 4.5


func test_it_keeps_to_its_budget() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var corners := _corners(zone)
	assert_true(corners.size() > 3 * 8000, "the hall is built, %d corners" % corners.size())
	assert_true(corners.size() <= 3 * BUDGET, "%d triangles" % (corners.size() / 3))
	zone.free()


func test_nothing_stands_where_he_walks() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(zone)
	var map: RID = await _ready_map(zone)
	var seen := {}
	var worst := INF
	var where := Vector3.ZERO
	for at in _corners(zone):
		# One look for every quarter of a metre, at the highest corner there.
		var cell := Vector2i(floori(at.x * 4.0), floori(at.z * 4.0))
		if not seen.has(cell) or (seen[cell] as Vector3).y < at.y:
			seen[cell] = at
	for at: Vector3 in seen.values():
		var ground := _floor_by(map, at)
		if at.y - ground.y < STEP:
			continue
		var gap := Vector2(at.x - ground.x, at.z - ground.z).length()
		if gap < worst:
			worst = gap
			where = at
	assert_true(worst >= CLEAR, "%.2f m from the floor at %s" % [worst, where])
	zone.free()


func test_the_middle_of_the_yard_is_bare() -> void:
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var inside := 0
	for at in _corners(zone):
		if Vector2(at.x, -at.z).distance_to(YARD) < BARE:
			inside += 1
	assert_eq(inside, 0, "no piece of it lies where the pack is fought")
	zone.free()


func test_star_glass_and_fire_have_their_own_surfaces() -> void:
	## The door and the furnace burn, and star-glass has grown in the other furnace.
	var zone := (load_once(ZONE) as PackedScene).instantiate() as Node3D
	var mesh := _mesh(zone)
	var used: Array[String] = []
	for i in range(mesh.get_surface_count()):
		var mat := mesh.surface_get_material(i) as ShaderMaterial
		if mat != null:
			used.append(mat.shader.resource_path.get_file().get_basename())
	for shader: String in ["city_fire", "star_glass", "city_stone_lit"]:
		assert_true(shader in used, "%s is drawn, got %s" % [shader, used])
	zone.free()


func _mesh(zone: Node3D) -> ArrayMesh:
	var piece := zone.get_node(PIECE)
	var body := piece as MeshInstance3D
	if body == null:
		body = piece.find_children("*", "MeshInstance3D", true, false)[0]
	return body.mesh as ArrayMesh


## Every triangle corner of the landmark, in the zone's own space.
func _corners(zone: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var place := (zone.get_node(PIECE) as Node3D).transform
	for at in _mesh(zone).get_faces():
		out.append(place * at)
	return out


func _ready_map(zone: Node3D) -> RID:
	## The zone's ground joins the map a few physics frames after it enters the tree.
	var map := zone.get_world_3d().navigation_map
	var spawn := zone.get_tree().get_first_node_in_group("zone_waypoint") as Node3D
	for i in range(300):
		await tree.physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			if NavigationServer3D.map_get_closest_point(map, spawn.global_position) != Vector3.ZERO:
				break
	return map


func _floor_by(map: RID, at: Vector3) -> Vector3:
	## The walkable ground nearest to a place on the plan, whatever the place's height.
	var ground := Vector3(at.x, 0.0, at.z)
	for i in range(3):
		ground = NavigationServer3D.map_get_closest_point(map, Vector3(at.x, ground.y, at.z))
	return ground
