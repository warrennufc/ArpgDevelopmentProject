class_name ZoneRoute
extends RefCounted
## The way through a zone, measured on its baked navmesh, for the zone smoke tests
## (tests/unit/test_zone_*.gd).

## How near its goal a path must end to count as getting there, in metres.
const REACHED := 0.1
## The hero's collision capsule (scenes/player/player.tscn): radius and height.
const BODY := Vector2(0.4, 1.8)


static func walk(map: RID, from: Vector3, to: Vector3) -> float:
	## Walking distance over the navmesh, or -1 if the path does not reach `to`.
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.size() < 2:
		return -1.0
	var end := path[path.size() - 1]
	if Vector2(end.x, end.z).distance_to(Vector2(to.x, to.z)) > 2.0:
		return -1.0
	var length := 0.0
	for i in range(path.size() - 1):
		length += path[i].distance_to(path[i + 1])
	return length


static func stations(map: RID, from: Vector3, to: Vector3, step: float) -> PackedVector3Array:
	## Points every `step` metres along the walk, the start and the end among them.
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	var out := PackedVector3Array()
	var gone := 0.0
	for i in range(path.size() - 1):
		var leg := path[i].distance_to(path[i + 1])
		while out.size() * step < gone + leg:
			out.append(path[i].move_toward(path[i + 1], out.size() * step - gone))
		gone += leg
	if path.size() > 1:
		out.append(path[path.size() - 1])
	return out


static func deepest_dead_end(zone: Node3D, map: RID, from: Vector3, to: Vector3) -> Array:
	## Every scrap of walkable ground, with or without a pack on it, so an empty
	## side branch is caught as well: [metres off the route, where].
	var route := walk(map, from, to)
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var worst := [0.0, Vector3.ZERO]
	for i in range(nav.get_polygon_count()):
		var centre := Vector3.ZERO
		var poly := nav.get_polygon(i)
		for v in poly:
			centre += verts[v] / poly.size()
		var there := walk(map, from, centre)
		var onward := walk(map, centre, to)
		if there < 0.0 or onward < 0.0:
			continue
		var detour := (there + onward - route) * 0.5
		if detour > worst[0]:
			worst = [detour, centre]
	return worst


static func closed_in_ground(zone: Node3D, map: RID, from: Vector3) -> Array[Vector3]:
	## Scraps of navmesh that no path reaches: click-to-move can go to one from
	## nowhere, and a prop has usually closed it in.
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var out: Array[Vector3] = []
	for i in range(nav.get_polygon_count()):
		var centre := Vector3.ZERO
		var poly := nav.get_polygon(i)
		for v in poly:
			centre += verts[v] / poly.size()
		var path := NavigationServer3D.map_get_path(map, from, centre, true)
		var end := path[path.size() - 1] if path.size() > 0 else Vector3.INF
		if Vector2(end.x, end.z).distance_to(Vector2(centre.x, centre.z)) > REACHED:
			out.append(centre)
	return out


static func hero_body(zone: Node3D) -> CharacterBody3D:
	## A body the size of the hero, to walk about a zone in a test.
	var capsule := CapsuleShape3D.new()
	capsule.radius = BODY.x
	capsule.height = BODY.y
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = BODY.y * 0.5
	var body := CharacterBody3D.new()
	body.add_child(shape)
	zone.add_child(body)
	return body


static func where_he_sticks(zone: Node3D, map: RID, from: Vector3, to: Vector3) -> String:
	## Walks a body along the shortest way, as click to move does. Says where it walks on
	## the spot and against what, or "" if it arrives: a navmesh that ignores a prop or a
	## rail sends the hero, and every mob, straight into it. Wait two physics frames after
	## loading the zone, or nothing is solid yet.
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	if path.size() < 2 or path[path.size() - 1].distance_to(to) > 2.0:
		return "no path leads there"
	var body := hero_body(zone)
	body.global_position = from + Vector3.UP * 0.1
	var still := 0
	var left := int(walk(map, from, to) / 0.1 * 3.0) + 600  # or a jitter would never end
	var corner := 1
	var step := body.get_physics_process_delta_time()
	while corner < path.size() and still < 60 and left > 0:
		left -= 1
		var ahead := (path[corner] - body.global_position) * Vector3(1, 0, 1)
		if ahead.length() < (0.25 if corner == path.size() - 1 else 0.15):
			corner += 1
			continue
		var was := body.global_position
		body.velocity = ahead.normalized() * minf(6.0, ahead.length() / step) + Vector3.DOWN * 4.0
		body.move_and_slide()
		var moved := (body.global_position - was) * Vector3(1, 0, 1)
		still = still + 1 if moved.length() < 0.01 else 0
	var out := ""
	if corner < path.size():
		var hits := body.get_slide_collision_count()
		var what := []
		for i in range(hits):
			what.append(String((body.get_slide_collision(i).get_collider() as Node).name))
		out = "%s against %s" % [body.global_position.snapped(Vector3.ONE * 0.1), what]
	elif absf(body.global_position.y - path[path.size() - 1].y) > 2.0:
		out = "%s, through the ground" % body.global_position
	body.free()
	return out


static func holes_in_the_rims(zone: Node3D, map: RID, layout: Dictionary) -> Array[Vector2]:
	## Plan spots on the shore from which the hero can walk on into a pool, tried every
	## quarter metre round each circle of water that has walkable ground beside it. Only
	## Vector2.INF if there was no such shore to try, so an empty answer means it held.
	var body := hero_body(zone)
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var ground := zone.get_node("Collision/Ground") as CollisionObject3D
	body.add_collision_exception_with(ground)
	var out: Array[Vector2] = []
	var tried := 0
	var circles := []
	for pool in layout["pools"]:
		circles.append_array(pool["circles"])
	for c: Array in circles:
		var middle := Vector2(c[0], c[1])
		for i in range(int(TAU * float(c[2]) / 0.25)):
			var inward := -Vector2.from_angle(i * 0.25 / float(c[2]))
			var at := middle - inward * (float(c[2]) + 0.45)
			var shore := NavigationServer3D.map_get_closest_point(map, Vector3(at.x, 0, -at.y))
			var on_deck := _deck_gap(layout, at) < 0.0
			if on_deck or Vector2(shore.x, -shore.z).distance_to(at) > 1.2:
				continue
			if circles.any(
				func(o: Array) -> bool:
					return o != c and at.distance_to(Vector2(o[0], o[1])) < float(o[2]) + 0.4
			):
				continue
			tried += 1
			# From where he can stand: a spot by the water may lie past the zone's own edge.
			body.global_position = shore
			var ahead := middle - Vector2(shore.x, -shore.z)
			ahead = ahead.normalized() * 6.0
			body.velocity = Vector3(ahead.x, 0, -ahead.y)
			for k in range(60):
				body.move_and_slide()
				var now := Vector2(body.global_position.x, -body.global_position.z)
				if now.distance_to(middle) < float(c[2]) - 0.7 and _deck_gap(layout, now) > 0.3:
					out.append(at.snapped(Vector2.ONE * 0.1))
					break
	body.free()
	if tried == 0:
		out.append(Vector2.INF)
	return out


static func _deck_gap(layout: Dictionary, at: Vector2) -> float:
	## Metres from a plan spot to the nearest togher's edge; below zero on its planks.
	var best := INF
	for t in layout.get("togher", []):
		var near := Geometry2D.get_closest_point_to_segment(
			at, Vector2(t["from"][0], t["from"][1]), Vector2(t["to"][0], t["to"][1])
		)
		best = minf(best, near.distance_to(at) - float(t["width"]) * 0.5)
	return best
