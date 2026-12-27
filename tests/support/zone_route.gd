class_name ZoneRoute
extends RefCounted
## The way through a zone, measured on its baked navmesh, for the zone smoke tests
## (tests/unit/test_zone_*.gd).

## How near its goal a path must end to count as getting there, in metres.
const REACHED := 0.1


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
