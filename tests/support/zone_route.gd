class_name ZoneRoute
extends RefCounted
## The way through a zone, measured on its baked navmesh, for the zone smoke tests
## (tests/unit/test_zone_*.gd).

## How near its goal a path must end to count as getting there, in metres.
const REACHED := 0.1
## The hero's collision capsule (scenes/player/player.tscn): radius and height.
const BODY := Vector2(0.4, 1.8)
## This far outside the layout's floor, or into its water, in metres, he has got out.
const OUT := 0.7
## Or this far below the walkable ground: off a ledge or a bridge.
const FALL := 1.5
## A gap he finds without trying, in metres: his own width and a hand to either side.
const ELBOW := 1.1
const POCKET_GRID := 0.35
const ISLAND := 30.0
## How far past the floor's drawn edge tight_pockets still looks, in metres.
const RIM := 0.2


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


static func ground_inside_solids(zone: Node3D) -> Array[String]:
	## Spots, half a metre apart, where the navmesh runs on inside something solid: a path
	## there leads the hero into the stone, and whoever is put there may come out on the
	## wrong side of it (#273). The thin edge walls don't count, nor does
	## anything lower than 0.7 m, such as a bench. Wait two physics frames
	## after loading the zone.
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var slim := CylinderShape3D.new()  # well inside the hero: a brush with a corner is no fault
	slim.radius = 0.1
	slim.height = 0.8
	var look := PhysicsShapeQueryParameters3D.new()
	look.shape = slim
	var space := zone.get_world_3d().direct_space_state
	var out: Array[String] = []
	for i in range(nav.get_polygon_count()):
		var poly := nav.get_polygon(i)
		for k in range(1, poly.size() - 1):
			var a := verts[poly[0]]
			var b := verts[poly[k]]
			var c := verts[poly[k + 1]]
			var n := maxi(1, ceili(maxf(a.distance_to(b), a.distance_to(c)) / 0.5))
			for u in range(n + 1):
				for v in range(n + 1 - u):
					var at := a + (b - a) * u / n + (c - a) * v / n
					# From 0.7 m up: clear of a kerb, a step and the slope of the ground.
					look.transform.origin = at + Vector3.UP * 1.1
					for hit in space.intersect_shape(look, 4):
						var solid := hit["collider"] as Node
						if not solid.name in [&"Ground", &"PoolWalls"]:
							out.append("%s in %s" % [at.snapped(Vector3.ONE * 0.1), solid.name])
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
		# Down only off the floor, as the player does: pressed into the ground all the time,
		# he wedges at the foot of a bank that the real hero slides along.
		var down := 0.0 if body.is_on_floor() else 4.0
		body.velocity = ahead.normalized() * minf(6.0, ahead.length() / step) + Vector3.DOWN * down
		GroundSlide.move(body)  # as the hero and the mobs move: bare, it freezes at corners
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
			# Down a plumb line, as the floor may lie far above or below zero.
			var shore := NavigationServer3D.map_get_closest_point_to_segment(
				map, Vector3(at.x, 60, -at.y), Vector3(at.x, -60, -at.y)
			)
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


