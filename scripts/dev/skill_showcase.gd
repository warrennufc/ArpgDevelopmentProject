extends Node3D
## Dev stage for skill animations and VFX: a dark test floor, the game's
## isometric camera angle, one class against a Sluagh test enemy.
##
## Run in the editor, or record a clip with Movie Maker:
##   godot --write-movie out.png --fixed-fps 30 res://scenes/dev/skill_showcase.tscn \
##     -- --sequence=warrior --quit
## Sequences: warrior, ranger, mage, their *_alt second setups, status, all.

const CHARACTERS := {
	&"warrior": preload("res://assets/characters/warrior.glb"),
	&"ranger": preload("res://assets/characters/ranger.glb"),
	&"mage": preload("res://assets/characters/mage.glb"),
	&"warrior_alt": preload("res://assets/characters/warrior_alt.glb"),
	&"ranger_alt": preload("res://assets/characters/ranger_alt.glb"),
	&"mage_alt": preload("res://assets/characters/mage_alt.glb"),
}
const ENEMY := preload("res://assets/characters/sluagh.glb")
const SKILL_DIR := "res://data/skills/"
const RESET_SECONDS := 0.35
const TITLES := {
	&"warrior": "Warrior (two-handed axe)",
	&"ranger": "Ranger (bow)",
	&"mage": "Mage (staff)",
	&"warrior_alt": "Warrior (axe and targe)",
	&"ranger_alt": "Ranger (skeans)",
	&"mage_alt": "Mage (wand and focus)",
}
const RANGE := {
	&"warrior": 1.7,
	&"ranger": 5.5,
	&"mage": 5.5,
	&"warrior_alt": 1.4,
	&"ranger_alt": 1.3,
	&"mage_alt": 5.0,
}
const ZOOM := {
	&"warrior": 4.6,
	&"ranger": 5.4,
	&"mage": 5.4,
	&"warrior_alt": 4.4,
	&"ranger_alt": 4.4,
	&"mage_alt": 5.2,
}
const SEQUENCES := {
	&"warrior":
	[&"warrior_basic", &"warrior_basic", &"sundering_strike", &"leap", &"sundering_strike!"],
	&"ranger": [&"ranger_basic", &"ranger_basic", &"blast_shot", &"dash", &"blast_shot!"],
	&"mage": [&"mage_basic", &"mage_basic", &"fireball", &"blink", &"fireball!"],
	&"warrior_alt":
	[&"warrior_basic_1h", &"warrior_basic_1h", &"sundering_strike", &"leap", &"sundering_strike!"],
	&"ranger_alt":
	[
		&"ranger_basic_daggers",
		&"ranger_basic_daggers",
		&"ranger_basic_daggers",
		&"blast_shot_daggers",
		&"dash",
		&"blast_shot_daggers!",
	],
	&"mage_alt": [&"mage_basic_wand", &"mage_basic_wand", &"fireball", &"blink", &"fireball!"],
}

@export var sequence: StringName = &"all"
@export var quit_when_done := false

var fx: SkillFxPlayer
var camera: Camera3D
var hero: FxActor
var enemy: FxActor
var hero_light: OmniLight3D
var caption: Label
var follow := false
var _focus := Vector3.ZERO


func _ready() -> void:
	# Everything on this stage is tweened per rendered frame, not physics.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_read_args()
	_build_stage()
	if sequence == &"status":
		await _status_sheet()
	elif sequence == &"gaits":
		await _gait_parade()
	elif sequence == &"all":
		for cls: StringName in SEQUENCES:
			await _run_class(cls)
	elif SEQUENCES.has(sequence):
		await _run_class(sequence)
	if quit_when_done:
		get_tree().quit()


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sequence="):
			sequence = StringName(arg.get_slice("=", 1))
		elif arg == "--quit":
			quit_when_done = true
		elif arg.begins_with("--speed="):
			# Slow motion for reviewing body mechanics (Movie Maker keeps every frame).
			Engine.time_scale = float(arg.get_slice("=", 1))


func _process(delta: float) -> void:
	if not is_instance_valid(hero) or hero_light == null:
		return
	hero_light.global_position = hero.global_position + Vector3(0, 2.2, 0)
	if follow and is_instance_valid(enemy):
		var mid := (hero.global_position + enemy.global_position) * 0.5
		_focus = _focus.lerp(Vector3(mid.x, 0.0, mid.z), 1.0 - exp(-8.0 * delta))
		_frame(_focus)


# ------------------------------------------------------------------ stage
func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.045, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.32, 0.45)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 1.1
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 0.85)
	moon.light_energy = 0.6
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-55, -30, 0)
	add_child(moon)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	var floor_mat := StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	floor_mat.albedo_texture = tex
	floor_mat.albedo_color = Color(0.2, 0.21, 0.24)
	floor_mat.uv1_scale = Vector3(12, 12, 1)
	floor_mat.roughness = 0.95
	floor_mesh.material = floor_mat
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	add_child(ground)

	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.6
	camera.rotation_degrees = Vector3(-35.264, 45, 0)
	add_child(camera)

	fx = SkillFxPlayer.new()
	fx.camera = camera
	add_child(fx)

	hero_light = OmniLight3D.new()
	hero_light.light_color = Color(1.0, 0.68, 0.38)
	hero_light.light_energy = 2.4
	hero_light.omni_range = 6.5
	add_child(hero_light)

	var ui := CanvasLayer.new()
	add_child(ui)
	caption = Label.new()
	caption.position = Vector2(40, 30)
	caption.add_theme_font_size_override("font_size", 34)
	caption.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	caption.add_theme_constant_override("outline_size", 8)
	ui.add_child(caption)


