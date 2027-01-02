class_name Player
extends CharacterBody3D
## Player character: movement and facing per Spec 0001 (movement and camera).
##
## Two control schemes: WASD with the hero facing the mouse cursor (default),
## or click to move. Movement maths lives in small static functions so it can
## be unit tested without a running scene. Dodge rules are in [PlayerDodge],
## swings in [PlayerAttack], hits and death in [PlayerVitals], and the drawn
## body, which only watches, in [HeroModel].

## Emitted when the player starts or stops moving.
signal moving_changed(is_moving: bool)
## A dodge began on this tick.
signal dodged(data: DodgeData)

enum ControlScheme { WASD_MOUSE_AIM, CLICK_TO_MOVE }

const MOVE_ACTIONS: Array[StringName] = [
	&"move_up", &"move_down", &"move_left", &"move_right", &"move_to_cursor", &"attack_primary"
]
const KEY_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]

@export var control_scheme := ControlScheme.WASD_MOUSE_AIM
## Base run speed in m/s. Gear, passives and buffs add to it through [member stats].
@export var move_speed: float = 6.0
## Cap on summed movement speed bonuses (+0.5 = at most 1.5x base speed).
@export var max_speed_bonus: float = 0.5
## Floor for summed slows (-0.5 = at least half the base speed): the same as
## speed_floor_pct in data/balance/fundamentals.json, which every body follows.
@export var min_speed_bonus: float = -0.5
## m/s² when setting off from standing, at base speed. The push eases off as the
## hero nears top speed (see [member acceleration_ease]): about 0.3 s to full run.
@export var acceleration: float = 30.0
## Share of [member acceleration] still pushing at top speed (1.0 = no easing).
## Lower values give a softer last stretch up to full speed.
@export var acceleration_ease: float = 0.35
## m/s² used to stop when there is no input, at base speed.
@export var deceleration: float = 80.0
## Exponential turn rate (1/s).
@export var turn_speed: float = 18.0
## Must match the camera rig's yaw so "up" on the keyboard is "up" on screen.
@export var camera_yaw_degrees: float = 45.0
## Distance at which click-to-move considers the destination reached.
@export var arrive_distance: float = 0.2
## Click to move finds its way (spec 0001): a corner nearer than this is behind him.
@export var corner_distance: float = 0.3
## Seconds between two looks at the map on the way. It looks at once when the
## destination has moved by path_ask_moved metres.
@export var path_ask_time: float = 0.1
@export var path_ask_moved: float = 0.25
## With the button held for longer than hold_time he takes no way longer than this
## many times the straight line, plus the metres. A quicker click always goes round.
@export var hold_time: float = 0.2
@export var detour_times: float = 2.0
@export var detour_metres: float = 4.0
## Getting less than stuck_distance nearer in stuck_time he stands. A held button
## tries again when its point has moved by retry_moved metres or the way is free.
@export var stuck_distance: float = 0.3
@export var stuck_time: float = 0.5
@export var retry_moved: float = 0.5
## Seconds the ground marker stays where the player clicked to move.
@export var click_marker_time: float = 0.4
## The class's dodge on Space.
@export var dodge_data: DodgeData = preload("res://data/dodges/warrior_leap.tres")

## Movement speed bonuses and slows. Never write move_speed from outside.
var stats := MovementStats.new()
var dodge := PlayerDodge.new()
## Velocity the player is asking for this tick; ZERO for none. The body reads it.
var wish_velocity := Vector3.ZERO

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _path := ClickPath.new(self)
var _has_move_target := false
## Seconds since the button that walks went down.
var _held_for := 0.0
## Where a click right at his feet turns him, or ZERO.
var _turn_to := Vector3.ZERO
var _was_moving := false
## Part of velocity that only steps the hero out of an enemy, and the rest.
var _way_out := Vector3.ZERO
var _own_velocity := Vector3.ZERO

## Mob the cursor is on this tick.
var _hovered: Node3D
var _attack_held := false
## The button went down on an enemy, so it won't walk until it is let go.
var _clicked_enemy := false
## The click on the locked enemy has not brought a swing yet.
var _click_waits := false
## A dodge ran since the enemy was locked, so its end decides about the click.
var _locked_in_dodge := false

@onready var health: Health = get_node_or_null("Health")
@onready var model: HeroModel = $Hero
@onready var attack: PlayerAttack = $Attack
@onready var vitals: PlayerVitals = $Vitals
@onready var room := DodgeRoom.new(self)


