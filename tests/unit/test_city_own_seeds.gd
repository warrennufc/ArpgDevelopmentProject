extends "res://tests/test_case.gd"
## A small edit of a city layout must rebuild what stands near it and nothing else (#346).
## With `city.own_seeds` every house rolls dice of its own, seeded from the zone's seed
## and its own place, so a house fire that moves leaves the rest of the street as it was.
## Also here: the steady node ids that build_zone.gd writes into a zone's scene.

const HOUSES := preload("res://tools/world/levels/city_houses.gd")
const BUILD_ZONE := preload("res://tools/world/levels/build_zone.gd")
const LAYOUT := "res://data/world/levels/act4/%s.json"
const ZONES := ["rathsolas", "solasi_quarter", "hospice_last_lantern", "queens_rath"]
## A fire near the west end of the test street.
const FIRE := Vector2(30.0, 57.0)


## Stands in for build_zone.gd: flat ground and one street 8 m wide along y = 50.
class Builder:
	extends RefCounted
	var z := {"seed": 4311}
	var bx0 := 0
	var by0 := 0
	var bx1 := 120
	var by1 := 100
	var gw := 121
	var gh := 101
	var sd_walk := 0
	var sd_pool := 1

	func idx(x: int, y: int) -> int:
		return (y - by0) * gw + (x - bx0)

	func field_at(field: int, _x: float, y: float) -> float:
		return absf(y - 50.0) - 4.0 if field == sd_walk else 99.0

	func _view_clearance(_x: float, _y: float) -> float:
		return 12.0

	func h_at(_x: float, _y: float) -> float:
		return 0.0


func _town(own_seeds: bool, fire: Vector2) -> Array:
	var city: RefCounted = HOUSES.new()
	var builder := Builder.new()
	city.b = builder
	city.city = {}
	city.town = Rect2(1, 1, 118, 98)
	city.occ.resize(builder.gw * builder.gh)
	city.own_seeds = own_seeds
	city.rng.seed = 4811
	city.fire_pts.append(fire)
	city._plan_houses()
	return city.houses


## Houses of `after` that have no twin in `before`: same plot, same kind, same render.
func _dealt_again(before: Array, after: Array, far_from: Vector2, reach: float) -> int:
	var known := {}
	for h: Dictionary in before:
		known[[h["p"], h["w"], h["d"], h["kind"], h["render"]]] = true
	var count := 0
	for h: Dictionary in after:
		var far: bool = (h["p"] as Vector2).distance_to(far_from) > reach
		if far and not known.has([h["p"], h["w"], h["d"], h["kind"], h["render"]]):
			count += 1
	return count


## The town after the fire has moved east, a metre at a time, until it catches another
## house or lets one go: that is the edit that dealt the whole town again.
func _after_the_fire_moved(own_seeds: bool, before: Array) -> Array:
	for metres in range(1, 40):
		var after := _town(own_seeds, FIRE + Vector2(metres, 0.0))
		if _alight(after) != _alight(before):
			return after
	return []


func _alight(houses: Array) -> Array:
	return (
		houses
		. filter(func(h: Dictionary) -> bool: return h["burning"] == 2)
		. map(func(h: Dictionary) -> Vector2: return h["p"])
	)


func test_a_moved_fire_deals_only_the_houses_beside_it() -> void:
	var before := _town(true, FIRE)
	var after := _after_the_fire_moved(true, before)
	assert_true(before.size() > 20, "the test street has houses: %d" % before.size())
	assert_false(after.is_empty(), "the fire was moved onto another house")
	assert_eq(after.size(), before.size(), "no plot is won or lost")
	assert_eq(_dealt_again(before, after, FIRE, 45.0), 0, "houses dealt again far from the fire")
	for h: Dictionary in after:
		var twin: Array = before.filter(func(o: Dictionary) -> bool: return o["p"] == h["p"])
		assert_eq(twin.size(), 1, "every house still stands on its plot")
		if (h["p"] as Vector2).distance_to(FIRE) > 45.0:
			assert_eq(h["burning"], twin[0]["burning"], "a far house burns as it did")


func test_one_stream_for_the_whole_town_is_what_went_wrong() -> void:
	## The fault of #346, kept so that this file fails if the test street stops showing
	## it: without dice of their own, the houses after the fire are all dealt again.
	var before := _town(false, FIRE)
	var after := _after_the_fire_moved(false, before)
	var again := _dealt_again(before, after, FIRE, 45.0)
	assert_true(
		again > before.size() / 4, "only %d of %d were dealt again" % [again, before.size()]
	)


func test_the_same_layout_builds_the_same_town() -> void:
	var first := _town(true, FIRE)
	var second := _town(true, FIRE)
	assert_eq(_dealt_again(first, second, Vector2(-999, -999), 0.0), 0, "two builds differ")


func test_two_plots_keep_their_order_whatever_else_is_tried() -> void:
	var city: RefCounted = HOUSES.new()
	city.b = Builder.new()
	city.own_seeds = true
	var few := [Vector2(10, 46), Vector2(40, 46), Vector2(70, 54)]
	var more := few + [Vector2(20, 54), Vector2(55, 46), Vector2(90, 54), Vector2(100, 46)]
	city._shuffle(few)
	city._shuffle(more)
	var kept := more.filter(func(p: Vector2) -> bool: return p in few)
	assert_eq(kept, few, "the order of three plots changed when four more joined")


func test_dice_are_left_alone_where_a_layout_does_not_ask() -> void:
	var city: RefCounted = HOUSES.new()
	city.b = Builder.new()
	city.rng.seed = 77
	city.deal(12, 5.0, 5.0)
	assert_eq(city.rng.seed, 77, "an old layout builds as it always did")
	city.own_seeds = true
	city.deal(12, 5.0, 5.0)
	var here: int = city.rng.seed
	city.deal(12, 5.0, 6.0)
	assert_true(city.rng.seed != here, "the next plot rolls other dice")
	city.deal(13, 5.0, 5.0)
	assert_true(city.rng.seed != here, "another kind of thing on the same spot does too")
	city.deal(12, 5.0, 5.0)
	assert_eq(city.rng.seed, here, "the same plot always rolls the same")


func test_every_act4_zone_asks_for_its_own_dice() -> void:
	for id: String in ZONES:
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT % id))
		assert_true(
			layout["city"].get("own_seeds", false), "city.own_seeds is on in %s (#346)" % id
		)


func test_a_node_keeps_its_id_from_save_to_save() -> void:
	var taken := {}
	var first: int = BUILD_ZONE.steady_id("Props/LM_great_lens", taken)
	var other: int = BUILD_ZONE.steady_id("Props/LM_lehr", taken)
	var twin: int = BUILD_ZONE.steady_id("Props/LM_great_lens", taken)
	assert_eq(BUILD_ZONE.steady_id("Props/LM_great_lens", {}), first, "the same path, the same id")
	assert_true(first > 0 and other > 0 and first < 0x80000000, "ids are positive and 31 bits")
	assert_true(first != other and twin != first, "no two nodes of a scene share an id")
