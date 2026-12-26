class_name WalkArea
extends NavigationRegion3D
## A flat square of walkable ground for the test floor and the prototype main
## scene. Click-to-move asks the navigation map for the nearest reachable
## point, so a click off the edge walks the hero to the edge (spec 0001, #87).
## Real zones bake their own navigation mesh on a NavigationRegion3D instead.

## Half the width of the walkable square in metres, matching the floor mesh.
@export var half_extent: float = 30.0
## Kept clear along the edge so the hero's capsule (radius 0.4 m) stays on it.
@export var edge_inset: float = 0.4


func _ready() -> void:
	navigation_mesh = build_square(half_extent - edge_inset)


## A one-polygon navigation mesh covering a square of half-width half at y 0.
static func build_square(half: float) -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array(
		[
			Vector3(-half, 0.0, -half),
			Vector3(half, 0.0, -half),
			Vector3(half, 0.0, half),
			Vector3(-half, 0.0, half),
		]
	)
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	return mesh
