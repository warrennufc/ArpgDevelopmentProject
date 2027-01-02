class_name HeroFigure
extends SubViewportContainer
## The hero himself in the middle of his window, lit from one side and wearing what he
## wears. Drag to turn him. Draws only while the window is open.

const EYE_HEIGHT := 1.02
const TURN := 0.012

var gear := WornGear.new()

var _view := SubViewport.new()
var _turntable := Node3D.new()
var _animator := HeroAnimator.new()
var _yaw := 0.0


func _ready() -> void:
	stretch = true
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	_add_light()
	_view.add_child(_turntable)
	var body: Node3D = HeroModel.BODY.instantiate()
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	body.position.y = HeroModel.SETTINGS.boot_sole
	_turntable.add_child(body)
	PainterlyLook.apply(body)
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var held := HeldAxe.new()
	skeleton.add_child(held)
	skeleton.add_child(JointHelpers.new())
	skeleton.add_child(ClothRig.new())
	skeleton.add_child(gear)
	_animator.settings = HeroModel.SETTINGS
	add_child(_animator)
	_animator.setup(skeleton, HeroModel.library())
	# PLACEHOLDER (#11): the axe he carries in the world too, whatever weapon he wears.
	var axe := HeroModel.SPARTH.instantiate() as Node3D
	held.setup(
		_animator, axe, ClipLibrary.read_json(HeroModel.AXE.get_basename() + ".clips.json")["axe"]
	)
	PainterlyLook.apply(axe)
	visibility_changed.connect(_rest_while_hidden)
	_rest_while_hidden()


## His cloth and joints cost time every frame, so nothing of him runs behind a closed window.
func _rest_while_hidden() -> void:
	var shown := is_visible_in_tree()
	_view.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_animator.advance(minf(delta, 0.05), Vector3.ZERO, 0.0, Vector3.ZERO, Vector3.ZERO, true)


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw += motion.relative.x * TURN
		_turntable.rotation.y = _yaw


func _add_light() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0, 0, 0, 0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.42, 0.47, 0.58)
	world.environment.ambient_light_energy = 0.55
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_view.add_child(world)
	for lamp: Array in [
		[Vector3(-28, 42, 0), Color(1.0, 0.86, 0.68), 1.5],
		[Vector3(-18, 205, 0), Color(0.55, 0.7, 1.0), 1.1]
	]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		_view.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 22.0
	camera.position = Vector3(0, EYE_HEIGHT + 0.16, 5.3)
	camera.rotation_degrees.x = -2.5
	camera.current = true
	_view.add_child(camera)
