class_name PlayerAttack
extends Node
## The hero's basic attack in the game: turns presses into swings with
## [BasicAttack]'s timing, and lands each one on every enemy in its arc.
##
## PLACEHOLDER (#57): there is no approved swing clip yet, so the hero stands and
## a pale arc shows the exact area and moment of the hit. Every class swings the
## Warrior's axe until bows and staffs shoot (#11).

## One per enemy struck, in HitAudio's shape plus "target" and "damage".
signal hit_landed(event: Dictionary)

const ARC_SECONDS := 0.12
const WHOOSH_LEAD := 0.07

@export var data: AttackData = preload("res://data/skills/warrior_axe_basic.tres")

var swing: BasicAttack
## Enemy a swing or a click is locked on, while there is one.
var target: Node3D
## Direction of the last swing, which the hero keeps facing until it lands.
var swing_aim := Vector3.FORWARD

var _player: Player
## Seconds since the last swing began: holding never beats the full cadence.
var _since_start := INF
var _sound := Animation.new()
var _arc: MeshInstance3D
var _arc_left := 0.0


func _ready() -> void:
	_player = get_parent() as Player
	swing = BasicAttack.new(data)
	swing.started.connect(_on_started)
	swing.contact.connect(_on_contact)
	_sound.length = data.total_time()
	_sound.add_marker(&"effort", 0.0)
	_sound.add_marker(&"whoosh", maxf(data.windup - WHOOSH_LEAD, 0.0))
	_sound.add_marker(&"contact", data.windup)
	_make_arc()


func is_winding_up() -> bool:
	return swing.phase == BasicAttack.Phase.WINDUP


## Holding the button swings again once the last swing's full time is over.
func wants_repeat() -> bool:
	var rested := _since_start >= data.total_time() - BasicAttack.EPSILON
	return not swing.is_busy() and not swing.is_dodging() and rested


## Direction from the hero to the locked enemy, or to the cursor.
func aim_toward(cursor: Vector3) -> Vector3:
	var at: Vector3 = target.global_position if MeleeAim.is_alive(target) else cursor
	var to := at - _player.global_position
	return Vector3(to.x, 0.0, to.z).normalized()


## True when the locked enemy is close enough to strike from here.
func in_reach(mob: Node3D) -> bool:
	return MeleeAim.edge_distance(_player.global_position, mob) <= data.attack_range * 0.9


## One tick, after all input has been read.
func step(delta: float, held: bool, aim: Vector3) -> void:
	_since_start += delta
	swing.step(delta, held, aim)
	if swing.is_busy():
		_player.model.show_clip(&"stand_in_swing", _sound, swing.elapsed)


func _process(delta: float) -> void:
	_arc_left -= delta
	_arc.visible = _arc_left > 0.0
	_arc.transparency = 1.0 - clampf(_arc_left / ARC_SECONDS, 0.0, 1.0)


func _on_started(aim: Vector3) -> void:
	_since_start = 0.0
	swing_aim = aim


func _on_contact(aim: Vector3) -> void:
	var origin := _player.global_position
	for mob in MeleeAim.living(get_tree()):
		if not MeleeAim.reaches(origin, aim, data.attack_range, data.arc_degrees, mob):
			continue
		var heavy := data.weight == AttackData.Weight.HEAVY
		mob.call(&"take_hit", data.damage, origin, heavy)
		if mob.has_method(&"push_away"):
			mob.call(&"push_away", origin, data.knockback)
		var event := {
			"target": mob,
			"damage": data.damage,
			"weight": data.weight,
			"weapon": &"sparth",
			"position": mob.global_position + Vector3.UP,
			"kill": not MeleeAim.is_alive(mob),
		}
		_player.model.bridge.combat_audio.on_hit_landed(event)
		hit_landed.emit(event)
	_show_arc(aim)


func _show_arc(aim: Vector3) -> void:
	_arc.global_transform = Transform3D(
		Basis(Vector3.UP, Player.facing_yaw(aim)), _player.global_position + Vector3.UP * 0.9
	)
	_arc_left = ARC_SECONDS
	_arc.visible = true


## A flat fan the size and shape of the damage.
func _make_arc() -> void:
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(data.arc_degrees * 0.5)
	const PARTS := 24
	for i in PARTS:
		var corners: Array[Vector2] = [
			Vector2(0.0, 0.55),
			Vector2(0.0, 1.0),
			Vector2(1.0, 1.0),
			Vector2(0.0, 0.55),
			Vector2(1.0, 1.0),
			Vector2(1.0, 0.55),
		]
		for corner in corners:
			var angle := lerpf(-half, half, (i + corner.x) / PARTS)
			fan.add_vertex(
				Vector3.FORWARD.rotated(Vector3.UP, angle) * data.attack_range * corner.y
			)
	_arc = MeshInstance3D.new()
	_arc.mesh = fan.commit()
	_arc.top_level = true
	_arc.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = Color(0.86, 0.9, 0.95, 0.55)
	_arc.material_override = paint
	_arc.visible = false
	add_child(_arc)