func _ready() -> void:
	# Input is read before anything can hit the hero, so a dodge pressed on the
	# tick of a blow wins.
	process_physics_priority = -10


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_movement_input()


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		# The game's clock is stopped, and a step over no time has no speed.
		return
	room.make_room()
	dodge.advance(delta)
	vitals.advance(delta)
	wish_velocity = Vector3.ZERO
	if _way_out != Vector3.ZERO:
		velocity = _own_velocity
		_way_out = Vector3.ZERO
	if vitals.is_down():
		_step(Vector3.ZERO, delta)
		GroundSlide.move(self)
		return

	var cursor: Variant = _cursor_ground_point()
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := IsometricCamera.screen_to_world_direction(input, camera_yaw_degrees)
	_hovered = _mob_under_cursor()
	var aim := -global_basis.z
	if cursor != null:
		aim = _flat_direction((cursor as Vector3) - global_position, aim)

	if Input.is_action_just_pressed("dodge"):
		dodge.press(dodge_data.cooldown_buffer)
	if dodge.wants_start():
		start_dodge(_dodge_direction(direction, aim), delta)
	var attacking := _read_attack(cursor, aim, delta)
	if control_scheme == ControlScheme.CLICK_TO_MOVE:
		_read_click(cursor, attacking, delta)
	if dodge.is_running():
		_dodge_step(aim, delta)
		return

	var walks := _may_walk(direction, delta)
	attack.step(delta, _attack_held, attack.aim_toward(global_position + aim))
	_step(direction if walks else Vector3.ZERO, delta, walks)
	room.close_behind()
	_own_velocity = velocity
	var walking := walks and (direction != Vector3.ZERO or _has_move_target)
	if not walking:
		# A hero who walks finds his own way out.
		_way_out = room.step_out(move_speed * delta) / delta
	velocity += _way_out
	GroundSlide.move(self)
	if walks and (direction != Vector3.ZERO or _has_move_target):
		wish_velocity = _wish(direction)
	elif _way_out != Vector3.ZERO:
		wish_velocity = _way_out
	if wish_velocity != Vector3.ZERO or attack.swing.is_busy():
		model.reactions.cancel_stagger()
	model.reactions.flinch_head_only = attack.is_winding_up()

	if attack.is_winding_up():
		# Attacks face their target at once, with no smoothing (spec 0003).
		rotation.y = facing_yaw(attack.swing_aim)
	else:
		var look := control_scheme == ControlScheme.WASD_MOUSE_AIM and cursor != null
		update_facing(aim if look else Vector3.ZERO, delta)
		_turn_on_the_spot(delta)


## Dodges toward a ground direction. False while the last one still cools down.
func start_dodge(direction: Vector3, delta: float) -> bool:
	if not dodge.is_ready() or vitals.is_down():
		return false
	var path := model.play_dodge(dodge_data, direction)
	if path == null:
		return false
	dodge.start(dodge_data, path, delta)
	# The tick that reads the press is the dodge's first.
	dodge.advance(delta)
	# Swings may start again on the tick control returns, so not one later.
	attack.swing.request_dodge(dodge.control_returns() - delta)
	clear_move_target()
	if not Input.is_action_pressed("move_to_cursor"):
		attack.target = null
	velocity = Vector3.ZERO
	_pass_enemies()
	if not dodge.teleports():
		_find_clear_end()
	dodged.emit(dodge_data)
	return true


## Takes a blow from an attacker standing at from_position.
func take_hit(amount: float, from_position: Vector3, heavy := false) -> bool:
	return vitals.take_hit(amount, from_position, heavy)


## True when no move, attack or dodge is running or asked for.
func is_idle() -> bool:
	return (
		wish_velocity == Vector3.ZERO
		and not _has_move_target
		and not _attack_held
		and not dodge.is_running()
		and not attack.swing.is_busy()
	)


## One tick of a dodge: the rule moves the hero, walls still stop them.
func _dodge_step(aim: Vector3, delta: float) -> void:
	attack.step(delta, false, Vector3.ZERO)
	if dodge.backward:
		update_facing(aim, delta)
	else:
		rotation.y = facing_yaw(dodge.direction())
	_pass_enemies()
	if dodge.teleports() and dodge.step() > 0.0:
		_find_clear_end()
	var step := dodge.direction() * dodge.step()
	if dodge.teleports():
		if step != Vector3.ZERO:
			global_position = room.blink_end(dodge.direction(), dodge.step())
			reset_physics_interpolation()
	else:
		velocity = step / delta
		GroundSlide.move(self)
		for i in get_slide_collision_count():
			var hit := get_slide_collision(i).get_collider() as Node
			if hit != null and hit.is_in_group(&"mobs"):
				dodge.halt()
		# The run builds up again from nothing (spec 0001).
		velocity = Vector3.ZERO
	if _has_move_target:
		_path.carried()
	model.sound_dodge(dodge.tick * delta)
	if dodge.lands_now() and dodge.data.landing_radius > 0.0:
		_push_small_enemies()