static func faults_underfoot(zone: Node3D, map: RID, layout: Dictionary) -> Array[String]:
	## Everything wrong with the ground of a zone, in words: he sticks on the way to the
	## exit or back, or to a pack, the waypoint or a keeper, he can walk into the water,
	## or he can walk off the ground.
	var spawn := (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var region := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var ready := false
	for i in range(300):  # the map may still hold the last test's zone for a frame or two
		await zone.get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			continue
		ready = NavigationServer3D.map_get_closest_point_owner(map, spawn) == region
		if ready:
			break
	if not ready:
		return ["the zone's navmesh never joined the map"]
	for i in range(2):
		await zone.get_tree().physics_frame  # or nothing is solid yet
	var way_out := (zone.get_node("Markers/Exit") as Node3D).global_position
	var legs := [["exit", spawn, way_out], ["entrance", way_out, spawn]]
	var stops: Array[Node] = [zone.get_node("Markers/Waypoint")]
	for group in ["Markers/Packs", "Markers/Services"]:
		if zone.has_node(group):
			stops.append_array(zone.get_node(group).get_children())
	var here := spawn
	for stop: Node3D in stops:
		# The ground beside it: an ambusher waits in the water, a keeper behind a stall.
		var there := NavigationServer3D.map_get_closest_point(map, stop.global_position)
		legs.append([stop.name, here, there])
		here = there
	var out: Array[String] = []
	for leg: Array in legs:
		var stuck := where_he_sticks(zone, map, leg[1], leg[2])
		if stuck != "":
			out.append("on the way to %s he sticks at %s" % [leg[0], stuck])
	if not (layout["pools"] as Array).is_empty():
		var holes := holes_in_the_rims(zone, map, layout)
		if not holes.is_empty():
			out.append(
				"he can walk into the water at %d spots: %s" % [holes.size(), holes.slice(0, 5)]
			)
	var off := ways_off_the_ground(zone, map, layout)
	if not off.is_empty():
		out.append("he can leave the ground at %d spots: %s" % [off.size(), off.slice(0, 5)])
	return out


static func ways_off_the_ground(zone: Node3D, map: RID, layout: Dictionary) -> Array[Vector3]:
	## Spots at the rim of the walkable ground from which the hero can push on out of it:
	## into water, off a bridge, over a cliff or up a bank. Tried every half metre round the
	## navmesh, out toward its far side, with gravity. Only Vector3.INF if there was no rim.
	var nav := (zone.get_node("NavigationRegion3D") as NavigationRegion3D).navigation_mesh
	var verts := nav.get_vertices()
	var sides := {}  # an edge that only one polygon has is the rim
	for i in range(nav.get_polygon_count()):
		var poly := nav.get_polygon(i)
		for k in range(poly.size()):
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var id := Vector2i(mini(a, b), maxi(a, b))
			sides[id] = null if sides.has(id) else [a, b, poly]
	var body := hero_body(zone)
	var out: Array[Vector3] = []
	var tried := 0
	for id: Vector2i in sides:
		if sides[id] == null:
			continue
		var from := verts[sides[id][0]]
		var to := verts[sides[id][1]]
		var middle := Vector3.ZERO
		for v in sides[id][2]:
			middle += verts[v] / (sides[id][2] as PackedInt32Array).size()
		var away := ((to - from) * Vector3(1, 0, 1)).cross(Vector3.UP).normalized()
		if away.dot(from - middle) < 0.0:
			away = -away
		var tries := maxi(1, roundi(from.distance_to(to) / 0.5))
		for k in range(tries):
			tried += 1
			var at := from.lerp(to, (k + 0.5) / tries)
			for turn: float in [0.0, -PI / 4.0, PI / 4.0]:
				if _leaves(body, map, layout, at, away.rotated(Vector3.UP, turn)):
					out.append(at.snapped(Vector3.ONE * 0.1))
					break
	body.free()
	if tried == 0:
		out.append(Vector3.INF)
	return out


static func _leaves(
	body: CharacterBody3D, map: RID, layout: Dictionary, at: Vector3, away: Vector3
) -> bool:
	## True if a hero who pushes `away` from here ends up off the walkable ground.
	var chest := at + Vector3.UP * 0.9
	var look := PhysicsRayQueryParameters3D.create(chest, chest + away * 2.0, body.collision_mask)
	var wall := body.get_world_3d().direct_space_state.intersect_ray(look)
	if not wall.is_empty() and (wall["collider"] as Node).name == &"PoolWalls":
		return false  # an edge wall right there: no need to walk into it, which is slow
	body.global_position = at + Vector3.UP * 0.1
	# In long strides: the move is swept, so he cannot jump through a wall.
	for i in range(14):
		var was := body.global_position
		body.velocity = (away * 0.35 + Vector3.DOWN * 0.35) / body.get_physics_process_delta_time()
		body.move_and_slide()
		if body.global_position.distance_to(was) < 0.02:
			break  # something holds him
	var now := body.global_position
	var near := NavigationServer3D.map_get_closest_point(map, now)
	return now.y < near.y - FALL or _metres_out(layout, Vector2(now.x, -now.z)) > OUT


static func tight_pockets(zone: Node3D, layout: Dictionary) -> Array[String]:
	## Floor behind a prop that he can stand on but can leave only through a gap narrower
	## than ELBOW, or not at all. Walking he never gets there; a Leap or a Dash can land him
	## in it, and he then needs luck to find the gap. Pieces over ISLAND square metres are
	## parts of the zone (a plank's rails cut it in two). Wait two physics frames first.
	var body := CapsuleShape3D.new()
	body.radius = ELBOW * 0.5
	body.height = 1.5
	var look := PhysicsShapeQueryParameters3D.new()
	look.shape = body
	var space := zone.get_world_3d().direct_space_state
	var bounds: Array = layout["bounds"]
	var room := {}  # grid cell -> where the body stands
	var corner := Vector2(bounds[0], bounds[1])
	var cells := Vector2i(
		int((bounds[2] - bounds[0]) / POCKET_GRID), int((bounds[3] - bounds[1]) / POCKET_GRID)
	)
	var near := cells_near_floor(layout, corner, POCKET_GRID, cells, RIM)
	for i in range(cells.x):
		for j in range(cells.y):
			if near[i * cells.y + j] == 0:
				continue
			var at := corner + Vector2(i, j) * POCKET_GRID
			if _metres_out(layout, at) > RIM:
				continue
			var floor_y := _floor_under(space, at)
			look.transform.origin = Vector3(at.x, floor_y + 1.15, -at.y)
			look.motion = Vector3.ZERO
			if floor_y > -INF and space.intersect_shape(look, 1).is_empty():
				room[Vector2i(i, j)] = look.transform.origin
	var out: Array[String] = []
	var seen := {}
	for start: Vector2i in room:
		if seen.has(start):
			continue
		seen[start] = true
		var piece: Array[Vector2i] = [start]
		var k := 0
		while k < piece.size():
			var here := piece[k]
			k += 1
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not room.has(here + step) or seen.has(here + step):
					continue
				look.transform.origin = room[here]
				look.motion = room[here + step] - room[here]
				if space.cast_motion(look)[1] >= 1.0:
					seen[here + step] = true
					piece.append(here + step)
		var size := piece.size() * POCKET_GRID * POCKET_GRID
		if size > 0.6 and size < ISLAND:
			out.append("%.1f m2 at %s" % [size, room[start].snapped(Vector3.ONE * 0.1)])
	if room.is_empty():
		out.append("no floor found")
	return out


static func cells_near_floor(
	layout: Dictionary, corner: Vector2, grid: float, cells: Vector2i, reach: float
) -> PackedByteArray:
	## 1 for each grid cell (x * cells.y + y) that may lie within `reach` of the floor, by
	## boxes round its pieces. Most of a zone's bounds is nowhere near its floor, and asking
	## _metres_out there took nine tenths of tight_pockets' time (#310). The boxes may hold
	## cells that are too far out, never leave out one that is near enough.
	var boxes: Array[Rect2] = []
	for path in layout["paths"]:
		var points: Array = path["points"]
		for i in range(points.size() - 1):
			var wide := maxf(points[i][3], points[i + 1][3]) * 0.5
			boxes.append(_box(points[i], points[i + 1]).grow(wide))
	for clearing in layout["clearings"]:
		var radii := Vector2(clearing["radii"][0], clearing["radii"][1])
		# _metres_out measures a clearing in shares of its radii: stretched with the longer one.
		radii *= 1.0 + reach / minf(radii.x, radii.y)
		var middle := Vector2(clearing["center"][0], clearing["center"][1])
		boxes.append(Rect2(middle - radii, radii * 2.0))
	for t in layout.get("togher", []):
		boxes.append(_box(t["from"], t["to"]).grow(float(t["width"]) * 0.5))
	var out := PackedByteArray()
	out.resize(cells.x * cells.y)
	for box in boxes:
		# One cell more on every side, against rounding.
		var low := Vector2i(((box.position - corner - Vector2.ONE * reach) / grid).floor())
		var high := Vector2i(((box.end - corner + Vector2.ONE * reach) / grid).ceil())
		low = (low - Vector2i.ONE).clamp(Vector2i.ZERO, cells)
		high = (high + Vector2i.ONE * 2).clamp(Vector2i.ZERO, cells)
		for i in range(low.x, high.x):
			for j in range(low.y, high.y):
				out[i * cells.y + j] = 1
	return out


static func _box(a: Array, b: Array) -> Rect2:
	return Rect2(Vector2(a[0], a[1]), Vector2.ZERO).expand(Vector2(b[0], b[1]))


static func _floor_under(space: PhysicsDirectSpaceState3D, at: Vector2) -> float:
	## Height of the ground or the deck at a plan spot, whatever stands on it.
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(at.x, 60, -at.y), Vector3(at.x, -60, -at.y)
	)
	var above: Array[RID] = []
	for i in range(8):
		ray.exclude = above
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			return -INF
		var under := String((hit["collider"] as Node).name)
		if under == "Ground" or under.begins_with("Crossing"):
			return (hit["position"] as Vector3).y
		above.append(hit["rid"])
	return -INF


