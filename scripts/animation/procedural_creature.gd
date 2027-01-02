class_name ProceduralCreature
extends Node3D
## A creature that walks on its own legs. Put it under anything that moves (a
## CharacterBody3D, usually): it watches where its parent goes and steps,
## leans and bobs to match. Attacks, hits and deaths are keyed moves on top.
##
## It poses in _process from a transform interpolated between physics ticks, so
## it is smooth and the feet stay put whatever the tick and frame rates are,
## with the project's physics interpolation on or off. Subclasses build the
## body and pose what is not a leg. Bones are flat: each is set directly in the
## creature's yaw frame.

## A foot came down. For footstep sounds, dust and splashes.
signal foot(leg_index: int, position: Vector3)
## Every attack_started is followed by exactly one contact or attack_cancelled.
signal attack_started(move: KeyedMove)
## The attack was broken off (stagger, death, snap) before its blow landed.
signal attack_cancelled(move: KeyedMove)
## The blow of an attack lands, or a dying body hits the ground.
signal contact(move_name: StringName, position: Vector3)
signal reacted(reaction: HitRules.Reaction, from_position: Vector3)
## A moment the other signals don't cover, for sound and effects: &"death" on the
## killing blow, and what a creature adds (the Each-uisce's &"burst").
signal marker_reached(marker: StringName)
## The death has played out and the creature has stopped for good.
signal death_finished

## Longest step posed at once; slower frames are split up.
const LONGEST_STEP := 0.05
## The trunk sinks before a leg is straighter than this share of its reach: the
## last few degrees of a straightening knee would go by in a snap.
const SOFT_REACH := 0.975
## A foot the trunk has not come down to by this share of a leg's reach is let go.
const HOLD_REACH := 0.98
## Furthest the trunk sinks for one foot, as a leg ratio. Past this the foot is
## let go, or a body tipping over would be yanked down.
const MOST_SINK := 0.06
## How quickly the trunk sinks to a foot and comes back up, in Hz. Quicker than
## this is felt as a jolt.
const SINK_RATE := 8.0
## Share of a hit's push and tilt a trunk takes while an attack moves it.
const BUSY_HIT_SHARE := 0.4
## Seconds in which that share comes and goes.
const HIT_SHARE_TIME := 0.15
## Share of the stance after which a foot starts to roll over its toe.
const TOE_ROLL_START := 0.45
## Lowest a hip comes above the ground under it, as a share of its rest height.
const LOWEST_HIP := 0.36

@export var data: CreatureMotionData
## Physics layers the feet stand on. Used until ground_height is replaced.
@export_flags_3d_physics var ground_mask: int = 1
## Shows how mobs move without this rig: the resting body simply slides.
@export var rigid := false

var rig := LegRig.new()
var follow := BodyFollow.new()
var gaze := CreatureGaze.new()
## What it looks at, in the world. Vector3.INF: nothing, so it looks about.
var look_point := Vector3.INF
## Attacks, staggers and death. One at a time.
var main_move := MovePlayer.new()
## Clicks and flinches, laid over whatever the body is doing.
var hit_move := MovePlayer.new()
var skeleton: Skeleton3D
var body_mesh: MeshInstance3D
## Maximum life of this mob at its level. Whoever spawns an elite must set it: its
## stagger threshold is a share of this.
var max_life: float = 0.0
## Damage soaked up lately, as a share of max_life. Only elites use it.
var poise: float = 0.0
var dead := false
## The bones are made and can be posed; false while rest poses are worked out.
var built := false

## Trunk in the yaw frame this frame, and the same frame in the world.
var trunk := Transform3D.IDENTITY
var frame := Transform3D.IDENTITY

