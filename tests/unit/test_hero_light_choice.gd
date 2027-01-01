extends "res://tests/test_case.gd"
## When the hero's own light shines: on the side, lit or dark, that stands out more (issue #214).

const PLAYER := preload("res://scenes/player/player.tscn")
const COIF := preload("res://assets/models/gear/riveted_coif_soldier.glb")
const HAUBERK := preload("res://assets/models/gear/riveted_hauberk_soldier.glb")


## What HeroLight hears when everything round him and all of him is this light.
func _seen(ground: float, body: float) -> PackedFloat32Array:
	var seen := PackedFloat32Array()
	seen.resize(HeroLight.RING_POINTS + HeroLight.LIMBS.size() * HeroLight.LIMB_POINTS * 2)
	seen.fill(body)
	for i in HeroLight.RING_POINTS:
		seen[i] = ground
	return seen


## The same for a body this light unlit, drawn with the strength it has now. [param lift] is
## what a unit of it really adds here: HeroLight does not know, and goes by its own number.
func _look(light: HeroLight, ground: float, unlit: float, lift := 0.031) -> void:
	var lit := PicturePatch.luminance(unlit) + lift * light.strength
	light._on_seen(_seen(ground, PicturePatch.lightness_of(lit)), light.strength, light._jumps)


## A run of looks, with the light easing between them as in play.
func _run(light: HeroLight, looks: int, ground: float, unlit: float, lift := 0.031) -> void:
	for i in looks:
		_look(light, ground, unlit, lift)
		for tick in 15:
			light._shine(
				move_toward(
					light.strength, light._wanted, light.ease_rate * HeroLight.LOOK_EVERY / 15.0
				)
			)


func _strength(light: HeroLight, ground: float, unlit: float, lit := false) -> float:
	return light.strength_for(ground, PicturePatch.luminance(unlit), 0.0, lit)


func test_it_stays_out_where_he_is_a_dark_figure_already() -> void:
	var light := HeroLight.new()
	assert_eq(_strength(light, 55.0, 37.0), 0.0, "pale grass")
	assert_eq(_strength(light, 48.0, 28.0), 0.0, "sand")
	assert_eq(_strength(light, 45.0, 27.0), 0.0, "pale cave floor")
	assert_true(_strength(light, 34.0, 34.0) > 0.0, "ground as light as he is")
	light.free()


## Whatever it picks has to leave him about as far from the ground as he can be.
func test_it_takes_the_side_that_stands_out_more() -> void:
	var light := HeroLight.new()
	for ground in range(5, 75, 5):
		for unlit in range(15, 45, 5):
			var picked := _strength(light, ground, unlit)
			var as_lit := PicturePatch.lightness_of(
				PicturePatch.luminance(unlit) + light.lift_per_strength * light.strongest
			)
			var best := maxf(absf(ground - unlit), absf(as_lit - ground))
			var got := PicturePatch.lightness_of(
				PicturePatch.luminance(unlit) + light.lift_per_strength * picked
			)
			assert_true(
				absf(got - ground) >= minf(best, light.above_ground) - light.switch_margin - 0.01,
				"ground %d, body %d" % [ground, unlit]
			)
	light.free()


func test_it_lights_him_only_as_much_as_it_takes() -> void:
	var light := HeroLight.new()
	var dark_road := _strength(light, 15.0, 25.0)
	var close_match := _strength(light, 24.0, 25.0)
	assert_true(dark_road > 0.0 and close_match > dark_road)
	assert_almost_eq(_strength(light, 5.0, 40.0), light.weakest)
	assert_almost_eq(_strength(light, 34.5, 30.0), light.strongest)
	light.free()


func test_it_does_not_flicker_at_the_border() -> void:
	var light := HeroLight.new()
	assert_true(_strength(light, 38.0, 30.0, true) > 0.0, "on stays on")
	assert_eq(_strength(light, 38.0, 30.0), 0.0, "off stays off")
	light.free()


