extends "res://tests/test_case.gd"
## The doors and windows of the Act 4 houses (tools/world/levels/city_facade.gd and
## city_rooms.gd) are holes in the wall, not squares laid on it: a burning house showed flat
## orange paper stuck to its stones. The hospice's lamplit walls (hospice_windows.gd) are cut
## the same way, with a steady light and no soot. And the houses a layout sets alight burn.

const FACADE := preload("res://tools/world/levels/city_facade.gd")
const ROOMS := preload("res://tools/world/levels/city_rooms.gd")
const HOUSES := preload("res://tools/world/levels/city_houses.gd")
const WINDOWS := preload("res://tools/world/levels/hospice_windows.gd")
const LAYOUT := "res://data/world/levels/act4/%s.json"
const ZONE := "res://scenes/zones/act4/%s.tscn"
## Zones whose layout names houses that must burn.
const ALIGHT: Array[String] = ["rathsolas", "queens_rath"]
const WIDE := 6.0
const HIGH := 5.0
const DOOR: Array = [-2.0, -1.0, 0.0, 2.0, true]
const WINDOW: Array = [0.5, 1.5, 2.0, 3.0, false]
## How near a lamp must burn to the spot the layout sets alight, in metres.
const NEAR := 6.0


func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _wall(stone: SurfaceTool, lit: SurfaceTool, top: Array, holes: Array) -> RefCounted:
	var wall: RefCounted = FACADE.new(stone, lit, Transform3D(), Color.WHITE, Color.GRAY)
	wall.build(top, holes)
	return wall


func _level_top() -> Array:
	return [[-WIDE * 0.5, WIDE * 0.5, HIGH, HIGH]]


## What a level line of sight through the wall at (x, y) meets first, as its z.
func _seen(st: SurfaceTool, x: float, y: float) -> float:
	var v: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var from := Vector3(x, y, 5.0)
	var nearest := -INF
	for i in range(0, v.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			from, Vector3.FORWARD, v[i], v[i + 1], v[i + 2]
		)
		if hit != null:
			nearest = maxf(nearest, (hit as Vector3).z)
	return nearest


func test_openings_go_right_through_the_wall() -> void:
	var stone := _tool()
	_wall(stone, null, _level_top(), [DOOR, WINDOW])
	assert_eq(_seen(stone, 1.03, 2.47), -INF, "nothing stands in the window")
	assert_eq(_seen(stone, -1.53, 0.71), -INF, "nothing stands in the door")
	assert_almost_eq(_seen(stone, 0.21, 2.47), 0.0, 0.001, "stone beside the window")
	assert_almost_eq(_seen(stone, -1.97, 1.95), 0.0, 0.001, "stone over the arch's shoulder")
	assert_almost_eq(_seen(stone, 1.03, 3.21), 0.0, 0.001, "stone over the window")


func test_the_wall_has_no_other_holes() -> void:
	for lit: SurfaceTool in [null, _tool()]:
		var stone := _tool()
		_wall(stone, lit, _level_top(), [DOOR, WINDOW])
		var face := stone if lit == null else lit
		var open := 0
		for i in range(23):
			for j in range(19):
				var x := lerpf(-WIDE * 0.5 + 0.03, WIDE * 0.5 - 0.03, i / 22.0) + 0.0013
				var y := lerpf(0.04, HIGH - 0.04, j / 18.0) + 0.0017
				var in_door := x > DOOR[0] and x < DOOR[1] and y < DOOR[3]
				var in_window: bool = x > WINDOW[0] and x < WINDOW[1] and y > 2.0 and y < 3.0
				if not in_door and not in_window and absf(_seen(face, x, y)) > 0.001:
					open += 1
		assert_eq(open, 0, "spots of bare wall one can see through")


func test_a_window_under_a_broken_top_stands_open_to_the_sky() -> void:
	var stone := _tool()
	var top := [[-3.0, 0.0, HIGH, HIGH], [0.0, 3.0, 2.8, 2.8]]
	var wall := _wall(stone, null, top, [WINDOW])
	assert_true(is_inf(wall.openings[0][3]), "no head without a wall over it")
	assert_eq(_seen(stone, 1.03, 2.47), -INF, "open")
	assert_eq(_wall(_tool(), null, [[-3.0, 3.0, 1.0, 1.0]], [WINDOW]).openings, [], "no wall there")


