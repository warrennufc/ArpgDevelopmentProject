extends "res://tests/test_case.gd"
## The red warning circle lies over the ground, so that all of it can be seen
## wherever a mob stands (#267). It is measured from the drawn triangles.

const RADIUS := 1.0
const MIDDLE := Vector3(3.0, 5.0, -2.0)
## Half of the line's width in from the edge of the blow.
const ON_THE_LINE := 0.98

var world: Node3D
var ring: AttackRing


func before_each() -> void:
	world = Node3D.new()
	tree.root.add_child(world)
	ring = AttackRing.new()
	world.add_child(ring)


func after_each() -> void:
	world.free()


func test_no_part_of_the_line_is_lost_on_a_ramp() -> void:
	for degrees: float in [10.0, 40.0]:
		var ramp := _box(Vector3(20, 1, 20))
		ramp.basis = Basis(Vector3.RIGHT, deg_to_rad(degrees))
		ramp.position = MIDDLE - ramp.basis.y * 0.5
		await _check_all_ways("%d degree ramp" % degrees)
		ramp.free()


func test_no_part_of_the_line_is_lost_on_bumpy_ground() -> void:
	# Bumps 0.3 m high and 3 m apart, on 0.25 m facets.
	var bumps := func(at: Vector2) -> float: return 0.15 * sin(at.x * 2.1) * cos(at.y * 2.1)
	var faces := PackedVector3Array()
	for x in range(-20, 20):
		for z in range(-20, 20):
			for corner: Vector2i in [
				Vector2i(0, 0),
				Vector2i(1, 0),
				Vector2i(1, 1),
				Vector2i(0, 0),
				Vector2i(1, 1),
				Vector2i(0, 1)
			]:
				var at := Vector2(x + corner.x, z + corner.y) * 0.25
				faces.append(Vector3(at.x, bumps.call(at), at.y))
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	_body(shape).position = MIDDLE
	await _check_all_ways("bumps")


func test_it_reaches_downhill_from_a_real_mob_on_the_steepest_slope() -> void:
	# A round body's feet hang above a slope, most of all the wide crab's.
	for scene: String in ["melee_chaser", "shellback_crab_mob", "each_uisce_mob"]:
		var ramp := _box(Vector3(40, 1, 40))
		ramp.basis = Basis(Vector3.RIGHT, deg_to_rad(44.0))
		ramp.position = MIDDLE - ramp.basis.y * 0.5
		var mob := load("res://scenes/world/mobs/%s.tscn" % scene).instantiate() as CharacterBody3D
		mob.position = MIDDLE + Vector3.UP
		world.add_child(mob)
		for i in 60:
			await tree.physics_frame
		assert_true(mob.is_on_floor(), scene)
		for turn: float in [0.0, PI]:
			mob.rotation.y = turn
			mob._on_brain_changed(ChaserBrain.State.WINDUP)
			ring = mob._ring
			var blow: float = (
				mob.data.strike_radius if mob is MeleeChaser else _creature_radius(mob)
			)
			assert_almost_eq(_paint(&"radius"), blow, 0.001, scene)
			var strike: Vector3 = mob._strike_at
			var faces := _faces()
			for i in 40:
				var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 40)
				var at := strike + way * (blow - 0.02)
				var gap := _drawn(faces, at) - _ground(at)
				assert_almost_eq(gap, AttackRing.LIFT, 0.01, "%s, turn %.1f" % [scene, turn])
		mob.free()
		ramp.free()


func test_a_line_lies_over_every_other_rings_fill() -> void:
	var order: Array[int] = []
	var paint := ring.material_override as ShaderMaterial
	while paint:
		assert_eq(paint.get_shader_parameter(&"part"), order.size())
		order.append(paint.render_priority)
		paint = paint.next_pass as ShaderMaterial
	assert_eq(order, [0, 1, 2] as Array[int])