var _keys := PackedVector3Array()
var _joints := PackedVector3Array()
var _first_bones := PackedInt32Array()
## Toe roll of each foot when it last stood, in degrees.
var _leans := PackedFloat32Array()
## Toe roll each foot shows.
var _drawn_leans := PackedFloat32Array()
## Toe roll each foot was carried off with.
var _held_leans := PackedFloat32Array()
var _ray: RayCast3D
var _finished := false
## How far the trunk is sunk so that planted legs reach (y only).
var _sink := DampedSpring.new()
## Share of a hit the trunk takes now: see BUSY_HIT_SHARE.
var _hit_share: float = 1.0
## The attack in its wind-up, until its blow lands or it is broken off.
var _winding_up: KeyedMove
## The parent's place at the last two physics ticks.
var _tick_from := Transform3D.IDENTITY
var _tick_to := Transform3D.IDENTITY


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After everything that moves the parent.
	process_physics_priority = 1000
	_keys.resize(MoveTrack.CHANNEL_COUNT)
	_joints.resize(5)
	_leans.resize(data.legs.size())
	_drawn_leans.resize(data.legs.size())
	_held_leans.resize(data.legs.size())
	skeleton = Skeleton3D.new()
	skeleton.top_level = true
	add_child(skeleton)
	_make_ray()
	rig.setup(data, _ray_height)
	rig.foot_planted.connect(func(leg: int, at: Vector3) -> void: foot.emit(leg, at))
	main_move.contact.connect(_on_contact)
	main_move.finished.connect(_on_main_finished)
	_make_bones()
	_make_body()
	built = true
	snap()


func _physics_process(_delta: float) -> void:
	_tick_from = _tick_to
	_tick_to = global_transform
	if _tick_from.origin.distance_to(_tick_to.origin) > LegRig.TELEPORT:
		_tick_from = _tick_to


func _process(delta: float) -> void:
	move_to(delta, _parent_place(Engine.get_physics_interpolation_fraction()))


## Poses one drawn frame with the body at goal, in as many parts as it needs.
func move_to(delta: float, goal: Transform3D) -> void:
	if _finished:
		return
	var parts := maxi(1, ceili(delta / LONGEST_STEP))
	var from := rig.origin
	var from_yaw := rig.yaw
	var to_yaw := goal.basis.get_euler().y
	if from.distance_to(goal.origin) > LegRig.TELEPORT:
		parts = 1
	for i in parts:
		var part := float(i + 1) / parts
		var facing := lerp_angle(from_yaw, to_yaw, part)
		advance(delta / parts, from.lerp(goal.origin, part), facing)
	_show()


## Steps the whole creature to a new place. _process does this every frame;
## tests and tools may call it by hand. Does nothing once a death has ended.
func advance(delta: float, to: Vector3, facing: float) -> void:
	if delta <= 0.0 or _finished:
		return
	rig.advance(delta, to, facing)
	main_move.advance(delta)
	hit_move.advance(delta)
	_mix_moves(delta)
	poise = maxf(poise - data.poise_regen_share * delta, 0.0)
	frame = Transform3D(Basis(Vector3.UP, rig.yaw), rig.origin)
	_look(delta)
	if rigid:
		trunk = Transform3D.IDENTITY
		_pose_rigid()
	else:
		follow.breath = move_toward(follow.breath, 0.0 if dead else 1.0, delta * 3.0)
		follow.advance(delta, rig)
		_pose(delta)
	if _finished:
		death_finished.emit()


## Drops the creature where its parent is, standing at rest. Breaks off an
## attack. A dead one stays dead: see reset().
func snap() -> void:
	_break_off()
	if not dead:
		main_move.stop()
		hit_move.stop()
	_tick_to = global_transform
	_tick_from = _tick_to
	var goal := global_transform
	rig.place(goal.origin, goal.basis.get_euler().y)
	follow.reset(rig)
	gaze.reset()
	_sink.reset()
	_drawn_leans.fill(0.0)
	advance(0.0001, rig.origin, rig.yaw)
	_show()


## Brings the creature back as new where its parent is, for a respawn or a pool.
func reset() -> void:
	_break_off()
	dead = false
	_finished = false
	poise = 0.0
	main_move.stop()
	hit_move.stop()
	_keys.fill(Vector3.ZERO)
	follow.breath = 1.0
	_revive()
	snap()


## Feet ask this for the ground: func(point: Vector3) -> float.
func set_ground_height(height: Callable) -> void:
	rig.ground = height


