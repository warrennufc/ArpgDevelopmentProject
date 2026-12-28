class_name ZoneWay
extends RefCounted
## The line the hero really walks through a zone, and what the ground and the rock do
## for him on it, for the zone smoke tests (tests/unit/test_zone_*.gd).

## The layout's "walked" line is worn pale about this far to each side, in metres.
const WORN := 1.5
## Middle of the hero's body over the ground.
const CHEST := 0.9
const STEP := 0.5


static func path(zone: Node3D, map: RID) -> PackedVector3Array:
	var from := (zone.get_node("Markers/PlayerSpawn") as Node3D).global_position
	var to := (zone.get_node("Markers/Exit") as Node3D).global_position
	return NavigationServer3D.map_get_path(map, from, to, true)


static func strays(way: PackedVector3Array, walked: Array) -> Array[String]:
	## Where the path leaves the ground that was worn for it: `walked` is written down
	## in the layout by hand, and goes stale when the route or an obstacle moves.
	var line := PackedVector2Array()
	for q in walked:
		line.append(Vector2(q[0], q[1]))
	var out: Array[String] = []
	for at in _along(way):
		var p := Vector2(at.x, -at.z)
		var off := INF
		for i in range(line.size() - 1):
			off = minf(
				off, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p)
			)
		if off > WORN:
			out.append("the path runs %.1f m from the walked line at %s" % [off, p])
	return out


static func metres_behind_rock(zone: Node3D, way: PackedVector3Array) -> float:
	## How much of the way the cave walls cover the hero to the chest.
	var sight := ZoneSight.new(zone, ["Props/CaveWalls"])
	var lost := 0.0
	for at in _along(way):
		lost += STEP if sight.blocker(at + Vector3.UP * CHEST) != null else 0.0
	return lost


static func _along(way: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(way.size() - 1):
		var steps := maxi(1, int(way[i].distance_to(way[i + 1]) / STEP))
		for k in range(steps):
			out.append(way[i].lerp(way[i + 1], float(k) / steps))
	return out
