class_name SurfaceProbe
extends Node3D
## Finds what the ground under a point sounds like.
##
## A short ray looks for the StringName metadata `surface` on the collider's
## physics material, then on the collider itself. No tag, or no ground, gives
## stone. World & Levels tags the ground with the contract's surface names;
## SOUND_FOR folds those onto the surfaces that have recordings.
## Surfaces change sound only, never gameplay.

const META := &"surface"
const DEFAULT := &"stone"
const WET_STONE := &"wet_stone"
## Contract surface to the recorded surface nearest to it.
const SOUND_FOR := {
	&"stone": &"stone",
	&"wet_stone": &"wet_stone",
	&"sand": &"sand",
	&"mud": &"mud",
	&"grass": &"grass",
	&"wet_sand": &"sand",
	&"shingle": &"stone",
	&"shallow_water": &"wet_stone",
	&"brush": &"grass",
	&"wood": &"stone",
}

## Ground layers. Layer 1 is the world.
@export_flags_3d_physics var collision_mask: int = 1
## Ray start above the point and end below it, in metres.
@export var reach_up: float = 0.4
@export var reach_down: float = 0.8

var _query := PhysicsRayQueryParameters3D.new()


## The recorded surface for a contract surface. Rain (wet) turns stone into
## wet stone; the other surfaces have no wet recording yet.
static func sound_surface(surface: StringName, wet: bool = false) -> StringName:
	var sound: StringName = SOUND_FOR.get(surface, DEFAULT)
	return WET_STONE if wet and sound == DEFAULT else sound


## The surface tag of a collider: its physics material first, then itself.
static func surface_of(collider: Object) -> StringName:
	if collider == null:
		return DEFAULT
	var material: Variant = collider.get(&"physics_material_override")
	if material is PhysicsMaterial and material.has_meta(META):
		return StringName(str(material.get_meta(META)))
	return StringName(str(collider.get_meta(META, DEFAULT)))


## The contract surface under a world position.
func surface_at(at: Vector3) -> StringName:
	if not is_inside_tree():
		return DEFAULT
	_query.from = at + Vector3.UP * reach_up
	_query.to = at + Vector3.DOWN * reach_down
	_query.collision_mask = collision_mask
	var hit := get_world_3d().direct_space_state.intersect_ray(_query)
	return surface_of(hit.get("collider"))