## Starts an attack on this frame. Returns false when it can't: dead, staggered
## or still busy with the last one.
func attack(move_name: StringName = &"attack") -> bool:
	var move := data.find_move(move_name)
	if dead or move == null or main_move.is_playing():
		return false
	if hit_move.move != null and hit_move.move.name == &"notice":
		hit_move.play(null)
	main_move.play(move)
	_winding_up = move
	attack_started.emit(move)
	return true


## It has just seen its prey: its keyed "notice", laid over its walk so that it
## holds nothing up. A hit or an attack takes over from it.
func notice() -> void:
	var move := data.find_move(&"notice")
	if dead or move == null or main_move.is_playing() or hit_move.is_playing():
		return
	hit_move.play(move)


## Seconds from the start of an attack to its blow.
func contact_time(move_name: StringName = &"attack") -> float:
	var move := data.find_move(move_name)
	return move.contact_time if move else -1.0


func is_staggered() -> bool:
	return main_move.move != null and main_move.move.name == &"stagger"


## Answers a hit by the rules of the creature's role. from_position is where
## the attacker stands. A staggered creature soaks hits without building up the
## next stagger, so it can't be held in one for good.
func take_hit(damage: float, heavy: bool, from_position: Vector3) -> HitRules.Reaction:
	if dead or is_staggered():
		return HitRules.Reaction.NONE
	if data.role == HitRules.Role.ELITE:
		if max_life > 0.0:
			poise += damage / max_life
		else:
			push_error("%s can't stagger: max_life was never set" % name)
	var reaction := HitRules.reaction(data.role, heavy, poise, data.stagger_share)
	var away := (from_position - rig.origin).rotated(Vector3.UP, -rig.yaw)
	var heading := atan2(-away.x, -away.z)
	match reaction:
		HitRules.Reaction.CLICK:
			hit_move.play(data.find_move(&"hit_light"), heading)
		HitRules.Reaction.FLINCH:
			hit_move.play(data.find_move(&"hit_heavy"), heading)
		HitRules.Reaction.STAGGER:
			poise = 0.0
			_break_off()
			main_move.play(data.find_move(&"stagger"), heading)
	reacted.emit(reaction, from_position)
	return reaction


func die() -> void:
	if dead:
		return
	dead = true
	_break_off()
	hit_move.play(null)
	main_move.play(data.find_move(&"death"))
	marker_reached.emit(&"death")


func is_finished() -> bool:
	return _finished


## World position of a solved foot as drawn, for checks and effects.
func drawn_foot(leg: int) -> Vector3:
	var bone := _first_bones[leg] + data.legs[leg].bone_count() - 1
	var tip := skeleton.get_bone_pose(bone) * Vector3(0.0, data.legs[leg].tip, 0.0)
	return frame * tip


## Joint k of a leg as drawn, in the yaw frame: 0 is the hip.
func leg_joint(leg: int, k: int) -> Vector3:
	return skeleton.get_bone_pose(_first_bones[leg] + k).origin


## Triangles in the placeholder body.
func triangle_count() -> int:
	return body_mesh.mesh.get_faces().size() / 3 if body_mesh else 0


# What subclasses fill in.


## Adds the bones that are not legs, after the legs.
func _make_bones() -> void:
	for i in data.legs.size():
		var leg := data.legs[i]
		_solve_leg(i, Transform3D.IDENTITY, leg.foot, 0.0, 0.0)
		_first_bones.append(skeleton.get_bone_count())
		var flat := _leg_plane(leg.bone_count())
		for k in leg.bone_count():
			_add_bone("Leg%d_%d" % [i, k], _bone_place(k, flat))


## Builds the mesh, with the skeleton at rest.
func _make_body() -> void:
	pass


## Poses bones that are not legs.
func _pose_parts(_delta: float) -> void:
	pass


## Undoes what a death did to materials and effects.
func _revive() -> void:
	pass


# Shared pieces.


func _look(delta: float) -> void:
	var at := Vector3.INF
	if look_point.is_finite():
		at = frame.affine_inverse() * look_point
	var resting := not dead and not main_move.is_playing() and rig.activity < 0.05
	gaze.advance(delta, data, at, resting, not dead and not is_staggered())