func test_the_fire_lights_the_stone_round_an_opening() -> void:
	var lit := _tool()
	var wall := _wall(_tool(), lit, _level_top(), [WINDOW])
	assert_almost_eq(wall.fire_on(1.5, 2.5).x, 1.0, 0.001, "brightest at the jamb")
	assert_true(wall.fire_on(1.8, 2.5).x < 0.6, "weaker a hand away")
	assert_almost_eq(wall.fire_on(2.6, 2.5).x, 0.0, 0.001, "gone a metre away")
	assert_true(wall.fire_on(1.0, 3.3).y > 0.7, "soot stands over the head")
	assert_almost_eq(wall.fire_on(1.0, 1.8).y, 0.0, 0.001, "and never under the sill")
	assert_almost_eq(wall.fire_on(2.6, 5.9).y, 0.0, 0.001, "nor off to the side, however high")
	var uv: PackedVector2Array = lit.commit_to_arrays()[Mesh.ARRAY_TEX_UV]
	assert_true(uv.size() > 0, "the lit wall carries its light")


func test_the_fire_stands_inside_the_house() -> void:
	var fire := _tool()
	var lit := _tool()
	var wall := _wall(_tool(), lit, _level_top(), [DOOR, WINDOW])
	ROOMS.new(_tool(), fire, lit, "burned", 7).fill(wall)
	var v: PackedVector3Array = fire.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	assert_true(v.size() > 0, "there is a fire")
	var nearest := -INF
	for p in v:
		nearest = maxf(nearest, p.z)
	assert_true(nearest < -0.4, "as deep as the wall is thick, not on its face: %.2f" % nearest)


func test_an_opening_with_no_light_behind_it_stays_dark() -> void:
	var lit := _tool()
	var wall := _wall(_tool(), lit, _level_top(), [DOOR, WINDOW + [false]])
	assert_eq(wall.fire_on(1.0, 2.5), Vector2.ZERO, "no light and no soot at the cold window")
	assert_almost_eq(wall.fire_on(-1.5, 1.0).x, 1.0, 0.001, "the door beside it is lit")


func test_lamplight_is_weaker_than_a_fire_and_leaves_no_soot() -> void:
	var windows := WINDOWS.new(_tool(), _tool(), _tool(), RandomNumberGenerator.new())
	var wall: RefCounted = windows.wall(_level_top(), [WINDOW], 0.0, 0.55, Color.WHITE)
	assert_almost_eq(wall.fire_on(1.5, 2.5).x, WINDOWS.LAMPLIGHT, 0.001, "light on the jamb")
	assert_eq(wall.fire_on(1.0, 3.3).y, 0.0, "a hospital's windows are clean")


func test_hospice_glass_stands_inside_its_wall() -> void:
	const DEEP := 0.2
	var pane := _tool()
	var windows := WINDOWS.new(_tool(), pane, _tool(), RandomNumberGenerator.new())
	windows.glaze(0.0, WINDOW, DEEP)
	var v: PackedVector3Array = pane.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	assert_true(v.size() > 0, "there is glass")
	var outside := 0
	for p in v:
		var held: bool = p.x >= WINDOW[0] and p.x <= WINDOW[1] and p.y >= 2.0 and p.y <= 3.0
		outside += 0 if held and p.z < -DEEP * 0.5 else 1
	assert_eq(outside, 0, "corners of glass outside the opening or on the wall's face")


## Whether anything dark stands in a window at (x, y), seen square on.
func _barred(bars: SurfaceTool, x: float, y: float) -> bool:
	return _seen(bars, x, y) > -0.3


func test_no_burning_window_draws_a_sign() -> void:
	# A cross, an L and an N were all seen in them. Forty windows are rolled, small and
	# large: each has either a close row of bars from sill to head with nothing across
	# them, or a ragged edge along its sill, unbroken from jamb to jamb.
	const LOOKS := 60
	var iron := 0
	for k in range(40):
		var window: Array = [0.5, 1.2, 2.0, 2.6 + 0.6 * (k % 2), false]
		var bars := _tool()
		var wall := _wall(_tool(), _tool(), _level_top(), [window])
		ROOMS.new(bars, _tool(), _tool(), "burned", k).fill(wall, false)
		var rows: Array[String] = []
		for j in range(6):
			var y := lerpf(window[2] + 0.02, window[3] - 0.02, j / 5.0)
			var row := ""
			for i in range(LOOKS):
				row += "#" if _barred(bars, lerpf(0.5, 1.2, (i + 0.5) / LOOKS), y) else " "
			rows.append(row)
		if rows[5].strip_edges().is_empty():
			assert_eq(rows[0], "#".repeat(LOOKS), "window %d: its edge has no gap" % k)
			assert_true(rows[2].strip_edges().is_empty(), "window %d: and stays low" % k)
			continue
		iron += 1
		for row in rows:
			var strokes := row.split(" ", false)
			assert_true(strokes.size() >= 3, "window %d: a row of bars, not a letter" % k)
			for stroke in strokes:
				assert_true(stroke.length() < LOOKS / 8, "window %d: nothing across them" % k)
	assert_true(iron > 8 and iron < 32, "some of each, got %d barred of 40" % iron)


