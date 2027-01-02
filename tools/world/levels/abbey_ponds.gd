extends "res://tools/world/levels/abbey_graves.gd"
## The stew ponds, their causeway and the drowned cells (World & Levels tool, not shipped).
## The cells are in abbey_ponds_cells.gd, the causeway's edges, sluice, eel stage and boat
## in abbey_ponds_edge.gd, water and planting in abbey_ponds_water.gd; the numbers are in
## layouts/abbey_ponds.py. Everything stands in the water, where no path goes, so nothing
## here but the sluice needs a hole in the navmesh. Original work.

const POND_CELLS := preload("res://tools/world/levels/abbey_ponds_cells.gd")
const POND_EDGE := preload("res://tools/world/levels/abbey_ponds_edge.gd")
const POND_WATER := preload("res://tools/world/levels/abbey_ponds_water.gd")


func build_place(holder: Node, place: Dictionary) -> void:
	for part: Array in [[POND_CELLS, "row"], [POND_EDGE, "edges"], [POND_WATER, "water"]]:
		var maker: RefCounted = (part[0] as GDScript).new(d)
		maker.set("level", float(place["level"]))
		maker.call(part[1], holder, place)
