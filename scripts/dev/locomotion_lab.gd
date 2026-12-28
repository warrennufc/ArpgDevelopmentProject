class_name LocomotionLab
extends Node3D
## Try out and film the hero's movement animation.
##
## Run the scene from the editor to play: WASD with the mouse to aim, C swaps to
## click to move and back, Space leaps, Q dashes, E blinks, 1 to 5 set the speed.
##
## To film scripted scenarios (needs a display, or xvfb-run):
##   godot --rendering-method gl_compatibility res://scenes/dev/locomotion_lab.tscn -- \
##     --scenario=all --out=/tmp/frames --body=/path/castaway.glb --compare --old=/path/old.glb
## Options: --camera=game|side, --size=18 (screen height in metres; 5 is a close-up),
## --slow=4, --fps=30, --seconds=2 --from=1 (only part of it), --marks (planted feet).

const PITCH := -35.264
const YAW := 45.0
const TICK := 1.0 / 60.0
const LANE_GAP := 2.2
const DODGE_KEYS := {KEY_SPACE: &"leap", KEY_Q: &"dash", KEY_E: &"blink"}

@export_file("*.glb") var body_path := "res://docs/art/blender/export/emberfall_castaway.glb"
@export_file("*.glb") var clips_path := "res://assets/animation/hero_locomotion.glb"
@export_file("*.glb") var dodges_path := "res://assets/animation/hero_dodges.glb"
@export var settings: LocomotionSettings = preload("res://data/animation/hero_locomotion.tres")

var _options := {}
var _camera := Camera3D.new()
var _capsule := LocomotionScenarios.Capsule.new()
var _animator := HeroAnimator.new()
var _model: Node3D
var _legacy: LegacyHero
var _legacy_model: Node3D
var _marks: Array[MeshInstance3D] = []
var _player: Player
var _dodge_covered := 0.0


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	_build_stage()
	_model = _load_body()
	add_child(_animator)
	_animator.settings = settings
	_animator.setup(_skeleton(_model), _load_library())
	if _options.has("marks"):
		_add_marks()
	if _options.has("scenario"):
		_film()
	else:
		_play()


func _option(key: String, fallback: String) -> String:
	return _options.get(key, fallback)


func _load_library() -> ClipLibrary:
	var library := ClipLibrary.new()
	if _options.has("base"):
		library.add(_options["base"])
	library.add(_option("clips", clips_path))
	var dodges := _option("dodges", dodges_path)
	if FileAccess.file_exists(dodges) or ResourceLoader.exists(dodges):
		library.add(dodges)
	return library


func _load_body() -> Node3D:
	var path := _option("body", body_path)
	var body: Node3D
	if path.begins_with("res://"):
		# The bodies live in a folder Godot does not import.
		path = ProjectSettings.globalize_path(path)
	body = ClipLibrary.load_scene(path)
	add_child(body)
	var skeleton := _skeleton(body)
	skeleton.add_child(JointHelpers.new())
	skeleton.add_child(ClothRig.new())
	return body


static func _skeleton(body: Node) -> Skeleton3D:
	return body.find_children("*", "Skeleton3D", true, false)[0]


# --- Playing ---------------------------------------------------------------


func _play() -> void:
	_player = preload("res://scenes/player/player.tscn").instantiate()
	add_child(_player)
	# The lab drives its own body and dodges, so the game's stand aside.
	_player.model.hide()
	_player.model.set_process(false)
	_animator.breath = (_player.get_node(^"BreathEmitter") as BreathEmitter).cycle
	InputMap.action_erase_events("dodge")
	InputMap.action_erase_events("attack_primary")
	# Runs after the player's own tick, so the body never trails the capsule.
	process_physics_priority = 1


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	var dodging := _animator.state == HeroAnimator.State.DODGING
	# The dodge owns the capsule until the player may move again.
	_player.set_physics_process(not dodging or _animator.dodge.can_cancel())
	if dodging:
		var covered := _animator.dodge.travel(_animator.dodge.seconds + delta)
		_player.position += _animator.dodge.direction * (covered - _dodge_covered)
		if not _animator.dodge.can_cancel():
			_player.velocity = Vector3.ZERO
			_player.rotation.y = Player.facing_yaw(_animator.dodge.direction)
		_dodge_covered = covered
	_animator.advance(
		delta,
		_player.position,
		_player.rotation.y,
		_player.velocity,
		_wish(),
		_player.control_scheme == Player.ControlScheme.WASD_MOUSE_AIM
	)
	_model.transform = Transform3D(_player.basis.rotated(Vector3.UP, PI), _player.position)
	_model.visible = not _animator.is_hidden()
	_look_at(_player.position)
	_update_marks()


