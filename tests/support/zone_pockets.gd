class_name ZonePockets
extends RefCounted
## Holds zones to `ZoneRoute.tight_pockets`: no scrap of floor behind a prop, a pool or a
## bank that a Leap, a Dash or a Blink can land the hero on and that he can leave only
## through a gap narrower than his body (#236). Used by tests/unit/test_act<N>_pockets.gd.

const SCENE := "res://scenes/zones/act%d/%s.tscn"
const LAYOUT := "res://data/world/levels/act%d/%s.json"


## One line for every pocket found in the given zones of an act.
static func found(tree: SceneTree, act: int, zones: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id in zones:
		var layout: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(LAYOUT % [act, id])
		)
		var zone: Node3D = (load(SCENE % [act, id]) as PackedScene).instantiate()
		tree.root.add_child(zone)
		await tree.physics_frame
		await tree.physics_frame
		for pocket in ZoneRoute.tight_pockets(zone, layout):
			out.append("%s: %s" % [id, pocket])
		zone.free()
		await tree.physics_frame
	return out