func _frame(center: Vector3) -> void:
	var focus := center + Vector3(0, 0.9, 0)
	camera.global_position = focus + camera.global_transform.basis.z * 30.0
	# Nudge so the focus lands on the exact screen centre.
	var view := get_viewport().get_visible_rect().size
	var off := camera.unproject_position(focus) - view * 0.5
	var world_per_px := camera.size / view.y
	camera.global_position += (
		(camera.global_transform.basis.x * off.x - camera.global_transform.basis.y * off.y)
		* world_per_px
	)


func _spawn(scene: PackedScene, at: Vector3) -> FxActor:
	var actor := FxActor.new()
	actor.model_scene = scene
	add_child(actor)
	actor.global_position = at
	return actor


func _skill(skill_id: StringName) -> SkillFx:
	return load(SKILL_DIR + String(skill_id) + ".tres") as SkillFx


# ------------------------------------------------------------------ runs
func _run_class(cls: StringName) -> void:
	if hero != null:
		hero.queue_free()
	if enemy != null:
		enemy.queue_free()
	var origin := Vector3(-RANGE[cls] * 0.5, 0, RANGE[cls] * 0.5)
	var dir := Vector3(1, 0, -1).normalized()
	hero = _spawn(CHARACTERS[cls], origin)
	enemy = _spawn(ENEMY, origin + dir * RANGE[cls])
	hero.face(enemy.global_position, 0.0)
	enemy.face(hero.global_position, 0.0)
	camera.size = ZOOM[cls]
	_focus = origin + dir * RANGE[cls] * 0.5
	_frame(_focus)
	follow = true
	caption.text = TITLES[cls]
	await _pause(0.8)
	for step: StringName in SEQUENCES[cls]:
		var kill := String(step).ends_with("!")
		var skill := _skill(StringName(String(step).trim_suffix("!")))
		caption.text = (
			"%s  -  %s%s" % [TITLES[cls], skill.display_name, "  (kill)" if kill else ""]
		)
		await _reset_marks(origin, origin + dir * RANGE[cls])
		if skill.delivery == SkillFx.Delivery.DODGE:
			hero.face(origin + Vector3(-1, 0, -1))  # dodge sideways, up the screen
			await _pause(FxActor.TURN_SECONDS + 0.05)
		await fx.perform(skill, hero, enemy, false, kill)
		await _pause(0.9 if skill.linger_time > 0.0 else 0.45)
		if skill.delivery == SkillFx.Delivery.DODGE:
			await _pause(0.3)
	await _pause(1.4)


## Eases both actors back to their marks (no teleport pops between steps).
func _reset_marks(hero_at: Vector3, enemy_at: Vector3) -> void:
	var moved := (
		hero.global_position.distance_to(hero_at) > 0.02
		or enemy.global_position.distance_to(enemy_at) > 0.02
	)
	if moved:
		var tween := create_tween().set_parallel()
		tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(hero, "global_position", hero_at, RESET_SECONDS)
		tween.tween_property(enemy, "global_position", enemy_at, RESET_SECONDS)
		await tween.finished
	hero.face(enemy_at)
	enemy.face(hero_at)
	await _pause(FxActor.TURN_SECONDS)


## Walk then run for each main kit in turn, moving across the ground at game
## speed so the in-place cycles read as they will in play.
func _gait_parade() -> void:
	var dir := Vector3(1, 0, -1).normalized()
	camera.size = 3.4
	for cls: StringName in [&"warrior", &"ranger", &"mage"]:
		if hero != null:
			hero.queue_free()
		hero = _spawn(CHARACTERS[cls], -dir * 7.0)
		hero.face(hero.global_position + dir, 0.0)
		caption.text = "%s  -  stand" % TITLES[cls]
		_frame(hero.global_position)
		await _pause(1.6)
		for gait: Array in [[&"walk", 1.6, 3.0], [&"run", 5.0, 2.2]]:
			caption.text = "%s  -  %s" % [TITLES[cls], String(gait[0])]
			hero.play(gait[0])
			var t := 0.0
			while t < gait[2]:
				var step := get_process_delta_time()
				t += step
				hero.global_position += dir * float(gait[1]) * step
				_frame(hero.global_position)
				await get_tree().process_frame
		hero.play(hero.idle_animation)
		await _pause(0.6)


func _status_sheet() -> void:
	var names: Array = StatusFx.PRESETS.keys()
	var cols := 4
	camera.size = 8.2
	_frame(Vector3(0, 0, 0))
	caption.text = "Status effects on the enemy"
	hero_light.global_position = Vector3(0, 4, 0)
	hero_light.omni_range = 14.0
	var actors: Array[FxActor] = []
	for i in names.size():
		var col := i % cols
		var row := i / cols
		# lay out in screen space: columns across, rows up the screen
		var across := Vector3(1, 0, -1).normalized() * (col - (cols - 1) * 0.5) * 2.3
		var up_screen := Vector3(-1, 0, -1).normalized() * (1 - row) * 3.4
		var at := across + up_screen
		var actor := _spawn(ENEMY, at)
		actor.face(at + Vector3(1, 0, 1), 0.0)  # toward the camera
		actors.append(actor)
		var label := Label3D.new()
		label.text = String(names[i]).capitalize()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 40
		label.outline_size = 8
		label.pixel_size = 0.006
		add_child(label)
		label.global_position = at + Vector3(0, 2.25, 0)
	await _pause(0.6)
	for round_index in 2:
		for i in names.size():
			StatusFx.apply(actors[i], names[i], 2.6)
		await _pause(3.4)


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
