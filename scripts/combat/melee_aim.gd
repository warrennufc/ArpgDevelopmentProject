class_name MeleeAim
extends RefCounted
## Picks who a melee attack is meant for and who it reaches (specs 0002 and
## 0003 section 4). Plain geometry on the mobs handed in; no scene needed.

## An enemy is under the cursor within this many times its own radius.
const HOVER_SCALE := 1.3
## Cursor this close (metres) to an enemy's edge still means that enemy.
const NEAR_CURSOR := 1.0
## Otherwise the nearest enemy in this cone toward the cursor, degrees wide.
const CONE_DEGREES := 60.0
## How far past its reach a strike still looks for an enemy.
const CONE_EXTRA := 2.0
const BODY_HEIGHT := 1.7


## Living mobs, from the "mobs" group.
static func living(tree: SceneTree) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node in tree.get_nodes_in_group(&"mobs"):
		if node is Node3D and is_alive(node):
			found.append(node)
	return found


static func is_alive(mob: Variant) -> bool:
	if not is_instance_valid(mob) or (mob as Node).is_queued_for_deletion():
		return false
	var health := (mob as Node).get_node_or_null(^"Health") as Health
	return health != null and health.is_alive()


static func radius_of(mob: Node3D) -> float:
	var radius: Variant = mob.get(&"hit_radius")
	return radius if radius is float else 0.4


## The mob whose standing body the cursor's ray passes, nearest the ray first.
static func hovered(from: Vector3, along: Vector3, mobs: Array[Node3D]) -> Node3D:
	var best: Node3D = null
	var best_gap := INF
	for mob in mobs:
		var foot := mob.global_position
		var closest := Geometry3D.get_closest_points_between_segments(
			from, from + along * 200.0, foot, foot + Vector3.UP * BODY_HEIGHT
		)
		var gap := closest[0].distance_to(closest[1]) / (radius_of(mob) * HOVER_SCALE)
		if gap <= 1.0 and gap < best_gap:
			best = mob
			best_gap = gap
	return best


## Spec 0003's order: hovered, else near the cursor, else nearest in the cone.
static func pick(
	origin: Vector3, cursor: Vector3, under_cursor: Node3D, reach: float, mobs: Array[Node3D]
) -> Node3D:
	if under_cursor != null:
		return under_cursor
	var best: Node3D = null
	var best_gap := NEAR_CURSOR
	for mob in mobs:
		var gap := edge_distance(cursor, mob)
		if gap <= best_gap:
			best = mob
			best_gap = gap
	if best != null:
		return best
	best_gap = reach + CONE_EXTRA
	for mob in mobs:
		var gap := edge_distance(origin, mob)
		var to := mob.global_position - origin
		if gap <= best_gap and _angle(cursor - origin, to) <= deg_to_rad(CONE_DEGREES * 0.5):
			best = mob
			best_gap = gap
	return best


## True when a swing from origin along aim touches the mob's edge.
static func reaches(
	origin: Vector3, aim: Vector3, reach: float, arc_degrees: float, mob: Node3D
) -> bool:
	if edge_distance(origin, mob) > reach:
		return false
	var to := _flat(mob.global_position - origin)
	var radius := radius_of(mob)
	if to.length() <= radius:
		return true
	# The arc's side may clip the body before its centre is inside.
	var slack := asin(clampf(radius / to.length(), 0.0, 1.0))
	return _angle(aim, to) <= deg_to_rad(arc_degrees * 0.5) + slack


static func edge_distance(from: Vector3, mob: Node3D) -> float:
	return maxf(_flat(mob.global_position - from).length() - radius_of(mob), 0.0)


static func _angle(a: Vector3, b: Vector3) -> float:
	return absf(_flat(a).signed_angle_to(_flat(b), Vector3.UP))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