func _pass_enemies() -> void:
	var radius_max := INF if dodge.teleports() else dodge.data.pass_radius_max
	room.pass_through(MeleeAim.living(get_tree()), radius_max)


func _find_clear_end() -> void:
	dodge.distance = room.clear_distance(dodge.direction(), dodge.distance, dodge.teleports())


## A Leap's landing shoves small enemies away and breaks off their attacks, the
## one exception to a wind-up holding its ground (spec 0006, rule 7).
func _push_small_enemies() -> void:
	for mob in MeleeAim.living(get_tree()):
		var close := MeleeAim.edge_distance(global_position, mob) <= dodge.data.landing_radius
		if not close or not mob.has_method(&"push_away"):
			continue
		var from := global_position
		if MeleeChaser.planar_distance(from, mob.global_position) < 0.05:
			# Right under the hero: it goes along the Leap.
			from = mob.global_position - dodge.direction()
		mob.call(&"push_away", from, dodge.data.landing_push, true)


## Where a dodge goes: the held movement keys, or else the cursor. Click to
## move always dodges to the cursor.
func _dodge_direction(keys: Vector3, aim: Vector3) -> Vector3:
	if control_scheme == ControlScheme.WASD_MOUSE_AIM and keys != Vector3.ZERO:
		return keys.normalized()
	return aim


## Reads the attack button. True when this tick's click is meant for an enemy.
func _read_attack(cursor: Variant, aim: Vector3, delta: float) -> bool:
	var pressed := Input.is_action_just_pressed("attack_primary")
	var down := Input.is_action_pressed("attack_primary")
	if not MeleeAim.is_alive(attack.target):
		attack.target = null
	if control_scheme == ControlScheme.WASD_MOUSE_AIM:
		_attack_held = down
		var at: Vector3 = cursor if cursor != null else global_position + aim
		if pressed or (down and not attack.is_winding_up()):
			attack.target = MeleeAim.pick(
				global_position, at, _hovered, attack.data.attack_range, MeleeAim.living(get_tree())
			)
		if pressed or (down and attack.swing.can_start(delta)):
			attack.swing.press(attack.aim_toward(at))
		return false
	return _read_enemy_click(pressed, down, delta)


## Click to move: a click on an enemy walks into reach, then swings. Held, it
## keeps to that enemy until they die or the button comes up.
func _read_enemy_click(pressed: bool, down: bool, delta: float) -> bool:
	if pressed:
		attack.target = _hovered
		_clicked_enemy = _hovered != null
		_click_waits = _clicked_enemy
	_attack_held = down and attack.target != null
	if attack.target == null:
		_locked_in_dodge = false
		# Never stroll onto a corpse because the button is still down.
		return _clicked_enemy and down
	if dodge.is_running():
		_locked_in_dodge = true
		if pressed:
			# The swing's own buffer decides if this click outlives the dodge.
			attack.swing.press(attack.aim_toward(attack.target.global_position))
		return true
	if _locked_in_dodge:
		_locked_in_dodge = false
		_click_waits = pressed or not attack.swing.may_move(delta)
		attack.swing.drop_presses()
	if not down and not _click_waits:
		# The button is up and its click was answered: no more to do for it. A
		# swing already begun keeps its own aim.
		attack.target = null
		clear_move_target()
		return false
	if _path.gave_up and not pressed and not down:
		# He can't get to them: ready for the next order.
		attack.target = null
		_click_waits = false
		clear_move_target()
	elif _can_strike(attack.target):
		clear_move_target()
		# A click he walked for waits here, aim and all, until the swing can start.
		if pressed or attack.swing.can_start(delta):
			attack.swing.press(attack.aim_toward(attack.target.global_position))
			_click_waits = false
	else:
		_attack_held = false
		if not attack.is_winding_up():
			_has_move_target = _path.lead(attack.target.global_position, pressed, true)
	return true


## In reach, and no wall between the two (spec 0001).
func _can_strike(mob: Node3D) -> bool:
	return attack.in_reach(mob) and MeleeChaser.no_wall_between(self, mob)


## Forgets every order given: enemy, presses and destination (death).
func forget_orders() -> void:
	_way_out = Vector3.ZERO
	attack.target = null
	attack.swing.reset()
	_attack_held = false
	_clicked_enemy = false
	_click_waits = false
	_locked_in_dodge = false
	clear_move_target()