func test_from_above_it_covers_the_whole_circle_on_a_slope() -> void:
	# The shader measures the circle itself, from the node's place. The mesh has to lie
	# under all of it: the red, the outer dark edge and its soft pixel.
	var ramp := _box(Vector3(20, 1, 20))
	ramp.basis = Basis(Vector3.BACK, deg_to_rad(25.0))
	ramp.position = MIDDLE
	await _settle()
	for radius: float in [1.0, 1.3, 2.5]:
		ring.warn(MIDDLE, MIDDLE, radius, 0.6, AttackRing.Style.NORMAL)
		var middle := ring.global_position
		assert_almost_eq(Vector2(middle.x, middle.z), Vector2(MIDDLE.x, MIDDLE.z), 0.0001)
		assert_almost_eq(_paint(&"radius"), radius, 0.0001)
		var least := radius + AttackRing.EDGE_WIDTH + 0.01
		assert_true(_narrowest(_faces()) > least, "%.1f m: all of it is covered" % radius)


func test_it_lies_ready_behind_raised_stones() -> void:
	# The camera looks past a stone's top at ground further off, and the circle is
	# painted on the stone only where the mesh lies under that ground.
	_box(Vector3(20, 1, 20)).position = MIDDLE + Vector3.DOWN * 0.5
	await _settle()
	var camera := IsometricCamera.new()
	var past := AttackRing.TALLEST / tan(deg_to_rad(camera.pitch_degrees))
	camera.free()
	for radius: float in [1.0, 2.5]:
		ring.warn(MIDDLE, MIDDLE, radius, 0.6)
		assert_true(_narrowest(_faces()) > radius + AttackRing.EDGE_WIDTH + past)
	assert_almost_eq(_paint(&"tallest") + AttackRing.LIFT, 0.25, 0.0001, "Design's limit")


## How far the ring's mesh reaches from the circle's middle where it reaches least.
func _narrowest(faces: Array[PackedVector3Array]) -> float:
	var least := INF
	for i in 200:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 200)
		var out := 0.5
		while _drawn(faces, MIDDLE + way * (out + 0.01)) > -INF:
			out += 0.01
		least = minf(least, out)
	return least


func test_on_a_flat_floor_it_is_flat() -> void:
	_box(Vector3(20, 1, 20)).position = MIDDLE + Vector3.DOWN * 0.5
	await _settle()
	ring.warn(MIDDLE, MIDDLE, RADIUS, 0.6)
	for face in _faces():
		for corner in face:
			assert_almost_eq(corner.y, MIDDLE.y + AttackRing.LIFT, 0.001)


func test_past_a_ledge_or_at_a_wall_it_stays_level() -> void:
	# The ground ends 0.5 m to the right of the middle. Beyond it lies nothing, a
	# lower floor in reach, a wall or a cliff too steep to stand on.
	_box(Vector3(10, 1, 20)).position = MIDDLE + Vector3(-4.5, -0.5, 0.0)
	await _check_level()
	var beyond := _box(Vector3(10, 1, 20))
	for height: float in [-1.0, -0.6, 0.6, 1.0]:
		beyond.position = MIDDLE + Vector3(5.5, height - 0.5, 0.0)
		await _check_level()
	beyond.basis = Basis(Vector3.BACK, deg_to_rad(70.0))
	beyond.position = MIDDLE + Vector3(0.5, 0.0, 0.0) - beyond.basis.y * 0.5
	await _check_level()


func test_a_mob_at_a_ledge_warns_at_its_own_height() -> void:
	# The circle's middle is over the lower floor, but its near side isn't.
	_box(Vector3(10, 1, 20)).position = MIDDLE + Vector3(-4.0, -0.5, 0.0)
	_box(Vector3(10, 1, 20)).position = MIDDLE + Vector3(6.0, -1.8, 0.0)
	await _settle()
	ring.warn(MIDDLE, MIDDLE + Vector3.RIGHT * 1.4, RADIUS, 0.6)
	for face in _faces():
		for corner in face:
			assert_almost_eq(corner.y, MIDDLE.y + AttackRing.LIFT, 0.001)


func test_it_climbs_a_stair() -> void:
	_box(Vector3(20, 1, 20)).position = MIDDLE + Vector3.DOWN * 0.5
	_box(Vector3(10, 1, 20)).position = MIDDLE + Vector3(5.5, -0.3, 0.0)
	await _settle()
	ring.warn(MIDDLE, MIDDLE, RADIUS, 0.6)
	var on_top := _drawn(_faces(), MIDDLE + Vector3.RIGHT * ON_THE_LINE)
	assert_almost_eq(on_top, MIDDLE.y + 0.2 + AttackRing.LIFT, 0.001)


