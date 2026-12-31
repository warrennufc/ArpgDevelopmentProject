class_name ZoneSight
extends RefCounted
## What the fixed game camera can see in a zone, for the zone smoke tests
## (tests/unit/test_zone_*.gd). Rays run from the ground toward the camera
## through the real prop meshes, so a wall that stands between the player and a
## fight fails a test instead of waiting for someone to notice it in a still.

## From the ground toward the fixed game camera (yaw 45, pitch 35.264 degrees).
const TO_CAMERA := Vector3(0.57735, 0.57735, 0.57735)
const REACH := 60.0
## Rings and rays per ring sampled over a pack's ground.
const RINGS := 5
const RAYS := 8
## Step along the way through, in metres.
const STEP := 0.5
## Head height: the hero's upper body is what a player tracks.
const HEAD := 1.5

## One entry per prop mesh: [world to mesh, bounds, triangles].
var walls: Array = []


func _init(zone: Node3D, holders: Array[String] = ["Props"]) -> void:
	for holder in holders:
		for n in zone.get_node(holder).find_children("*", "MeshInstance3D", true, false):
			_add_wall(n as MeshInstance3D)


func _add_wall(mi: MeshInstance3D) -> void:
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return  # nobody sees it, so it hides nothing
	var triangles := mi.mesh.generate_triangle_mesh()
	if triangles != null:
		walls.append([mi.global_transform.affine_inverse(), mi.mesh.get_aabb(), triangles, mi])


func blocker(from: Vector3) -> MeshInstance3D:
	## The first prop found between a point and the camera, or null.
	var to := from + TO_CAMERA * REACH
	for w in walls:
		var into: Transform3D = w[0]
		var a := into * from
		var b := into * to
		if (w[1] as AABB).intersects_segment(a, b) == null:
			continue
		if not (w[2] as TriangleMesh).intersect_segment(a, b).is_empty():
			return w[3]
	return null


func hidden_share(centre: Vector3, radii: Vector2) -> float:
	## How much of a round piece of ground props hide from the camera, 0 to 1.
	var hidden := 0
	var total := 0
	for ring in range(RINGS):
		var rays := maxi(1, ring * RAYS)
		for k in range(rays):
			var out := Vector2.from_angle(TAU * k / rays) * radii * ring / (RINGS - 1.0)
			total += 1
			if blocker(centre + Vector3(out.x, 0.2, out.y)) != null:
				hidden += 1
	return float(hidden) / total


func longest_loss(path: PackedVector3Array) -> Array:
	## The longest stretch of a walk on which a prop hides the hero: [metres, where].
	var lost := 0.0
	var worst := [0.0, Vector3.ZERO]
	for i in range(path.size() - 1):
		var leg := path[i].distance_to(path[i + 1])
		var steps := maxi(1, int(leg / STEP))
		for k in range(steps):
			var at := path[i].lerp(path[i + 1], float(k) / steps)
			lost = lost + leg / steps if blocker(at + Vector3.UP * HEAD) != null else 0.0
			if lost > worst[0]:
				worst = [lost, at]
	return worst