func _read_click(cursor: Variant, attacking: bool, delta: float) -> void:
	_held_for += delta
	var pressed := Input.is_action_just_pressed("move_to_cursor")
	if pressed:
		_held_for = 0.0
		_turn_to = Vector3.ZERO
	if attacking or cursor == null or not Input.is_action_pressed("move_to_cursor"):
		return
	_has_move_target = _path.lead(cursor, pressed, false, _held_for > hold_time)
	if pressed:
		attack.swing.request_move(true)
		# Mark where the hero will stop, which is the click unless it
		# was off the walkable ground.
		spawn_click_marker(get_move_target())
		if _path.left() < arrive_distance:
			_turn_to = _flat_direction((cursor as Vector3) - global_position, Vector3.ZERO)


## After a click on ground he already stands on, he only turns to it.
func _turn_on_the_spot(delta: float) -> void:
	if _turn_to == Vector3.ZERO or _has_move_target:
		return
	var yaw := facing_yaw(_turn_to)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))
	if absf(angle_difference(rotation.y, yaw)) < 0.01:
		_turn_to = Vector3.ZERO


## Whether the hero walks this tick, once all input is read (spec 0002: rooted
## in the wind-up; moving cuts recovery short unless the attack is held).
func _may_walk(keys: Vector3, delta: float) -> bool:
	var fresh := KEY_ACTIONS.any(
		func(action: StringName) -> bool: return Input.is_action_just_pressed(action)
	)
	if fresh or ((keys != Vector3.ZERO or _has_move_target) and not _attack_held):
		attack.swing.request_move(fresh)
	elif attack.swing.is_busy():
		return false
	return attack.swing.may_move(delta)


func _wish(keys: Vector3) -> Vector3:
	var way := keys
	if way == Vector3.ZERO:
		way = _path.direction()
	return way * get_effective_move_speed()


func _mob_under_cursor() -> Node3D:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return null
	var mouse := get_viewport().get_mouse_position()
	return MeleeAim.hovered(
		cam.project_ray_origin(mouse), cam.project_ray_normal(mouse), MeleeAim.living(get_tree())
	)


static func _flat_direction(to: Vector3, fallback: Vector3) -> Vector3:
	var flat := Vector3(to.x, 0.0, to.z)
	return flat.normalized() if flat.length() > 0.01 else fallback


## Turns the hero toward aim (WASD + aim) or its movement (click to move).
## Rotation starts on the same frame, so aim input has no dead frames.
func update_facing(aim: Vector3, delta: float) -> void:
	var face := facing_direction(control_scheme, velocity, aim)
	if face != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, facing_yaw(face), 1.0 - exp(-turn_speed * delta))


## Shows a short-lived ground marker where the player clicked to move.
func spawn_click_marker(point: Vector3) -> ClickMarker:
	var marker := ClickMarker.new()
	marker.lifetime = click_marker_time
	var parent := get_parent() if get_parent() != null else self
	parent.add_child(marker)
	marker.global_position = Vector3(point.x, point.y + 0.02, point.z)
	return marker


## One movement step without move_and_slide, so tests can drive it.
## wasd_direction is the world-space keyboard direction (ZERO for none).
## walks is false while an attack roots the hero; a clicked destination waits.
func _step(wasd_direction: Vector3, delta: float, walks := true) -> void:
	var direction := wasd_direction
	if direction != Vector3.ZERO:
		clear_move_target()
	elif _has_move_target and walks and not _path.walk(delta):
		_has_move_target = false
	elif _has_move_target and walks:
		direction = _path.direction()
		if direction == Vector3.ZERO:
			_has_move_target = false
			velocity.x = 0.0
			velocity.z = 0.0

	var speed := get_effective_move_speed()
	var factor := speed / move_speed if move_speed > 0.0 else 1.0
	if _has_move_target and walks:
		var remaining := _path.left() - arrive_distance
		speed = arrival_speed(speed, remaining, deceleration * factor)
	var planar := compute_planar_velocity(
		velocity,
		direction,
		speed,
		acceleration * factor,
		deceleration * factor,
		delta,
		acceleration_ease
	)
	velocity.x = planar.x
	velocity.z = planar.z
	if is_inside_tree() and is_on_floor():
		velocity.y = 0.0
	elif is_inside_tree():
		velocity.y -= _gravity * delta

	var is_moving := planar.length() > 0.05
	if is_moving != _was_moving:
		_was_moving = is_moving
		moving_changed.emit(is_moving)


