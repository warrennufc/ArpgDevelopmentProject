extends "res://tests/test_case.gd"
## The grid that looks for pockets skips what is nowhere near a zone's floor (#310). It must
## never skip a cell that is: a pocket there would go unseen.

const GRID := 0.35
const REACH := 0.2
## A bent path that leaves the bounds, a long thin clearing, a plank on its own, a pool.
const LAYOUT := {
	"bounds": [-12.0, -7.0, 46.0, 52.0],
	"paths": [{"points": [[-20, 3, 0, 4.0], [9, 1, 0, 2.5], [14, 20, 0, 7.0]]}],
	"clearings": [{"center": [28, 38], "radii": [18, 1.5]}, {"center": [45, 51], "radii": [3, 3]}],
	"togher": [{"from": [30, 5], "to": [41, 9], "width": 1.6}],
	"pools": [{"circles": [[9, 1, 1.5]]}],
}


func test_no_cell_near_the_floor_is_skipped() -> void:
	var bounds: Array = LAYOUT["bounds"]
	var corner := Vector2(bounds[0], bounds[1])
	var cells := Vector2i((Vector2(bounds[2], bounds[3]) - corner) / GRID)
	var near := ZoneRoute.cells_near_floor(LAYOUT, corner, GRID, cells, REACH)
	assert_eq(near.size(), cells.x * cells.y)
	var inside := 0
	var skipped: Array[Vector2] = []
	for i in range(cells.x):
		for j in range(cells.y):
			var at := corner + Vector2(i, j) * GRID
			if ZoneRoute._metres_out(LAYOUT, at) > REACH:
				continue
			inside += 1
			if near[i * cells.y + j] == 0:
				skipped.append(at)
	assert_true(skipped.is_empty(), "%d skipped: %s" % [skipped.size(), skipped.slice(0, 5)])
	assert_true(inside > 500, "the layout has floor, %d cells" % inside)
	assert_true(near.count(1) < near.size() / 2, "and most of the rest is skipped")