## The velocity the player is asking for: issue #57 can expose this from Player.
func _wish() -> Vector3:
	var speed := _player.get_effective_move_speed()
	if _player.has_move_target():
		return _player.velocity.normalized() * speed
	var keys := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return IsometricCamera.screen_to_world_direction(keys, _player.camera_yaw_degrees) * speed


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _player == null or not key.pressed or key.echo:
		return
	if key.keycode in DODGE_KEYS:
		var kind: StringName = DODGE_KEYS[key.keycode]
		var toward := _wish()
		if toward == Vector3.ZERO:
			toward = -_player.basis.z
		_dodge_covered = 0.0
		_animator.play_dodge(kind, toward, LocomotionScenarios.Capsule.DODGE_METRES[kind])
	elif key.keycode == KEY_C:
		_player.release_movement_input()
		_player.control_scheme = (1 - _player.control_scheme) as Player.ControlScheme
	elif key.keycode >= KEY_1 and key.keycode <= KEY_5:
		_player.move_speed = [1.8, 3.0, 4.5, 6.0, 9.0][key.keycode - KEY_1]


# --- Filming ---------------------------------------------------------------


func _film() -> void:
	var out := _option("out", "user://locomotion")
	if _options.has("compare"):
		_legacy_model = _load_body()
		_legacy = LegacyHero.new(_skeleton(_legacy_model), ClipLibrary.open(_option("old", "")))
		_label(_legacy_model, "OLD")
		_label(_model, "NEW")
	await get_tree().process_frame
	var wanted: Array[StringName] = LocomotionScenarios.ALL
	if _option("scenario", "all") != "all":
		wanted = []
		for scenario in _option("scenario", "").split(","):
			wanted.append(StringName(scenario))
	for scenario in wanted:
		await _film_one(scenario, out.path_join(scenario))
	get_tree().quit()


func _film_one(scenario: StringName, folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_capsule = LocomotionScenarios.Capsule.new()
	_animator.reset(Vector3.ZERO, 0.0)
	var step := 1.0 / float(_option("fps", "30")) / float(_option("slow", "1"))
	var ticks := maxi(roundi(step / TICK), 1)
	var from := float(_option("from", "0"))
	var length := float(_option("seconds", str(LocomotionScenarios.LENGTHS[scenario])))
	var t := 0.0
	var frame := 0
	while t < from + length:
		for _i in ticks:
			_tick(scenario, t, step / ticks)
			t += step / ticks
		if t < from:
			continue
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [folder, frame], 0.92)
		frame += 1


func _tick(scenario: StringName, t: float, delta: float) -> void:
	var before := _capsule.position
	_capsule.drive(_animator, LocomotionScenarios.inputs_for(scenario, t, delta), delta)
	_model.visible = not _animator.is_hidden()
	var aside := _camera.basis.x * (LANE_GAP * 0.5) if _legacy != null else Vector3.ZERO
	var turn := Basis(Vector3.UP, _capsule.facing + PI)
	_model.transform = Transform3D(turn, _capsule.position + aside)
	if _legacy != null:
		_legacy.advance(delta, ((_capsule.position - before) / delta).limit_length(12.0))
		_legacy_model.transform = Transform3D(turn, _capsule.position - aside)
	_look_at(_capsule.position)
	_update_marks(aside)


# --- Stage -----------------------------------------------------------------


func _look_at(point: Vector3) -> void:
	_camera.position = point + Vector3.UP * 0.9 + _camera.basis.z * 40.0


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.18, 0.2)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.78, 0.9)
	environment.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 15, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = plane
	floor_mesh.material_override = _grid()
	ground.add_child(floor_mesh)
	add_child(ground)
	var side := _option("camera", "game") == "side"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = float(_option("size", "3.2" if side else "18"))
	_camera.far = 200.0
	_camera.rotation_degrees = Vector3(-6, 0, 0) if side else Vector3(PITCH, YAW, 0)
	add_child(_camera)
	_camera.make_current()


## Half-metre squares, which make a sliding foot easy to see.
static func _grid() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 edge = abs(fract(at.xz * 2.0) - 0.5);
	float line = step(0.485, max(edge.x, edge.y));
	ALBEDO = mix(vec3(0.20, 0.21, 0.20), vec3(0.42, 0.43, 0.40), line);
	ROUGHNESS = 1.0;
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


static func _label(body: Node3D, text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.004
	label.position = Vector3(0, 2.2, 0)
	body.add_child(label)


func _add_marks() -> void:
	for _side in 2:
		var mark := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.06
		disc.bottom_radius = 0.06
		disc.height = 0.01
		mark.mesh = disc
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(0.3, 0.9, 1.0)
		paint.no_depth_test = true
		mark.material_override = paint
		add_child(mark)
		_marks.append(mark)


func _update_marks(aside := Vector3.ZERO) -> void:
	for side in _marks.size():
		var foot := _animator.feet[side]
		_marks[side].visible = foot.mode == HeroFoot.Mode.PLANTED
		_marks[side].position = foot.position + aside
