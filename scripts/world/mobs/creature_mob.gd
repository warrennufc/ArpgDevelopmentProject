class_name CreatureMob
extends CharacterBody3D
## A creature that walks on its own legs, as a mob to fight (#157). The body is
## the [ProceduralCreature] child; this node moves it, decides with
## [ChaserBrain], warns with a red ring and deals the blow on the brain's tick.
##
## Follows the hookup rules in docs/animation/creatures/README.md: it stops and
## holds its facing through a ringed attack, nothing knocks it back, and only a
## stagger breaks off what it does. Life and damage are PLACEHOLDER level 1
## numbers from the fundamentals proposal (PR 149).

signal hit_taken(amount: float, from_position: Vector3)
signal died_at(where: Vector3)

@export var move_speed: float = 2.4
@export_group("Weight")
## How its body gathers speed and comes to rest (spec 0007). Metres a second each
## second: setting off, slowing down near its target or to turn, and stopping.
@export var speed_up: float = 7.0
@export var slow_down: float = 12.0
@export var stop_brake: float = 20.0
## Metres a second at which it comes into reach.
@export var arrive_speed: float = 2.0
## What has a front has full speed with its target up to this many degrees off its
## nose, and none from there on. One that goes sideways doesn't ask.
@export var full_speed_within: float = 30.0
@export var no_speed_from: float = 90.0
@export_group("")
## Seconds it stands and turns to the target it has just noticed.
@export var notice_time: float = 0.3
## Radians a second.
@export var turn_speed: float = 3.2
@export var aggro_range: float = 12.0
@export var attack_range: float = 2.0
## Seconds after the attack has played out before the next move.
@export var rest_time: float = 0.4
@export var attack_damage: float = 20.0
## Heavy blows stagger an idle hero.
@export var heavy_attack := true
@export var hit_radius: float = 0.8
## Its row under "materials" in the feedback table: what sprays when it is hit.
@export var made_of: StringName = &"wildlife"
@export var corpse_time: float = 1.5
## Metres above its target's feet that it looks at.
@export var look_height: float = 1.4
@export var target_group: StringName = &"player"
## It only strikes when its nose is within this many degrees of the target.
@export var aim_degrees: float = 12.0
## Slowing down (m/s^2) of a body killed at a run.
@export var dead_brake: float = 14.0

var brain := ChaserBrain.new()
var target: Node3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _ring := AttackRing.new()
var _strike_at := Vector3.ZERO
var _weight := MobWeight.new()
## Its usual speed; move_speed may change in play.
var _usual_speed := 0.0

@onready var health: Health = $Health
@onready var creature: ProceduralCreature = $Creature


func _ready() -> void:
	var blow := creature.data.find_move(&"attack")
	brain.aggro_range = aggro_range
	brain.attack_range = attack_range
	brain.notice_time = notice_time
	_usual_speed = move_speed
	_weight.speed_up = speed_up
	_weight.slow_down = slow_down
	_weight.stop_brake = stop_brake
	_weight.arrive_speed = arrive_speed
	_weight.full_speed_within = full_speed_within
	_weight.no_speed_from = no_speed_from
	brain.windup_time = blow.contact_time
	brain.recover_time = blow.duration - blow.contact_time + rest_time
	var stagger := creature.data.find_move(&"stagger")
	brain.flinch_time = stagger.duration if stagger != null else 0.0
	brain.state_changed.connect(_on_brain_changed)
	brain.strike.connect(_on_strike)
	creature.max_life = health.max_life
	# Its own place in time, or a pack looks about and breathes in step.
	creature.gaze.start_at(fposmod(global_position.x * 7.3 + global_position.z * 3.1, 30.0))
	creature.attack_cancelled.connect(func(_move: KeyedMove) -> void: _ring.hide())
	creature.death_finished.connect(_on_death_finished)
	health.died.connect(_on_died)
	add_child(_ring)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		# The game's clock is stopped, and a step over no time has no speed.
		return
	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group(target_group) as Node3D
	var distance := MeleeChaser.distance_to_living(self, target)
	_look_at_target(distance)
	_weight.haste = move_speed / _usual_speed
	brain.glide = 0.0
	if target and brain.state == ChaserBrain.State.CHASE:
		brain.glide = _weight.closes_in(delta, global_position, target.global_position)
	var near := distance - brain.glide <= attack_range
	# It has to face the target before it may strike.
	var ready := not near or _faces_target()
	brain.step(delta, distance if ready else attack_range + brain.glide + 0.001)

	var wanted := Vector3.ZERO
	if brain.state == ChaserBrain.State.CHASE and distance != INF:
		var way := Player.direction_to_target(global_position, target.global_position, 0.0)
		if not near and brain.wants_to_move():
			wanted = way * minf(move_speed, _weight.approach_speed(distance - attack_range, delta))
		var facing := Player.facing_yaw(way)
		if distance > attack_range * 1.6 and wanted != Vector3.ZERO:
			# A crab hurries sideways, whichever side is nearer, so it can turn back
			# without turning round. It only turns its claws on you up close.
			facing = creature.data.travel_yaw(wanted, rotation.y)
		rotation.y = rotate_toward(rotation.y, facing, turn_speed * delta)
	if health.is_alive():
		_gather(wanted, delta)
		velocity.x = _weight.velocity.x
		velocity.z = _weight.velocity.z
	else:
		var slowed := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, dead_brake * delta)
		velocity.x = slowed.x
		velocity.z = slowed.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	var before := global_position
	GroundSlide.move(self)
	_weight.moved = (global_position - before) * Vector3(1, 0, 1) / delta