func _pose(delta: float) -> void:
	_pose_trunk()
	_hold_feet(delta)
	_roll_toes(delta)
	_lower_to_reach(delta)
	_keep_hips_up()
	var into := frame.affine_inverse()
	for i in data.legs.size():
		_solve_and_set(i, trunk, into * rig.feet[i])
	_pose_parts(delta)


func _pose_rigid() -> void:
	for i in data.legs.size():
		_solve_leg(i, Transform3D.IDENTITY, data.legs[i].foot, 0.0, 0.0)
		_set_leg_bones(i)
	_pose_parts(0.0)


func _pose_trunk() -> void:
	var turn := follow.tilt + deg_to_rad(1.0) * _keys[MoveTrack.Channel.BODY_ROT]
	var shift := _keys[MoveTrack.Channel.BODY_POS] + Vector3(0.0, follow.height, 0.0)
	trunk = Transform3D(Basis.from_euler(turn, EULER_ORDER_YXZ), shift)


## Lays a hit over the main move. A trunk busy with an attack takes only part
## of it, or the two together would fold legs whose feet stay planted. Shell,
## claws and head always take all of it.
func _mix_moves(delta: float) -> void:
	for i in _keys.size():
		_keys[i] = main_move.values[i] + hit_move.values[i]
	# Eased, so an attack that starts or ends in the middle of a hit can't pop.
	var wanted := BUSY_HIT_SHARE if main_move.is_playing() else 1.0
	_hit_share = move_toward(_hit_share, wanted, delta / HIT_SHARE_TIME)
	# Turn and shift shrink together: the shift holds the turn's pivot.
	for i: int in [MoveTrack.Channel.BODY_POS, MoveTrack.Channel.BODY_ROT]:
		_keys[i] = main_move.values[i] + hit_move.values[i] * _hit_share


## Lifts a trunk that moves on top of each other would push into the ground. A
## dying body may go all the way down.
func _keep_hips_up() -> void:
	var standing := 1.0 - clampf(_keys[MoveTrack.Channel.FREE].z, 0.0, 1.0)
	var lift := 0.0
	for i in data.legs.size():
		var hip := data.legs[i].hip
		var foot := data.legs[i].foot
		# On a slope the ground under the hip lies between body and foot.
		var out := Vector2(hip.x, hip.z).length() / Vector2(foot.x, foot.z).length()
		var floor_height := (rig.footing(i) - rig.origin.y) * minf(out, 1.0)
		lift = maxf(lift, floor_height + LOWEST_HIP * hip.y - (trunk * hip).y)
	trunk.origin.y += lift * standing


## Front feet carried by an attack, and every foot in a death curl.
func _hold_feet(delta: float) -> void:
	var free := _keys[MoveTrack.Channel.FREE]
	for i in data.legs.size():
		var leg := data.legs[i]
		var weight := 0.0
		var point := leg.foot
		if i < 2:
			weight = clampf(free[i], 0.0, 1.0)
			point += _keys[MoveTrack.Channel.FOOT_L + i]
		if free.z > 0.0:
			# Legs give way one after another, not in step. One cut off in the
			# middle of an attack goes over from where that was carrying it.
			var late := 0.35 * fposmod(i * 0.377 + 0.1, 1.0)
			var curl := smoothstep(late, late + 0.65, free.z)
			weight = 1.0 - (1.0 - weight) * (1.0 - curl)
			point = point.lerp(leg.curl, curl / maxf(weight, 0.0001))
		rig.hold_foot(i, weight, frame * (trunk * point), delta)


