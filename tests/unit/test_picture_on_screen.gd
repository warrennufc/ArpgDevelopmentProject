extends "res://tests/test_case.gd"
## Where the painted picture lies in the game and how F2 takes it off (#481), and that the
## two places its contrast curve is written in, script and shader, say the same.

const MAIN := "res://scenes/main/main.tscn"


func after_each() -> void:
	PaintedPicture.on = true


func test_the_game_is_painted_under_everything_else_on_the_screen() -> void:
	var game: Node = (load(MAIN) as PackedScene).instantiate()
	tree.root.add_child(game)
	await tree.process_frame
	var pictures: Array[CanvasLayer] = []
	var others: Array[CanvasLayer] = []
	for layer: CanvasLayer in tree.root.find_children("*", "CanvasLayer", true, false):
		if layer is PaintedPicture:
			pictures.append(layer)
		else:
			others.append(layer)
	assert_eq(pictures.size(), 1, "one picture in the game:")
	assert_true(others.size() > 0, "and a HUD over it")
	for picture: PaintedPicture in pictures:
		assert_true(picture.get_parent() is IsometricCamera, "the camera rig carries it")
		assert_true(picture.hero is Player, "its light gathers round the hero")
		assert_true(picture._rect.visible, "it is on")
		for layer in others:
			assert_true(layer.layer > picture.layer, "%s lies over it" % layer.name)
	game.free()


func test_f2_takes_it_off_and_puts_it_back() -> void:
	var menu := TestMenu.new()
	tree.root.add_child(menu)
	var picture := PaintedPicture.new()
	tree.root.add_child(picture)
	var key := InputEventKey.new()
	key.keycode = KEY_F2
	key.pressed = true
	for shown: bool in [false, true]:
		menu._unhandled_key_input(key)
		assert_eq(picture._rect.visible, shown)
	picture.free()
	menu.free()


## The hero's light is set by the curve in the script, and drawn by the one in the shader.
## Whoever changes one of them has to change both, and this test. The shader bends the
## result twice more, which the script leaves out (#498).
func test_script_and_shader_bend_the_contrast_alike() -> void:
	var curve := "float deep = pow(clamp(l * light, 0.0, 1.0) / pivot, contrast) * pivot;"
	assert_true(curve in PaintedPicture.SHADER.code, "the shader's curve is the one below")
	var picture := PaintedPicture.new()
	tree.root.add_child(picture)
	for id: String in PaintedPicture.looks():
		picture.wear(PaintedPicture.look_of(id))
		var given := {}
		for uniform: String in ["pivot", "contrast", "exposure"]:
			given[uniform] = picture._paint.get_shader_parameter(uniform)
			assert_not_null(given[uniform], uniform + " is handed to the shader")
		if given.values().has(null):
			break
		for level: float in [0.1, 0.25, PaintedPicture.HERO_LEVEL, 0.7]:
			var lit := clampf(level * given["exposure"], 0.0, 1.0)
			var drawn: float = pow(lit / given["pivot"], given["contrast"]) * given["pivot"]
			var ours := PaintedPicture.level_after(level, picture.look)
			assert_almost_eq(ours, drawn, 0.002, "%s at %.2f:" % [id, level])
	picture.free()
