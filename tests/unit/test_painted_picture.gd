extends "res://tests/test_case.gd"
## The painted picture over every zone (docs/art/painted-picture.md).

const PLAYER := preload("res://scenes/player/player.tscn")
const KEYS := ["dark", "mid", "light", "exposure", "paint", "own_hue", "warm_ground"]


func after_each() -> void:
	PaintedPicture.on = true


func test_every_zone_has_a_whole_look_of_its_own() -> void:
	var looks := PaintedPicture.looks()
	for name: String in TestMenu.ZONES:
		var path := TestMenu.zone_scene(name)
		var zone: Node = (load(path) as PackedScene).instantiate()
		assert_true(zone.get_meta("zone_id", "") in looks, "no look for " + path)
		zone.free()
	for id: String in looks:
		for key: String in KEYS:
			assert_true(key in looks[id], "%s has no %s" % [id, key])
		for key: String in ["dark", "mid", "light"]:
			assert_true(Color.html_is_valid(looks[id][key]), "%s %s" % [id, key])
		var dark := Color(looks[id]["dark"] as String).get_luminance()
		var mid := Color(looks[id]["mid"] as String).get_luminance()
		assert_true(dark < mid, id + " darkens")
		assert_true(mid < Color(looks[id]["light"] as String).get_luminance(), id + " lightens")


func test_a_place_without_a_look_gets_the_sandbox() -> void:
	assert_eq(PaintedPicture.look_of("nowhere"), PaintedPicture.looks()["sandbox"])


func test_it_lights_the_hero_while_it_is_on_and_lets_go_when_off() -> void:
	var player: Player = PLAYER.instantiate()
	tree.root.add_child(player)
	var picture := PaintedPicture.new()
	picture.hero = player
	tree.root.add_child(picture)
	await tree.process_frame
	var light := player.model.light
	assert_true(light.always_lit, "lit")
	assert_almost_eq(light.seen_through, PaintedPicture.gain(picture.look), 0.0001)
	PaintedPicture.on = false
	assert_false(light.always_lit, "his own judgement again")
	assert_almost_eq(light.seen_through, 1.0)
	picture.free()
	player.free()


func test_always_lit_never_leaves_him_dark() -> void:
	var light := HeroLight.new()
	var pale := light.strength_for(55.0, PicturePatch.luminance(37.0), 0.0, false)
	assert_eq(pale, 0.0, "on pale ground he is the dark figure")
	light.always_lit = true
	for ground in range(5, 80, 5):
		var strength := light.strength_for(ground, PicturePatch.luminance(30.0), 0.0, false)
		assert_true(strength >= light.weakest, "lit on ground of %d" % ground)
	light.free()