## Sinks the trunk smoothly toward where every planted leg reaches its foot. A foot
## that gets out of reach before the trunk is there is let go: pulled down to it at
## once, the trunk would fall several centimetres in one frame.
func _lower_to_reach(delta: float) -> void:
	var into := frame.affine_inverse()
	var drop := 0.0
	var furthest := 0.0
	var most := MOST_SINK * data.leg_length()
	for i in data.legs.size():
		if rig.states[i] != LegRig.State.DOWN:
			continue
		var need := _sink_for(i, into * rig.feet[i], SOFT_REACH)
		furthest = maxf(furthest, need)
		if need < most:
			drop = maxf(drop, need)
	trunk.origin.y -= _sink.step(Vector3(0.0, drop, 0.0), SINK_RATE, 1.0, delta).y
	# In a move the feet are the footing of a blow or a fall: they hold on to the last.
	if furthest <= _sink.value.y or main_move.is_playing() or hit_move.is_playing():
		return
	for i in data.legs.size():
		if rig.states[i] == LegRig.State.DOWN:
			if _sink_for(i, into * rig.feet[i], HOLD_REACH) > 0.0:
				rig.release(i)


## How far the trunk must sink for a leg to reach a foot at, in the yaw frame, with
## this share of its length. INF when sinking does not help.
func _sink_for(index: int, at: Vector3, share: float) -> float:
	var leg := data.legs[index]
	var hip := _hip_place(leg, trunk, at)
	var line := hip - at - _tip_direction(leg, _drawn_leans[index]) * leg.tip
	var flat := line.x * line.x + line.z * line.z
	var reach := pow(leg.reach() * share, 2.0)
	return line.y - sqrt(reach - flat) if flat < reach else INF


func _solve_and_set(leg: int, body: Transform3D, at: Vector3) -> void:
	var miss := _solve_leg(leg, body, at, _drawn_leans[leg], 1.0)
	if miss > 0.0005:
		rig.release(leg)
	_set_leg_bones(leg)


## Solves a leg in the yaw frame into _joints. lean is extra tilt of the last
## segment, in degrees, on top of its rest.
func _solve_leg(index: int, body: Transform3D, at: Vector3, lean: float, slide: float) -> float:
	var leg := data.legs[index]
	var hip := _hip_place(leg, body, at) if slide > 0.0 else body * leg.hip
	# A curling leg folds out to the side, not up through the body.
	var curled := _keys[MoveTrack.Channel.FREE].z
	var pole := body.basis * (leg.bend - leg.tip_axis * (2.5 * curled * leg.curl_splay))
	return LegIK.solve(_joints, 0, leg, hip, at, _tip_direction(leg, lean), pole)


func _hip_place(leg: LegSpec, body: Transform3D, at: Vector3) -> Vector3:
	var hip := body * leg.hip
	var swing := at - body * leg.foot
	swing.y = 0.0
	return hip + swing.limit_length(0.6) * data.hip_slide


func _tip_direction(leg: LegSpec, lean: float) -> Vector3:
	var angle := deg_to_rad(leg.tip_rest_deg + lean)
	return Vector3.UP * cos(angle) + leg.tip_axis * sin(angle)


## Extra lean of a hoof or dactyl: rolls over the toe late in the stance,
## folds in the swing and opens again to land. Each part starts from where the
## last one left off, so a step cut short, early or late never snaps the toe.
func _roll_toes(delta: float) -> void:
	# No quicker than an even gait rolls it at its quickest (the slope of the
	# smoothstep below), with a little to spare. A foot that lands late in its
	# phase would else stand on its toe at once.
	var steepest := 1.5 / (1.0 - TOE_ROLL_START)
	var share := LegRig.PACE_MARGIN * steepest * rig.stances_per_second() * delta
	for i in data.legs.size():
		var leg := data.legs[i]
		var fold := leg.tip_swing_deg - leg.tip_rest_deg
		if rig.states[i] == LegRig.State.HELD:
			var free := _keys[MoveTrack.Channel.FREE]
			var weight := clampf(free[i], 0.0, 1.0) if i < 2 else 0.0
			var carried := lerpf(_held_leans[i], 0.7 * fold, weight)
			var curl := leg.tip_curl_deg - leg.tip_rest_deg
			_drawn_leans[i] = lerpf(carried, curl, clampf(free.z, 0.0, 1.0))
			continue
		var lean := 0.0
		if rig.states[i] == LegRig.State.SWING:
			var t := rig.swings[i]
			lean = lerpf(_leans[i], fold, smoothstep(0.0, 0.4, t))
			lean *= 1.0 - smoothstep(0.45, 1.0, t)
		else:
			var late := rig.phases[i] / rig.duty
			var push := leg.tip_push_deg - leg.tip_rest_deg
			if late < 1.0:
				lean = push * rig.activity * smoothstep(TOE_ROLL_START, 1.0, late)
			lean = move_toward(_drawn_leans[i], lean, absf(push) * share)
			_leans[i] = lean
		_held_leans[i] = lean
		_drawn_leans[i] = lean