static func _metres_out(layout: Dictionary, at: Vector2) -> float:
	## How far a plan spot lies outside the floor that the layout draws, or into its
	## water, the way build_zone.gd reckons it. Below zero on the floor and on planks.
	var deck := _deck_gap(layout, at)
	var land := deck
	for path in layout["paths"]:
		var points: Array = path["points"]
		for i in range(points.size() - 1):
			var from := Vector2(points[i][0], points[i][1])
			var to := Vector2(points[i + 1][0], points[i + 1][1])
			var near := Geometry2D.get_closest_point_to_segment(at, from, to)
			var along := near.distance_to(from) / maxf(from.distance_to(to), 0.001)
			var wide := lerpf(points[i][3], points[i + 1][3], along)
			land = minf(land, near.distance_to(at) - wide * 0.5)
	for clearing in layout["clearings"]:
		var radii := Vector2(clearing["radii"][0], clearing["radii"][1])
		var off := at - Vector2(clearing["center"][0], clearing["center"][1])
		land = minf(land, ((off / radii).length() - 1.0) * minf(radii.x, radii.y))
	var water := -INF
	for pool in layout["pools"]:
		for c: Array in pool["circles"]:
			water = maxf(water, float(c[2]) - at.distance_to(Vector2(c[0], c[1])))
	return maxf(land, minf(water, deck))


static func _deck_gap(layout: Dictionary, at: Vector2) -> float:
	## Metres from a plan spot to the nearest togher's edge; below zero on its planks.
	var best := INF
	for t in layout.get("togher", []):
		var near := Geometry2D.get_closest_point_to_segment(
			at, Vector2(t["from"][0], t["from"][1]), Vector2(t["to"][0], t["to"][1])
		)
		best = minf(best, near.distance_to(at) - float(t["width"]) * 0.5)
	return best