## Takes damage from an attacker standing at from_position. The body answers by
## its role; only a stagger stops what it was doing.
func take_hit(amount: float, from_position: Vector3, heavy := false) -> void:
	if not health.is_alive() or amount <= 0.0:
		return
	health.take_damage(amount)
	hit_taken.emit(amount, from_position)
	if not health.is_alive():
		return
	if creature.take_hit(amount, heavy, from_position) == HitRules.Reaction.STAGGER:
		_ring.hide()
		brain.stagger()
	else:
		brain.wake()


## One tick of its walk as its body can do it. What has a front goes where its nose
## points and slows down to turn.
func _gather(wanted: Vector3, delta: float) -> void:
	if brain.state == ChaserBrain.State.WINDUP:
		_weight.stop(delta)
	elif creature.data.travel_side_deg != 0.0:
		if wanted == Vector3.ZERO:
			_weight.stop(delta)
		else:
			_weight.drift(wanted, delta)
	elif wanted == Vector3.ZERO:
		_weight.walk(-global_basis.z, 0.0, stop_brake, delta)
	else:
		var off := angle_difference(rotation.y, Player.facing_yaw(wanted))
		var speed := wanted.length() * _weight.nose_share(off)
		_weight.walk(-global_basis.z, speed, slow_down, delta)


func _faces_target() -> bool:
	var way := Player.direction_to_target(global_position, target.global_position, 0.0)
	return absf(angle_difference(rotation.y, Player.facing_yaw(way))) <= deg_to_rad(aim_degrees)


## It looks at a living target once it is after it, and about it before.
func _look_at_target(distance: float) -> void:
	var after_it := brain.state != ChaserBrain.State.IDLE and distance != INF
	creature.look_point = Vector3.INF
	if after_it:
		creature.look_point = target.global_position + Vector3.UP * look_height


func _on_brain_changed(state: ChaserBrain.State) -> void:
	if brain.is_noticing():
		creature.notice()
	if state == ChaserBrain.State.FLINCH:
		_weight.halt()
	if state != ChaserBrain.State.WINDUP:
		return
	_weight.take_real_speed()
	creature.attack()
	var blow := creature.data.find_move(&"attack")
	# Counted from where it will stand.
	_strike_at = global_transform * blow.strike_point
	_strike_at += _weight.glide(get_physics_process_delta_time())
	_ring.warn(global_position, _strike_at, blow.strike_radius, blow.contact_time)


func _on_strike() -> void:
	_ring.hide()
	if MeleeChaser.distance_to_living(self, target) == INF:
		return
	# What you see is what hits: standing inside the ring, with no wall in between.
	var gap := MeleeChaser.planar_distance(_strike_at, target.global_position)
	var radius := creature.data.find_move(&"attack").strike_radius
	if gap <= radius and MeleeChaser.no_wall_between(self, target):
		MeleeChaser.strike_target(target, attack_damage, global_position, heavy_attack)


func _on_died() -> void:
	brain.die()
	_ring.hide()
	collision_layer = 0
	# Still stands on the ground, but walks through nobody.
	collision_mask = 1
	creature.die()
	died_at.emit(global_position)


func _on_death_finished() -> void:
	get_tree().create_timer(corpse_time).timeout.connect(queue_free)
