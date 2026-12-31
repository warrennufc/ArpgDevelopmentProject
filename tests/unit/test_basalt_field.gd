extends "res://tests/test_case.gd"
## Uneven basalt (tools/world/levels/basalt_field.gd): a sea cliff's columns still fit each
## other, but stout ones stand among slim ones, so its top edge is no fence.

const FIELD := preload("res://tools/world/levels/basalt_field.gd")
const PITCH := 0.92


## Every column on a 14 m square: [outline where it stands, its width in metres].
func _standing(uneven: float) -> Array:
	var field: Object = FIELD.new(PITCH, uneven)
	var out := []
	for column: Array in field.columns(Vector2.ZERO, Vector2(14, 14)):
		var ring: PackedVector2Array = field.outline(column[1])
		if ring.size() < 3:
			continue
		var area := 0.0
		for k in range(ring.size()):
			area += ring[k].cross(ring[(k + 1) % ring.size()]) * 0.5
		for k in range(ring.size()):
			ring[k] += Vector2(column[0].x, -column[0].y)
		out.append([ring, 2.0 * sqrt(absf(area) / PI), absf(area)])
	return out


func _spread(columns: Array) -> float:
	var wide := columns.map(func(c: Array) -> float: return c[1])
	wide.sort()
	return wide[int(wide.size() * 0.9)] / wide[int(wide.size() * 0.1)]


func test_uneven_columns_fit_together() -> void:
	var columns := _standing(1.2)
	var covered := 0.0
	for i in range(columns.size()):
		covered += columns[i][2]
		for j in range(i):
			for shared in Geometry2D.intersect_polygons(columns[i][0], columns[j][0]):
				var over := 0.0
				for k in range(shared.size()):
					over += shared[k].cross(shared[(k + 1) % shared.size()]) * 0.5
				assert_true(absf(over) < 0.01, "%.3f m2 shared by two columns" % absf(over))
	assert_true(covered > 0.85 * 196.0 and covered < 1.1 * 196.0, "%.0f of 196 m2" % covered)


func test_a_cliff_has_stout_and_slim_columns() -> void:
	var even := _spread(_standing(0.0))
	var uneven := _spread(_standing(1.2))
	assert_true(uneven > 2.0, "the stout ones are %.2f times the slim ones" % uneven)
	assert_true(uneven > even * 1.25, "more than the even field's %.2f" % even)
