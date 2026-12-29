class_name MeleeChaser
extends CharacterBody3D
## The ordinary melee enemy (spec 0007): walks at the player, warns, strikes, rests.
##
## Several of them surround him: they walk round each other ([WalkRound]), strike
## one after another ([AttackTurns]) and wake each other up.
##
## Decisions live in [ChaserBrain]; this node moves the body and takes hits. As a
## wind-up begins it locks a circle on the ground in front of it, and only who
## stands in that circle when the blow lands is hurt. On death it stops, emits
## [signal died_at] so Art can spray black ichor (Sluagh never bleed red),
## and frees itself after [member corpse_time].
##
## PLACEHOLDER (#12): the capsule body.

## Emitted for every hit taken, after damage is applied.
signal hit_taken(amount: float, from_position: Vector3)
## Emitted once when life reaches zero, with where it fell.
signal died_at(where: Vector3)
## Its blow came down, and hurt the target or not: out of reach, or dodged.
signal struck(landed: bool)

## World layer: what a blow can't pass through.
const WALLS := 1
## Metres above the ground at which a wall between the two is looked for.
const CHEST := 1.0

@export var data: ChaserData = preload("res://data/enemies/chaser.tres")
## Set before it enters the tree. Zones have a fixed level; mobs never scale to
## the hero.
@export var level: int = 1
@export var turn_speed: float = 10.0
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
## Copies from the data that one mob may change for itself.
var move_speed: float
var attack_damage: float
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _knockback := Vector3.ZERO
var _knockback_left: float = 0.0
var _ring := AttackRing.new()
## Middle of the circle its blow lands in, locked as the wind-up begins.
var _strike_at := Vector3.ZERO
## Facing it turns to in its wind-up, and how fast, in radians a second.
var _strike_yaw := 0.0
var _strike_turn := 0.0
var _path := WalkRound.new()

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


## True with no wall between the two, at chest height.
static func no_wall_between(from: Node3D, prey: Node3D) -> bool:
	var chest := Vector3.UP * CHEST
	var sight := PhysicsRayQueryParameters3D.create(
		from.global_position + chest, prey.global_position + chest, WALLS
	)
	return from.get_world_3d().direct_space_state.intersect_ray(sight).is_empty()


func _ready() -> void:
	move_speed = data.move_speed
	attack_damage = MobNumbers.damage(data.role, level)
	health.base_life = MobNumbers.life(data.role, level)
	# Setting Stamina is what makes the new base count.
	health.stamina = 0
	health.restore_full()
	brain.aggro_range = data.notice_range
	brain.attack_range = data.attack_range
	brain.windup_time = data.windup_time
	brain.recover_time = data.rest_time
	brain.rest_time = data.rest_time
	brain.flinch_time = data.flinch_time
	brain.forget_range = data.forget_range
	brain.forget_time = data.forget_time
	brain.take_turn = _take_turn
	_path.block_gap = data.block_gap
	_path.block_degrees = data.block_degrees
	_path.stuck_distance = data.stuck_distance
	_path.stuck_time = data.stuck_time
	_path.keep_side_time = data.keep_side_time
	_path.bend_speed = data.bend_speed
	brain.woke.connect(_call_others)
	brain.state_changed.connect(_on_brain_changed)
	brain.strike.connect(_on_strike)
	health.died.connect(_on_died)
	add_child(_ring)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		# The game's clock is stopped, and a step over no time has no speed.
		return
	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group(target_group) as Node3D
	var distance := distance_to_living(self, target)
	if distance == INF:
		# The hero died: no blow falls on the body, and nobody stays on guard.
		brain.calm_down()
	else:
		AttackTurns.around(target).advance(Engine.get_physics_frames(), delta)
	var idle := brain.state == ChaserBrain.State.IDLE
	brain.step(delta, distance, not idle or (distance <= brain.aggro_range and _sees(target)))

	var planar := Vector3.ZERO
	# Everyone it may walk round or be pushed into on this tick.
	var gap := (
		maxf(data.block_gap, _knockback.length()) if _knockback_left > 0.0 else data.block_gap
	)
	var others := MobCrowd.of(get_tree()).within(global_position, hit_radius + gap, self)
	if brain.wants_to_move() and target:
		planar = _path.way(delta, global_position, target.global_position, hit_radius, others)
		planar *= move_speed
	else:
		_path.stop()
	if brain.state == ChaserBrain.State.WINDUP:
		# A push still running must not slide it through its wind-up.
		_knockback_left = 0.0
		rotation.y = rotate_toward(rotation.y, _strike_yaw, _strike_turn * delta)
	elif target and brain.state != ChaserBrain.State.DEAD and brain.state != ChaserBrain.State.IDLE:
		var to_target := target.global_position - global_position
		if Vector2(to_target.x, to_target.z).length() > 0.01:
			var yaw := Player.facing_yaw(to_target)
			rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))
	if _knockback_left > 0.0:
		planar += _knockback_step(delta) / delta
	if brain.gives_way():
		# In a wind-up nobody shoves it off its circle.
		var step := MobCrowd.step_past(others, global_position, planar * delta, hit_radius, delta)
		planar = step / delta

	velocity.x = planar.x
	velocity.z = planar.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	var before := global_position
	GroundSlide.move(self)
	if is_on_wall() and brain.gives_way():
		# A wall or the hero may have turned it into one of the others.
		var was := MobCrowd.overlap(others, before, hit_radius)
		if MobCrowd.overlap(others, global_position, hit_radius) > was + MobCrowd.TOUCH:
			global_position = before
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


func _on_brain_changed(state: ChaserBrain.State) -> void:
	if state != ChaserBrain.State.WINDUP:
		_ring.hide()
		return
	var way := -global_basis.z
	if target:
		var to_target := Player.direction_to_target(global_position, target.global_position, 0.0)
		if to_target != Vector3.ZERO:
			way = to_target
	_strike_at = global_position + way * data.strike_ahead
	_strike_yaw = Player.facing_yaw(way)
	var turn := absf(angle_difference(rotation.y, _strike_yaw))
	_strike_turn = turn / maxf(data.strike_turn_time, 0.001)
	_ring.warn(
		global_position, _strike_at, data.strike_radius, brain.windup_time, AttackRing.Style.NORMAL
	)


func _on_strike() -> void:
	figure.lunge()
	struck.emit(
		_blow_reaches(target) and strike_target(target, attack_damage, global_position, false)
	)


## What you see is what hits: inside the circle, with no wall in between.
func _blow_reaches(prey: Node3D) -> bool:
	if distance_to_living(self, prey) == INF:
		return false
	return planar_distance(_strike_at, prey.global_position) <= data.strike_radius and _sees(prey)


func _sees(prey: Node3D) -> bool:
	return no_wall_between(self, prey)


func _take_turn() -> bool:
	return AttackTurns.around(target).take(get_instance_id(), data.turn_gap)


## Wakes the idle ones near it, walls or not. They don't call in their turn.
func _call_others() -> void:
	for mob in MobCrowd.of(get_tree()).within(global_position, data.call_range, self):
		var other := mob as MeleeChaser
		if other and planar_distance(global_position, other.global_position) <= data.call_range:
			other.brain.hear_call(data.call_delay)


func _on_died() -> void:
	if brain.state == ChaserBrain.State.IDLE:
		# The hit that woke it killed it. The others still hear it, or a strong hero
		# could pick a pack off one by one from afar.
		_call_others()
	brain.die()
	_knockback_left = 0.0
	collision_layer = 0
	died_at.emit(global_position)
	get_tree().create_timer(corpse_time).timeout.connect(queue_free)