func test_a_window_walled_up_shows_stone_and_no_fire() -> void:
	var stone := _tool()
	var fire := _tool()
	var wall := _wall(_tool(), _tool(), _level_top(), [WINDOW + [false]])
	ROOMS.new(stone, fire, _tool(), "burned", 3).fill(wall)
	assert_eq(fire.commit_to_arrays()[Mesh.ARRAY_VERTEX], null, "no fire behind it")
	var open := 0
	for i in range(9):
		for j in range(9):
			var x := lerpf(0.53, 1.47, i / 8.0) + 0.0013
			var y := lerpf(2.04, 2.96, j / 8.0) + 0.0017
			open += int(_seen(stone, x, y) < -0.54)
	assert_eq(open, 0, "spots where one sees into the house")


func test_side_windows_of_a_house_are_not_twins() -> void:
	var houses: RefCounted = HOUSES.new()
	var walled := 0
	for k in range(60):
		var holes: Array = houses.call("_side_openings", 9.0, 6.4, "burned", 1.0, k)
		assert_eq(holes.size(), 2, "one window a storey")
		var low: Array = holes[0]
		var high: Array = holes[1]
		var taller: float = (high[3] - high[2]) - (low[3] - low[2])
		assert_true(taller > 0.25, "the upper one is taller by %.2f m" % taller)
		assert_true(low[3] < high[2] - 0.4, "wall between them")
		assert_true(low[0] > 0.6 and high[1] < 8.4, "clear of the corners")
		walled += int(not FACADE.is_lit(low))
	assert_true(walled > 6 and walled < 32, "some are walled up, got %d of 60" % walled)


func test_houses_the_layout_sets_alight_burn() -> void:
	for id in ALIGHT:
		_check_alight(id)


func _check_alight(id: String) -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % id))
	var zone: Node = (load(ZONE % id) as PackedScene).instantiate()
	var lamps: Array[Vector2] = []
	for lamp in zone.get_node("Lights").get_children():
		if String(lamp.name).contains("house_"):
			var at := (lamp as Node3D).position
			lamps.append(Vector2(at.x, -at.z))
	zone.free()
	assert_true(layout["city"]["alight"].size() > 0, "%s names some" % id)
	for spot: Array in layout["city"]["alight"]:
		var at := Vector2(spot[0], spot[1])
		var lit := lamps.any(func(p: Vector2) -> bool: return p.distance_to(at) < NEAR)
		assert_true(lit, "a house burns at %s in %s" % [at, id])


func test_no_window_hangs_over_a_broken_opening() -> void:
	var top := [[-WIDE * 0.5, WIDE * 0.5, 4.4, 4.4]]
	var shop: Array = [-1.5, 0.5, 1.2, 4.4, true]
	var over: Array = [-1.0, 0.0, 3.6, 4.2, false]
	var beside: Array = [1.2, 2.0, 2.6, 3.6, false]
	var wall := _wall(_tool(), null, top, [shop, over, beside])
	assert_eq(wall.openings.size(), 2, "the window over the broken shop front went with it")
	assert_almost_eq(float(wall.openings[1][0]), 1.2, 0.001, "the one beside it stays")


func test_a_broken_opening_has_no_steps_in_the_air() -> void:
	# The wall steps from 2.4 to 1.6 m in the middle of a shop front broken to the sky.
	var top := [[-WIDE * 0.5, 0.0, 2.4, 2.4], [0.0, WIDE * 0.5, 1.6, 1.6]]
	var st := _tool()
	_wall(st, null, top, [[-0.9, 0.9, 0.0, 2.3, true]])
	for v: Vector3 in st.commit_to_arrays()[Mesh.ARRAY_VERTEX]:
		assert_false(absf(v.x) < 0.85 and v.y > 0.05, "nothing hangs in the gap: %s" % v)


func test_no_sliver_of_wall_stands_beside_a_broken_opening() -> void:
	# The wall steps down 0.1 m to the right of the gap: without care a 0.1 m slab is left.
	var top := [[-WIDE * 0.5, 1.0, 2.4, 2.4], [1.0, WIDE * 0.5, 1.6, 1.6]]
	var st := _tool()
	_wall(st, null, top, [[-0.9, 0.9, 0.0, 2.3, true]])
	for v: Vector3 in st.commit_to_arrays()[Mesh.ARRAY_VERTEX]:
		assert_false(v.x > -0.85 and v.y > 1.65, "no slab beside the gap: %s" % v)
