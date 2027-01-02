class_name MobMotionStage
extends Node3D
## Films procedural creatures for review. Not part of the game.
##
## Run with user arguments after "--":
##   --creature=shellback_crab|each_uisce  --shot=<name in SHOTS>
##   --view=game|close|side  --slow=0.25  --rigid  --label=TEXT
##   --ticks=60 (mover on 60 Hz physics with interpolation off, as the project
##   is set today; without it 120 Hz with interpolation, as PR 107 will)
## See tools/animation/capture_mobs.sh for the full set.

## Each beat: seconds, speed (m/s), travel course (degrees, 0 = away from the
## nose at yaw 0), facing (degrees), action. Actions: attack, light, heavy,
## break (enough in one blow to stagger an elite), notice (sees the hero), die. bend_left and bend_right
## run a curve instead, whatever course and facing say.
const SHOTS := {
	"shellback_crab/rest":
	[
		[6.0, 0.0, 0, 170, ""],
		[0.3, 0.0, 0, 170, "notice"],
		[1.2, 2.4, 80, 170, ""],
		[0.6, 0.0, 0, 170, ""],
		[2.4, 0.0, 0, 170, "attack"],
	],
	"shellback_crab/slow_notice":
	[[0.4, 0.0, 0, 170, ""], [0.3, 0.0, 0, 170, "notice"], [1.2, 2.4, 80, 170, ""]],
	"shellback_crab/move":
	[
		[0.7, 0.0, 135, 200, ""],
		[2.2, 1.3, 120, 200, ""],
		[2.2, 3.2, 120, 200, ""],
		[1.6, 2.4, 165, 200, ""],
		[0.9, 0.0, 165, 200, ""],
		[1.7, 0.0, 165, 60, ""],
		[1.8, 2.6, 330, 60, ""],
		[0.9, 0.0, 330, 60, ""],
	],
	"shellback_crab/rough":
	[[0.4, 0.0, 120, 200, ""], [5.0, 1.8, 120, 200, ""], [0.8, 0.0, 120, 200, ""]],
	"shellback_crab/fight":
	[
		[0.6, 0.0, 0, 170, ""],
		[0.6, 0.0, 0, 170, "light"],
		[0.6, 0.0, 0, 170, "light"],
		[1.1, 0.0, 0, 170, "heavy"],
		[2.3, 0.0, 0, 170, "attack"],
		[0.5, 0.0, 0, 170, "light"],
		[3.0, 0.0, 0, 170, "die"],
	],
	"shellback_crab/slow_gait":
	[[0.2, 0.0, 120, 200, ""], [1.5, 1.3, 120, 200, ""], [1.2, 3.2, 120, 200, ""]],
	"shellback_crab/slow_fight":
	[
		[0.2, 0.0, 0, 170, ""],
		[0.35, 0.0, 0, 170, "light"],
		[0.75, 0.0, 0, 170, "heavy"],
		[1.8, 0.0, 0, 170, "attack"],
		[2.3, 0.0, 0, 170, "die"],
	],
	"shellback_crab/slow_interrupt":
	[
		[0.2, 0.0, 0, 170, ""],
		[0.7, 0.0, 0, 170, "attack"],
		[1.2, 0.0, 0, 170, "heavy"],
		[0.72, 0.0, 0, 170, "attack"],
		[2.3, 0.0, 0, 170, "die"],
	],
	"shellback_crab/slow_side_hit":
	[[0.2, 0.0, 0, 170, ""], [0.74, 0.0, 0, 170, "attack"], [1.3, 0.0, 0, 170, "behind"]],
	"shellback_crab/run_death":
	[[0.2, 0.0, 120, 200, ""], [1.4, 3.2, 120, 200, ""], [3.0, 0.0, 120, 200, "die"]],
	"each_uisce/rest":
	[
		[6.0, 0.0, 0, 170, ""],
		[0.3, 0.0, 0, 170, "notice"],
		[1.0, 2.0, 170, 170, ""],
		[0.6, 0.0, 0, 170, ""],
		[2.4, 0.0, 0, 170, "attack"],
	],
	"each_uisce/slow_notice":
	[[0.4, 0.0, 0, 170, ""], [0.3, 0.0, 0, 170, "notice"], [1.0, 2.0, 170, 170, ""]],
	"each_uisce/move":
	[
		[0.7, 0.0, 0, -90, ""],
		[2.6, 1.6, -90, -90, ""],
		[2.0, 4.0, -90, -90, ""],
		[2.2, 7.5, -90, -90, ""],
		[1.4, 6.0, 60, 60, ""],
		[1.2, 0.0, 60, 60, ""],
		[2.0, 0.0, 60, 230, ""],
		[1.6, 1.6, 230, 230, ""],
	],
	"each_uisce/canter":
	[
		[0.4, 0.0, 0, -90, ""],
		[1.4, 5.0, -90, -90, ""],
		[2.0, 5.0, 0, 0, "bend_left"],
		[2.6, 5.0, 0, 0, "bend_right"],
		[0.8, 0.0, 0, 0, "bend_right"],
	],
	"each_uisce/slow_canter":
	[
		[0.2, 0.0, 0, -60, ""],
		[0.8, 5.0, -60, -60, ""],
		[1.3, 5.0, 0, 0, "bend_left"],
		[1.3, 5.0, 0, 0, "bend_right"],
	],
	"each_uisce/rough":
	[[0.4, 0.0, 0, -90, ""], [3.2, 1.8, -90, -90, ""], [2.2, 4.2, -90, -90, ""]],
	"each_uisce/fight":
	[
		[0.6, 0.0, 0, 170, ""],
		[0.6, 0.0, 0, 170, "light"],
		[2.7, 0.0, 0, 170, "attack"],
		[0.5, 0.0, 0, 170, "heavy"],
		[0.5, 0.0, 0, 170, "heavy"],
		[1.7, 0.0, 0, 170, "heavy"],
		[3.6, 0.0, 0, 170, "die"],
	],
	"each_uisce/slow_gait":
	[
		[0.2, 0.0, -90, -90, ""],
		[1.6, 1.6, -90, -90, ""],
		[1.1, 4.0, -90, -90, ""],
		[1.3, 7.5, -90, -90, ""],
	],
	"each_uisce/slow_fight":
	[
		[0.2, 0.0, 0, 170, ""],
		[2.0, 0.0, 0, 170, "attack"],
		[0.25, 0.0, 0, 170, "heavy"],
		[0.25, 0.0, 0, 170, "heavy"],
		[1.0, 0.0, 0, 170, "heavy"],
		[2.7, 0.0, 0, 170, "die"],
	],
	"each_uisce/slow_interrupt":
	[
		[0.2, 0.0, 0, 170, ""],
		[0.76, 0.0, 0, 170, "attack"],
		[1.5, 0.0, 0, 170, "break"],
		[0.76, 0.0, 0, 170, "attack"],
		[2.7, 0.0, 0, 170, "die"],
	],
	"each_uisce/run_death":
	[[0.2, 0.0, -90, -90, ""], [2.0, 7.5, -90, -90, ""], [3.6, 0.0, -90, -90, "die"]],
}
const TELEGRAPH := Color(0.878, 0.208, 0.169)
## Maximum life of the filmed mob: three heavy blows of 25 stagger an elite.
const LIFE := 240.0
const FLOOR_HALF := 45.0
## Turning speed (radians a second) in a bend.
const BEND := 1.2
## Slowing down (m/s^2) of a body killed at a run.
const DEAD_BRAKE := 14.0

