class_name MeleeChaser
extends CharacterBody3D
## Basic melee test mob: walks at the player, telegraphs, swings, recovers.
##
## Decisions live in [ChaserBrain]; this node moves the body, deals damage on
## the brain's strike and takes hits. On death it stops, emits
## [signal died_at] so Art can spray black ichor (Sluagh never bleed red),
## and frees itself after [member corpse_time]. Numbers are placeholders until
## the test mobs spec (#6).

## Emitted for every hit taken, after damage is applied.
signal hit_taken(amount: float, from_position: Vector3)
## Emitted once when life reaches zero, with where it fell.
signal died_at(where: Vector3)
## Its blow came down, and hurt the target or not: out of reach, or dodged.
signal struck(landed: bool)

@export var move_speed: float = 3.5
@export var turn_speed: float = 10.0
@export var aggro_range: float = 12.0
@export var attack_range: float = 1.6
@export var windup_time: float = 0.6
@export var recover_time: float = 0.8
@export var flinch_time: float = 0.25
@export var attack_damage: float = 8.0
## Seconds over which knockback plays out.
@export var knockback_time: float = 0.12
## Seconds the body stays after death before it is freed.
@export var corpse_time: float = 1.5
## Group searched for the target when target is not set.
@export var target_group: StringName = &"player"
## Metres from its middle to its edge, for attacks aimed at it.
@export var hit_radius: float = 0.4

var brain := ChaserBrain.new()
var target: Node3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _knockback := Vector3.ZERO
var _knockback_left: float = 0.0

@onready var health: Health = $Health
@onready var figure: ChaserFigure = $Figure


## Ground distance to a target, or INF when there is nobody alive to chase.
static func distance_to_living(from: Node3D, prey: Node3D) -> float:
	if prey == null:
		return INF
	var life := prey.get_node_or_null(^"Health") as Health
	if life != null and not life.is_alive():
		return INF
	return planar_distance(from.global_position, prey.global_position)


## Hits a target the way it wants to be hit: the hero may dodge it, and then it
## returns false.
static func strike_target(prey: Node3D, damage: float, from: Vector3, heavy: bool) -> bool:
	if prey.has_method(&"take_hit"):
		return prey.call(&"take_hit", damage, from, heavy) != false
	if not prey.has_node(^"Health"):
		return false
	(prey.get_node(^"Health") as Health).take_damage(damage)
	return true


func _ready() -> void:
	brain.aggro_range = aggro_range
	brain.attack_range = attack_range
	brain.windup_time = windup_time
	brain.recover_time = recover_time
	brain.flinch_time = flinch_time
	brain.strike.connect(_on_strike)
	health.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		# The game's clock is stopped, and a step over no time has no speed.
		return
	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group(target_group) as Node3D
	var distance := distance_to_living(self, target)
	brain.step(delta, distance)

	var planar := Vector3.ZERO
	if brain.wants_to_move() and target:
		planar = Player.direction_to_target(global_position, target.global_position, 0.0)
		planar *= move_speed
	if brain.state == ChaserBrain.State.WINDUP:
		# A push still running must not slide it through its wind-up.
		_knockback_left = 0.0
	if _knockback_left > 0.0:
		planar += _knockback_step(delta) / delta
	if target and brain.state != ChaserBrain.State.DEAD:
		var to_target := target.global_position - global_position
		if Vector2(to_target.x, to_target.z).length() > 0.01:
			var yaw := Player.facing_yaw(to_target)
			rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))

	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	move_and_slide()
	figure.pose(delta, brain.windup_share())


## Takes damage from an attacker at from_position. It always flashes and rocks;
## outside a wind-up it also stops what it does. The attacker pushes it with
## [method push_away]. A weight makes no difference to something this small.
func take_hit(amount: float, from_position: Vector3, _heavy := false) -> void:
	if not health.is_alive() or amount <= 0.0:
		return
	health.take_damage(amount)
	hit_taken.emit(amount, from_position)
	BodyFlash.on(self)
	figure.rock_away(from_position)
	brain.flinch()


## Shoves it away from a point without hurting it, breaking off what it does. In a
## wind-up it only rocks and stands firm, unless the shove breaks that off too.
func push_away(from_position: Vector3, distance: float, breaks_windup := false) -> void:
	if not health.is_alive():
		return
	figure.rock_away(from_position)
	if breaks_windup:
		brain.stagger()
	if not brain.gives_way():
		return
	brain.flinch()
	_knockback = knockback_offset(from_position, global_position, distance)
	_knockback_left = knockback_time


## Ground-plane distance between two points.
static func planar_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()


## Push of distance metres straight away from source on the ground plane.
static func knockback_offset(source: Vector3, victim: Vector3, distance: float) -> Vector3:
	var away := Vector3(victim.x - source.x, 0.0, victim.z - source.z)
	return away.normalized() * distance if away.length() > 0.001 else Vector3.ZERO


## The part of the push that falls in this tick: fast first, then easing out, and
## the same distance at any tick rate.
func _knockback_step(delta: float) -> Vector3:
	var before := _knockback_left / knockback_time
	_knockback_left = maxf(_knockback_left - delta, 0.0)
	var after := _knockback_left / knockback_time
	return _knockback * (before * before - after * after)


func _on_strike() -> void:
	figure.lunge()
	var in_reach := distance_to_living(self, target) <= attack_range
	struck.emit(in_reach and strike_target(target, attack_damage, global_position, false))


func _on_died() -> void:
	brain.die()
	_knockback_left = 0.0
	collision_layer = 0
	died_at.emit(global_position)
	get_tree().create_timer(corpse_time).timeout.connect(queue_free)