## His own light must not talk him out of itself: lit, judged, put out, judged, lit again.
func test_on_even_ground_it_makes_up_its_mind() -> void:
	for lift: float in [0.018, 0.021, 0.031, 0.044]:
		for ground in range(20, 60, 3):
			for unlit in range(18, 46, 4):
				var light := HeroLight.new()
				var switches := 0
				for i in 24:
					var was := light._wanted > 0.0
					_run(light, 1, ground, unlit, lift)
					switches += int(i > 0 and was != (light._wanted > 0.0))
				var case := "ground %d, body %d, lift %s" % [ground, unlit, lift]
				assert_true(switches <= 1, case)
				light.free()


## Dark mail takes up less of the light than the rags do. Judged by the number for the rags, he
## went on and off for ever on ground of 29 and 30.
func test_in_dark_mail_it_makes_up_its_mind_too() -> void:
	for lift: float in [0.0156, 0.017, 0.024]:
		for ground in range(26, 34):
			for tenths in range(220, 248, 3):
				var light := HeroLight.new()
				light.lift_per_strength = HeroLight.LIFT_IN_MAIL
				var switches := 0
				for i in 60:
					var was := light._wanted > 0.0
					_run(light, 1, ground, tenths / 10.0, lift)
					switches += int(i > 0 and was != (light._wanted > 0.0))
				var case := "ground %d, body %.1f, lift %s" % [ground, tenths / 10.0, lift]
				assert_true(switches <= 1, case)
				light.free()


func test_body_armour_changes_what_it_reckons_with() -> void:
	var player: Player = PLAYER.instantiate()
	tree.root.add_child(player)
	var model := player.model
	model.gear.wear(WornGear.Slot.HEAD, COIF)
	assert_almost_eq(model.light.lift_per_strength, HeroLight.LIFT_IN_RAGS, 0.0001, "a cap")
	assert_almost_eq(model.light.dark_parts_above, HeroLight.DARK_PARTS_IN_RAGS, 0.0001, "a cap")
	model.gear.wear(WornGear.Slot.CHEST, HAUBERK)
	assert_almost_eq(model.light.lift_per_strength, HeroLight.LIFT_IN_MAIL, 0.0001, "mail")
	assert_eq(model.light.dark_parts_above, HeroLight.OFF, "mail has no pale shirt")
	model.gear.take_off(WornGear.Slot.CHEST)
	assert_almost_eq(model.light.lift_per_strength, HeroLight.LIFT_IN_RAGS, 0.0001, "off")
	assert_almost_eq(model.light.dark_parts_above, HeroLight.DARK_PARTS_IN_RAGS, 0.0001, "off")
	player.free()


## Him from behind as measured at a run in Kilfarrow: a pale shirt that takes up the light,
## less of it the stronger it gets, and shorts, legs and hair that hardly do.
## [param shirt] is its share of the points, [param legs] what a unit of light adds to the rest.
func _run_from_behind(
	light: HeroLight, looks: int, ground: float, shirt := 0.55, legs := 0.016
) -> void:
	for i in looks:
		var seen := _seen(ground, _legs(light, legs))
		var lit := 0.11 * light.strength / (1.0 + 0.2 * light.strength)
		var pale := PicturePatch.lightness_of(PicturePatch.luminance(32.0) + lit)
		for point in int((seen.size() - HeroLight.RING_POINTS) * shirt):
			seen[HeroLight.RING_POINTS + point] = pale
		light._on_seen(seen, light.strength, light._jumps)
		light._shine(
			move_toward(light.strength, light._wanted, light.ease_rate * HeroLight.LOOK_EVERY)
		)


func _legs(light: HeroLight, lift := 0.016) -> float:
	return PicturePatch.lightness_of(PicturePatch.luminance(22.0) + lift * light.strength)


## His shirt alone once brought him 20 over the ground on average, and the light sank to its
## weakest while the rest of him was as dark as the street (issue #440).
func test_a_pale_shirt_does_not_put_out_the_light_on_his_legs() -> void:
	for ground in range(8, 24, 3):
		var light := HeroLight.new()
		_run_from_behind(light, 12, ground)
		assert_true(_legs(light) - ground >= light.dark_parts_above - 1.0, "legs on %d" % ground)
		light.free()