var creature: ProceduralCreature
var _mover: Node3D
var _options := {}
var _beats: Array = []
var _beat: int = -1
var _beat_left: float = 0.0
var _speed: float = 0.0
var _course: float = 0.0
var _rough := false
## Outline of the danger area, full size from the first frame, and the fill that
## grows to meet it at contact.
var _ring: MeshInstance3D
var _fill: MeshInstance3D
var _ring_left: float = 0.0
var _ring_total: float = 1.0
var _spark: MeshInstance3D
var _spark_left: float = 0.0
var _label: Label
var _focus: Node3D
var _worst_miss: float = 0.0

@onready var rig: IsometricCamera = $CameraRig


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		_options[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	Engine.physics_ticks_per_second = int(_options.get("ticks", "120"))
	get_tree().physics_interpolation = not _options.has("ticks")
	# Switched on late, interpolation would leave the sun at its default angle.
	var sun: Node3D = $Sun
	sun.global_transform = sun.global_transform.orthonormalized()
	sun.reset_physics_interpolation()
	var who: String = _options.get("creature", "shellback_crab")
	var shot: String = _options.get("shot", "move")
	_beats = SHOTS["%s/%s" % [who, shot]]
	_rough = shot == "rough"
	Engine.time_scale = float(_options.get("slow", "1"))
	_make_floor()
	_mover = Node3D.new()
	add_child(_mover)
	_mover.rotation_degrees.y = -_beats[0][3]
	creature = load("res://scenes/world/mobs/%s.tscn" % who).instantiate()
	creature.max_life = LIFE
	creature.rigid = _options.has("rigid")
	_mover.add_child(creature)
	creature.set_ground_height(height_at)
	creature.snap()
	creature.attack_started.connect(_on_attack_started)
	creature.attack_cancelled.connect(func(_move: KeyedMove) -> void: _ring_left = 0.0)
	_make_props(shot == "fight")
	_aim_camera()


func _physics_process(delta: float) -> void:
	_beat_left -= delta
	if _beat_left <= 0.0:
		_next_beat()
	var beat: Array = _beats[_beat]
	var brake := DEAD_BRAKE if creature.dead else 9.0
	_speed = move_toward(_speed, 0.0 if creature.dead else float(beat[1]), brake * delta)
	var bend := BEND * (int(beat[4] == "bend_left") - int(beat[4] == "bend_right"))
	if bend != 0.0:
		_course += bend * delta
	else:
		_course = rotate_toward(_course, deg_to_rad(-float(beat[2])), 5.0 * delta)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _course)
	var at := _mover.position + ahead * (_speed * delta)
	at.y = height_at(at)
	_mover.position = at
	var facing := _course if bend != 0.0 else deg_to_rad(-float(beat[3]))
	# The facing is locked through a wind-up, so the blow lands where it was shown.
	if not creature.dead and _ring_left <= 0.0:
		_mover.rotation.y = rotate_toward(_mover.rotation.y, facing, 3.2 * delta)