func _check_level() -> void:
	await _settle()
	ring.warn(MIDDLE, MIDDLE, RADIUS, 0.6)
	for face in _faces():
		for corner in face:
			assert_almost_eq(corner.y, MIDDLE.y + AttackRing.LIFT, 0.001)


func test_bodies_never_lift_it() -> void:
	_box(Vector3(20, 1, 20)).position = MIDDLE + Vector3.DOWN * 0.5
	for layer: int in [2, 4]:
		# Low enough that the circle would climb it if it were ground.
		var body := _box(Vector3(1.0, 0.2, 1.0))
		body.collision_layer = layer
		body.position = MIDDLE + Vector3(0.5, 0.1, 0.0)
	await _settle()
	ring.warn(MIDDLE, MIDDLE, RADIUS, 0.6)
	for face in _faces():
		for corner in face:
			assert_almost_eq(corner.y, MIDDLE.y + AttackRing.LIFT, 0.001)


func test_the_fill_meets_the_line_when_the_time_is_up() -> void:
	_box(Vector3(20, 1, 20)).position = MIDDLE + Vector3.DOWN * 0.5
	await _settle()
	ring.warn(MIDDLE, MIDDLE, RADIUS, 0.6)
	ring.set_process(false)
	for step: Array in [[0.0, 0.0], [0.3, 0.5], [0.3, 1.0], [0.3, 1.0]]:
		ring._process(step[0])
		assert_almost_eq(_paint(&"share"), step[1], 0.001)


## Warns with the circle 1.4 m ahead, facing eight ways, and measures the line
## against the ground right under it.
func _check_all_ways(label: String) -> void:
	await _settle()
	for way in 8:
		var ahead := Vector3.BACK.rotated(Vector3.UP, way * TAU / 8) * 1.4
		# The mob stands on the ground; the circle starts at its feet's height.
		var feet := Vector3(MIDDLE.x, _ground(MIDDLE), MIDDLE.z)
		ring.warn(feet, feet + ahead, RADIUS, 0.6, AttackRing.Style.NORMAL)
		var faces := _faces()
		var lowest := INF
		var highest := -INF
		for i in 100:
			var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 100) * ON_THE_LINE
			var at := MIDDLE + ahead + out
			var gap := _drawn(faces, at) - _ground(at)
			lowest = minf(lowest, gap)
			highest = maxf(highest, gap)
		var measured := "%s, way %d: %.3f to %.3f m" % [label, way, lowest, highest]
		assert_true(lowest > 0.0, measured + ", part of the line is under the ground")
		assert_true(highest <= 0.06, measured + ", part of the line floats")


func _creature_radius(mob: CharacterBody3D) -> float:
	return (mob as CreatureMob).creature.data.find_move(&"attack").strike_radius


func _settle() -> void:
	await tree.physics_frame
	await tree.physics_frame


func _box(size: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return _body(shape)


func _body(shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	var holder := CollisionShape3D.new()
	holder.shape = shape
	body.add_child(holder)
	world.add_child(body)
	return body


func _ground(at: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 4, at + Vector3.DOWN * 4, 1)
	return world.get_world_3d().direct_space_state.intersect_ray(ray)["position"].y


## The ring's triangles where they are drawn, three corners each.
func _faces() -> Array[PackedVector3Array]:
	var faces: Array[PackedVector3Array] = []
	var parts: Array[Node] = [ring]
	parts.append_array(ring.get_children())
	for part: Node in parts:
		if part is MeshInstance3D:
			var place := (part as MeshInstance3D).global_transform
			var corners := place * (part as MeshInstance3D).mesh.get_faces()
			for i in range(0, corners.size(), 3):
				faces.append(corners.slice(i, i + 3))
	return faces


## The height of the drawn ring over or under a place.
func _drawn(faces: Array[PackedVector3Array], at: Vector3) -> float:
	var top := -INF
	for face in faces:
		var from := Vector3(at.x, 50.0, at.z)
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			from, Vector3.DOWN, face[0], face[1], face[2]
		)
		if hit != null:
			top = maxf(top, (hit as Vector3).y)
	return top


func _paint(parameter: StringName) -> float:
	return (ring.material_override as ShaderMaterial).get_shader_parameter(parameter)