## Also where his legs take up half as much again as the light reckons with.
func test_from_behind_the_light_holds_still_on_even_ground() -> void:
	for shirt: float in [0.3, 0.55, 0.7]:
		for legs: float in [0.016, 0.03, 0.045]:
			for ground in range(8, 36, 3):
				var light := HeroLight.new()
				_run_from_behind(light, 20, ground, shirt, legs)
				var was := light.strength
				for i in 8:
					_run_from_behind(light, 1, ground, shirt, legs)
					var case := "ground %d, shirt %s, legs %s" % [ground, shirt, legs]
					assert_almost_eq(light.strength, was, 0.1, case)
				light.free()


func test_from_behind_it_still_goes_out_on_pale_ground() -> void:
	for pale: float in [54.0, 58.0, 65.0]:
		var light := HeroLight.new()
		_run_from_behind(light, 10, 20.0)
		assert_true(light.strength > 1.0)
		_run_from_behind(light, 10, pale)
		assert_almost_eq(light.strength, 0.0, 0.001, "on %s" % pale)
		light.free()


## Once a single odd look lit him on sand, and he stayed lit, as light as the sand.
func test_one_stray_look_on_a_run_over_sand_does_not_light_him() -> void:
	var light := HeroLight.new()
	_run(light, 6, 48.0, 28.0)
	for stray: float in [45.0, 48.0]:
		_run(light, 1, 48.0, stray)
		assert_almost_eq(light.strength, 0.0, 0.001, "a stray look at %s" % stray)
		_run(light, 4, 48.0, 28.0)
	_run(light, 1, 30.0, 28.0)
	assert_almost_eq(light.strength, 0.0, 0.001, "one dark patch")
	light.free()


func test_off_a_dark_road_onto_pale_ground_the_light_goes_out() -> void:
	for pale: float in [44.0, 48.0, 58.0]:
		var light := HeroLight.new()
		_run(light, 6, 25.0, 28.0)
		assert_true(light.strength > 0.0)
		_run(light, 8, pale, 28.0)
		assert_almost_eq(light.strength, 0.0, 0.001, "within two seconds on %s" % pale)
		light.free()


func test_onto_dark_ground_it_is_on_within_a_second() -> void:
	var light := HeroLight.new()
	_run(light, 6, 55.0, 28.0)
	assert_almost_eq(light.strength, 0.0)
	_run(light, 4, 25.0, 28.0)
	assert_true(light.strength > 1.0)
	light.free()


## Where he is very dark the estimate of him unlit is poor. It must not talk him out of a
## light in which he plainly stands clear of the ground.
func test_plainly_lit_he_stays_lit() -> void:
	var light := HeroLight.new()
	_run(light, 6, 23.0, 24.0)
	for i in 6:
		light._on_seen(_seen(23.0, 33.0), light.strongest, light._jumps)
	assert_true(PicturePatch.lightness_of(maxf(light._average(light._unlits), 0.0)) < 10.0)
	assert_true(light._wanted > 0.0)
	light.free()


func test_patchy_ground_does_not_switch_it() -> void:
	var light := HeroLight.new()
	_run(light, 4, 30.0, 30.0)
	for ground: float in [36.0, 46.0, 31.0, 30.0, 47.0, 33.0]:
		_run(light, 1, ground, 30.0)
		assert_true(light._wanted > 0.0, "patchy ground: %s" % ground)
	light.free()


func test_a_jump_forgets_the_old_place() -> void:
	var light := HeroLight.new()
	_run(light, 6, 55.0, 28.0)
	light.snap()
	_look(light, 25.0, 28.0)
	assert_true(light.strength > 0.0, "judged by the new place alone")
	light.free()


func test_a_fall_and_a_blink_are_not_read() -> void:
	var player: Player = PLAYER.instantiate()
	tree.root.add_child(player)
	var light := player.model.light
	assert_true(light._can_be_read())
	player.model.reactions.react(
		player.global_transform, player.global_position + Vector3.FORWARD, HitReactions.Weight.KILL
	)
	player.model._process(0.01)
	assert_true(light.held, "dead: drawn on the ground, the skeleton still standing")
	assert_false(light._can_be_read())
	player.model.reactions.revive()
	player.model._process(0.01)
	assert_true(light._can_be_read())
	light._body.visible = false
	assert_false(light._can_be_read(), "gone in a Blink")
	player.free()