func _process(delta: float) -> void:
	for i in creature.rig.feet.size():
		if creature.rig.states[i] == LegRig.State.DOWN and not creature.rigid:
			var miss := creature.drawn_foot(i).distance_to(creature.rig.feet[i])
			_worst_miss = maxf(_worst_miss, miss)
	_ring_left -= delta
	_ring.visible = _ring_left > 0.0
	_fill.visible = _ring.visible
	if _ring.visible:
		var grown := 1.0 - _ring_left / _ring_total
		_fill.scale = Vector3(grown, 1.0, grown)
	_spark_left -= delta
	_spark.visible = _spark_left > 0.0


## Hummocks and stones for the rough shots, flat otherwise.
func height_at(point: Vector3) -> float:
	if not _rough:
		return 0.0
	var dune := 0.22 * sin(point.x * 0.9) * cos(point.z * 0.8)
	var lump := maxf(sin(point.x * 2.9 + 1.0) * sin(point.z * 3.3), 0.0)
	return dune + 0.2 * lump * lump


func _next_beat() -> void:
	_beat += 1
	if _beat >= _beats.size():
		print("worst planted foot miss: %.2f mm" % (_worst_miss * 1000.0))
		get_tree().quit()
		_beat = _beats.size() - 1
		_beat_left = 100.0
		return
	var beat: Array = _beats[_beat]
	if _beat == 0:
		_course = deg_to_rad(-float(beat[2]))
	elif _speed < 0.1 and not beat[4].begins_with("bend"):
		_course = deg_to_rad(-float(beat[2]))
	_beat_left += beat[0]
	var action: String = beat[4]
	if action == "" or action.begins_with("bend") or creature.rigid and action != "die":
		return
	match action:
		"notice":
			# The hero stands a few metres ahead of it.
			creature.look_point = _mover.transform * Vector3(-1.0, 1.4, -4.0)
			creature.notice()
		"attack":
			creature.attack()
		"die":
			if creature.rigid:
				# Today a dead mob stands for its corpse time and vanishes.
				get_tree().create_timer(1.5).timeout.connect(creature.skeleton.hide)
				return
			creature.die()
		_:
			var heavy := action != "light"
			# "behind" comes from over its shoulder, where it folded the legs most.
			var turn := Basis(Vector3.UP, deg_to_rad(225.0) if action == "behind" else 0.0)
			var toward := _mover.basis * turn
			var from := _mover.position + toward * Vector3(0.6, 0.0, -2.5)
			_spark.position = _mover.position + toward * Vector3(0.2, 1.0, -0.8)
			_spark.scale = Vector3.ONE * (1.5 if heavy else 0.8)
			_spark_left = 0.06
			creature.take_hit(80.0 if action == "break" else 25.0 if heavy else 8.0, heavy, from)