## Planar (ground) speed in m/s after this frame's step, with every bonus,
## slow, ease-in and arrival braking applied. The one source of truth for
## animation playback rate and QA's foot-slide checks; ignores falling.
func current_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Base speed with every gear, passive and buff bonus applied once.
func get_effective_move_speed() -> float:
	return MovementStats.effective_speed(
		move_speed, stats.total_bonus(), min_speed_bonus, max_speed_bonus
	)


## Sends the player walking to a world position (used by click-to-move and,
## later, by scripted story moments). A point the hero can't reach becomes
## the nearest reachable one (#87). He walks round corners (#138).
func set_move_target(point: Vector3) -> void:
	_has_move_target = _path.lead(point, true)


## The nearest point on this world's navigation map, or the point itself when
## the world has no live navigation region (unit tests, empty scenes). A level
## that was just freed keeps its region in the map until the next sync, and
## the map then answers the origin, so a point owned by no live node is ignored.
func reachable_point(point: Vector3) -> Vector3:
	if not ClickPath.has_map(self, point):
		return point
	return NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, point)


## True when `region` is still on `map` and owned by a live node. Until the
## next sync the map can answer with a region that was already freed, and
## asking the server about a freed region logs an engine error, so the map's
## own region list is checked first.
static func is_live_region(map: RID, region: RID) -> bool:
	if not region.is_valid() or not region in NavigationServer3D.map_get_regions(map):
		return false
	return is_instance_id_valid(NavigationServer3D.region_get_owner_id(region))


## Where click-to-move is heading (meaningful while has_move_target()).
func get_move_target() -> Vector3:
	return _path.end()


func has_move_target() -> bool:
	return _has_move_target


func clear_move_target() -> void:
	_has_move_target = false
	_turn_to = Vector3.ZERO
	_path.clear()


## Lets go of every movement and attack button, enemy and destination, so the
## hero stops.
## Called when the window loses focus.
func release_movement_input() -> void:
	for action in MOVE_ACTIONS:
		if InputMap.has_action(action):
			Input.action_release(action)
	clear_move_target()
	dodge.forget_press()
	if attack != null:
		attack.target = null


func _cursor_ground_point() -> Variant:
	if not is_inside_tree():
		return null
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var mouse := get_viewport().get_mouse_position()
	var ground := Plane(Vector3.UP, global_position.y)
	return ground.intersects_ray(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))


## Moves the current horizontal velocity toward direction * speed, using
## accel while there is input and decel when there is none. With input, the push
## fades from accel (standing) to accel * ease (at top speed), so the hero builds
## up to a run instead of snapping to it, but still moves on the first frame.
static func compute_planar_velocity(
	current: Vector3,
	direction: Vector3,
	speed: float,
	accel: float,
	decel: float,
	delta: float,
	ease: float = 1.0
) -> Vector3:
	var flat_direction := Vector3(direction.x, 0.0, direction.z)
	if flat_direction.length() > 1.0:
		flat_direction = flat_direction.normalized()
	var target := flat_direction * speed
	var planar := Vector3(current.x, 0.0, current.z)
	var rate := decel
	if flat_direction != Vector3.ZERO:
		var along := clampf(planar.dot(flat_direction.normalized()) / maxf(speed, 0.001), 0.0, 1.0)
		rate = accel * lerpf(1.0, ease, along)
	return planar.move_toward(target, rate * delta)


## Top speed that still lets the hero stop within remaining metres, so
## click-to-move slows into its destination instead of overshooting it.
static func arrival_speed(speed: float, remaining: float, decel: float) -> float:
	return minf(speed, sqrt(maxf(remaining, 0.0) * 2.0 * decel))


## Ground direction the hero should face: the cursor in WASD + aim mode
## (also while moving the other way), otherwise the movement direction.
## Returns ZERO when there is nothing to face, so the hero keeps its heading.
static func facing_direction(scheme: ControlScheme, velocity: Vector3, aim: Vector3) -> Vector3:
	var flat_aim := Vector3(aim.x, 0.0, aim.z)
	if scheme == ControlScheme.WASD_MOUSE_AIM and flat_aim.length() > 0.01:
		return flat_aim.normalized()
	var flat_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if scheme == ControlScheme.CLICK_TO_MOVE and flat_velocity.length() > 0.05:
		return flat_velocity.normalized()
	return Vector3.ZERO


## Y rotation (radians) that makes a node whose front is -Z face direction.
static func facing_yaw(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


## Unit direction from position to target on the ground plane, or ZERO when
## within arrive_distance.
static func direction_to_target(position: Vector3, target: Vector3, arrive: float) -> Vector3:
	var offset := Vector3(target.x - position.x, 0.0, target.z - position.z)
	if offset.length() <= arrive:
		return Vector3.ZERO
	return offset.normalized()
