class_name ClimateZone
extends Node3D
## A hidden climate layer: tells character effects how cold or warm it is here.
##
## Put one in every zone with no shape children: it covers the whole zone and
## sets its base climate (the beach is cold and damp, the jungle hot). Add more
## with BoxShape3D or SphereShape3D CollisionShape3D children for pockets that
## differ, such as an ice cave, a hot spring or the warmth around a fire; the
## highest [member priority] that contains a point wins. Zones never collide,
## render or show in the HUD. Lookup is a plain point test, so it works on the
## first frame and in headless tests without physics.

## Emitted when [member profile] is replaced, e.g. by the zone's weather.
signal profile_changed(profile: ClimateProfile)

const GROUP := &"climate_zone"

## The climate inside this zone.
@export var profile: ClimateProfile:
	set(value):
		profile = value
		profile_changed.emit(value)
## Higher wins where zones overlap. Whole-zone climates should stay at 0.
@export var priority := 0


func _enter_tree() -> void:
	add_to_group(GROUP)


## True when this zone has no shapes, so it covers the whole level.
func covers_whole_zone() -> bool:
	for child in get_children():
		if child is CollisionShape3D:
			return false
	return true


## True when a world-space point is inside this zone.
func contains_point(point: Vector3) -> bool:
	var has_shape := false
	for child in get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null:
			continue
		has_shape = true
		if shape_node.disabled or shape_node.shape == null:
			continue
		var local := shape_node.global_transform.affine_inverse() * point
		if shape_node.shape is BoxShape3D:
			var half: Vector3 = (shape_node.shape as BoxShape3D).size * 0.5
			if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
				return true
		elif shape_node.shape is SphereShape3D:
			if local.length() <= (shape_node.shape as SphereShape3D).radius:
				return true
	return not has_shape


## The climate at a world-space point: the highest-priority zone that contains
## it, or [param fallback] when no zone does (a temperate default when null).
static func profile_at(
	tree: SceneTree, point: Vector3, fallback: ClimateProfile = null
) -> ClimateProfile:
	var best: ClimateZone = null
	if tree != null:
		for node in tree.get_nodes_in_group(GROUP):
			var zone := node as ClimateZone
			if zone == null or zone.profile == null or not zone.is_inside_tree():
				continue
			if best != null and zone.priority <= best.priority:
				continue
			if zone.contains_point(point):
				best = zone
	if best != null:
		return best.profile
	return fallback if fallback != null else ClimateProfile.new()