func _on_attack_started(move: KeyedMove) -> void:
	_ring_total = move.contact_time
	_ring_left = move.contact_time
	(_ring.mesh as TorusMesh).outer_radius = move.strike_radius
	(_ring.mesh as TorusMesh).inner_radius = move.strike_radius - 0.07
	(_fill.mesh as CylinderMesh).top_radius = move.strike_radius
	(_fill.mesh as CylinderMesh).bottom_radius = move.strike_radius
	_fill.scale = Vector3(0.001, 1.0, 0.001)
	_ring.position = _mover.transform * move.strike_point + Vector3.UP * 0.02
	_fill.position = _ring.position


func _aim_camera() -> void:
	var view: String = _options.get("view", "game")
	if view != "game":
		rig.camera.size = 5.2
		rig.follow_speed = 30.0
	if view == "side":
		rig.pitch_degrees = 12.0
		rig.yaw_degrees = 0.0
		rig.apply_view_angles()
	rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_focus = Node3D.new()
	_focus.position.y = 0.0 if view == "game" else 0.9
	creature.skeleton.add_child(_focus)
	rig._target = _focus
	rig.global_position = _mover.position + _focus.position


func _telegraph_part(mesh: Mesh, colour: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _flat(colour)
	part.visible = false
	# Placed and sized in one go: blended between ticks it would start at the
	# last attack's place and size.
	part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(part)
	return part


func _make_props(fight: bool) -> void:
	var outline := TorusMesh.new()
	outline.rings = 64
	outline.ring_segments = 8
	_ring = _telegraph_part(outline, Color(TELEGRAPH, 0.9))
	_ring.scale.y = 0.15
	var disc := CylinderMesh.new()
	disc.height = 0.01
	disc.radial_segments = 48
	_fill = _telegraph_part(disc, Color(TELEGRAPH, 0.45))
	_spark = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.16
	ball.height = 0.32
	_spark.mesh = ball
	_spark.material_override = _flat(Color.WHITE)
	_spark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_spark)
	_label = $Caption/Label
	_label.text = _options.get("label", "").replace("_", " ")
	if _options.get("view", "game") == "game":
		# Inside the middle strip that capture_mobs.sh keeps.
		_label.position.y = 160.0
	if not fight:
		return
	# A hero-sized post, for scale.
	var post := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.8
	post.mesh = capsule
	post.position = _mover.transform * Vector3(0.0, 0.9, -2.9)
	add_child(post)


func _flat(color: Color) -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return skin


func _make_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * FLOOR_HALF * 2.0
	plane.subdivide_width = 449 if _rough else 0
	plane.subdivide_depth = 449 if _rough else 0
	var floor_node: MeshInstance3D = $Floor
	if not _rough:
		floor_node.mesh = plane
		return
	var tool := SurfaceTool.new()
	tool.create_from(plane, 0)
	var arrays := tool.commit_to_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y = height_at(points[i])
	arrays[Mesh.ARRAY_VERTEX] = points
	var bumpy := ArrayMesh.new()
	bumpy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	tool.create_from(bumpy, 0)
	tool.generate_normals()
	floor_node.mesh = tool.commit()