func _set_leg_bones(index: int) -> void:
	var first := _first_bones[index]
	var count := data.legs[index].bone_count()
	var flat := _leg_plane(count)
	for k in count:
		skeleton.set_bone_pose(first + k, _bone_place(k, flat))


## Normal of the plane the solved leg in _joints bends in.
func _leg_plane(count: int) -> Vector3:
	return (_joints[count - 1] - _joints[0]).cross(_joints[1] - _joints[0])


## Bone k of the leg in _joints: +Y runs down the bone, +X out of its plane.
func _bone_place(k: int, flat: Vector3) -> Transform3D:
	var along := (_joints[k + 1] - _joints[k]).normalized()
	var x := (flat - along * along.dot(flat)).normalized()
	return Transform3D(Basis(x, along, x.cross(along)), _joints[k])


## A bone at from pointing its +Y at to, +Z leaning toward hint.
static func aim(from: Vector3, to: Vector3, hint: Vector3) -> Transform3D:
	var along := (to - from).normalized()
	var x := along.cross(hint).normalized()
	return Transform3D(Basis(x, along, x.cross(along)), from)


## The turn a rotation makes about a point.
static func about(point: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, point - turn * point)


func _add_bone(bone_name: String, rest: Transform3D) -> int:
	var bone := skeleton.add_bone(bone_name)
	skeleton.set_bone_rest(bone, rest)
	skeleton.set_bone_pose(bone, rest)
	return bone


## Gives the built mesh to the skeleton with its present pose as rest.
func _dress(mesh: ArrayMesh) -> void:
	body_mesh = _dress_extra(mesh)
	body_mesh.name = "PlaceholderBody"


## Hangs another mesh with its own material on the same bones.
func _dress_extra(mesh: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	skeleton.add_child(part)
	part.skin = skeleton.create_skin_from_rest_transforms()
	part.skeleton = part.get_path_to(skeleton)
	# Bones carry the mesh well outside its rest box.
	part.extra_cull_margin = 2.0
	return part


func _show() -> void:
	skeleton.global_transform = frame


## Where the parent is drawn, fraction of the way between two physics ticks.
## Uses the engine's interpolation when it is on and its own when it is off.
func _parent_place(fraction: float) -> Transform3D:
	var parent := get_parent() as Node3D
	if parent and parent.is_physics_interpolated_and_enabled():
		return parent.get_global_transform_interpolated() * transform
	return _tick_from.interpolate_with(_tick_to, clampf(fraction, 0.0, 1.0))


func _make_ray() -> void:
	_ray = RayCast3D.new()
	_ray.top_level = true
	_ray.enabled = false
	_ray.collision_mask = ground_mask
	_ray.target_position = Vector3(0.0, -3.0, 0.0)
	add_child(_ray)
	var body := get_parent() as CollisionObject3D
	if body:
		_ray.add_exception(body)


func _ray_height(point: Vector3) -> float:
	_ray.global_position = Vector3(point.x, rig.origin.y + 1.2, point.z)
	_ray.force_raycast_update()
	return _ray.get_collision_point().y if _ray.is_colliding() else rig.origin.y


## Tells listeners that the blow they were warned of won't come.
func _break_off() -> void:
	var broken := _winding_up
	_winding_up = null
	if broken:
		attack_cancelled.emit(broken)


func _on_contact(move: KeyedMove) -> void:
	_winding_up = null
	contact.emit(move.name, frame * move.strike_point)


func _on_main_finished(move: KeyedMove) -> void:
	_winding_up = null
	if move.hold:
		_finished = true
