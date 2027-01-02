class_name SurfaceProbe
extends Node3D
## Finds what the ground under a point sounds like.
##
## A short ray looks for the StringName metadata `surface` on the collider's
## physics material, then on the collider itself. A zone's ground has no tag: there
## GroundSounds says what lies under that metre, and a plank way ("Togher_" in the level
## tools) is wood. No tag, no zone or no ground gives stone. SOUND_FOR folds the
## contract's surface names onto the surfaces that have recordings.
## Surfaces change sound only, never gameplay.

const META := &"surface"
const DEFAULT := &"stone"
## Recorded surface to what it is once rain has soaked it.
const WET_FOR := {&"stone": &"wet_stone", &"sand": &"wet_sand"}
const PLANK_WAY := "Togher_"
## Contract surface to the recorded surface nearest to it.
const SOUND_FOR := {
	&"stone": &"stone",
	&"wet_stone": &"wet_stone",
	&"sand": &"sand",
	&"mud": &"mud",
	&"grass": &"grass",
	&"wet_sand": &"wet_sand",
	&"shingle": &"shingle",
	&"shallow_water": &"shallow_water",
	&"brush": &"grass",
	&"wood": &"wood",
	&"snow": &"snow",
	&"earth": &"earth",
}

## Ground layers. Layer 1 is the world.
@export_flags_3d_physics var collision_mask: int = 1
## Ray start above the point and end below it, in metres.
@export var reach_up: float = 0.4
@export var reach_down: float = 0.8

var _query := PhysicsRayQueryParameters3D.new()
var _warm_up := 3


## The recorded surface for a contract surface. Rain (wet) soaks stone and sand; the
## other surfaces have no wet recording.
static func sound_surface(surface: StringName, wet: bool = false) -> StringName:
	var sound: StringName = SOUND_FOR.get(surface, DEFAULT)
	return WET_FOR.get(sound, sound) if wet else sound


## A zone's ground takes a moment to read: that happens as the zone opens, not on the
## first step. The ray finds nothing before the physics has run.
func _physics_process(_delta: float) -> void:
	_warm_up -= 1
	if _warm_up <= 0:
		surface_at(global_position)
		set_physics_process(false)


## The surface of a collider: the tag of its physics material first, then its own, then
## what the zone it stands in has at that place.
static func surface_of(collider: Object, at: Vector3 = Vector3.ZERO) -> StringName:
	if collider == null:
		return DEFAULT
	var material: Variant = collider.get(&"physics_material_override")
	if material is PhysicsMaterial and material.has_meta(META):
		return StringName(str(material.get_meta(META)))
	if collider.has_meta(META):
		return StringName(str(collider.get_meta(META)))
	var body := collider as Node
	if body != null and body.name.begins_with(PLANK_WAY):
		return &"wood"
	var ground := GroundSounds.around(body)
	return DEFAULT if ground == null else ground.surface_at(at)


## The contract surface under a world position.
func surface_at(at: Vector3) -> StringName:
	if not is_inside_tree():
		return DEFAULT
	_query.from = at + Vector3.UP * reach_up
	_query.to = at + Vector3.DOWN * reach_down
	_query.collision_mask = collision_mask
	var hit := get_world_3d().direct_space_state.intersect_ray(_query)
	return surface_of(hit.get("collider"), hit.get("position", at))
