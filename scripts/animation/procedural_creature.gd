class_name ProceduralCreature
extends Node3D
## A creature that walks on its own legs. Put it under anything that moves (a
## CharacterBody3D, usually): it watches where its parent goes and steps,
## leans and bobs to match. Attacks, hits and deaths are keyed moves on top.
##
## It poses in _process from the interpolated transform, so it is smooth and
## the feet stay put whatever the physics tick rate is. Subclasses build the
## body and pose what is not a leg. Bones are flat: each is set directly in the
## creature's yaw frame.

## A foot came down. For footstep sounds, dust and splashes.
signal foot(leg_index: int, position: Vector3)
signal attack_started(move: KeyedMove)
## The blow of an attack lands, or a dying body hits the ground.
signal contact(move_name: StringName, position: Vector3)
signal reacted(reaction: HitRules.Reaction, from_position: Vector3)
## The death has played out and the creature has stopped for good.
signal death_finished

## Longest step posed at once; slower frames are split up.
const LONGEST_STEP := 0.05
## The trunk sinks before a leg is straighter than this share of its reach: the
## last few degrees of a straightening knee would go by in a snap.
const SOFT_REACH := 0.975

@export var data: CreatureMotionData
## Physics layers the feet stand on. Used until ground_height is replaced.
@export_flags_3d_physics var ground_mask: int = 1
## Shows how mobs move without this rig: the resting body simply slides.
@export var rigid := false

var rig := LegRig.new()
var follow := BodyFollow.new()
## Attacks, staggers and death. One at a time.
var main_move := MovePlayer.new()
## Clicks and flinches, laid over whatever the body is doing.
var hit_move := MovePlayer.new()
var skeleton: Skeleton3D
var body_mesh: MeshInstance3D
var poise: float = 0.0
var dead := false

## Trunk in the yaw frame this frame, and the same frame in the world.
var trunk := Transform3D.IDENTITY
var frame := Transform3D.IDENTITY

var _keys := PackedVector3Array()
var _joints := PackedVector3Array()
var _first_bones := PackedInt32Array()
## Toe roll of each foot when it last stood, in degrees.
var _leans := PackedFloat32Array()
var _ray: RayCast3D
var _finished := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_keys.resize(MoveTrack.CHANNEL_COUNT)
	_joints.resize(5)
	_leans.resize(data.legs.size())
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
	snap()


func _process(delta: float) -> void:
	if _finished:
		return
	var goal := _parent_place()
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
## tests and tools may call it by hand.
func advance(delta: float, to: Vector3, facing: float) -> void:
	if delta <= 0.0:
		return
	rig.advance(delta, to, facing)
	main_move.advance(delta)
	hit_move.advance(delta)
	for i in _keys.size():
		_keys[i] = main_move.values[i] + hit_move.values[i]
	poise = maxf(poise - data.poise_regen * delta, 0.0)
	frame = Transform3D(Basis(Vector3.UP, rig.yaw), rig.origin)
	if rigid:
		trunk = Transform3D.IDENTITY
		_pose_rigid()
	else:
		follow.breath = move_toward(follow.breath, 0.0 if dead else 1.0, delta * 3.0)
		follow.advance(delta, rig)
		_pose(delta)
	if _finished:
		death_finished.emit()


## Drops the creature where its parent is, standing at rest.
func snap() -> void:
	var goal := _parent_place()
	rig.place(goal.origin, goal.basis.get_euler().y)
	follow.reset(rig)
	advance(0.0001, rig.origin, rig.yaw)
	_show()


## Feet ask this for the ground: func(point: Vector3) -> float.
func set_ground_height(height: Callable) -> void:
	rig.ground = height


## Starts an attack on this frame. Returns false when it can't.
func attack(move_name: StringName = &"attack") -> bool:
	var move := data.find_move(move_name)
	if dead or move == null or is_staggered():
		return false
	main_move.play(move)
	attack_started.emit(move)
	return true


## Seconds from the start of an attack to its blow.
func contact_time(move_name: StringName = &"attack") -> float:
	var move := data.find_move(move_name)
	return move.contact_time if move else -1.0


func is_staggered() -> bool:
	return main_move.move != null and main_move.move.name == &"stagger"


## Answers a hit by the rules of the creature's role. from_position is where
## the attacker stands.
func take_hit(damage: float, heavy: bool, from_position: Vector3) -> HitRules.Reaction:
	if dead:
		return HitRules.Reaction.NONE
	poise += damage
	var reaction := HitRules.reaction(data.role, heavy, poise, data.stagger_damage)
	var away := (from_position - rig.origin).rotated(Vector3.UP, -rig.yaw)
	var heading := atan2(-away.x, -away.z)
	match reaction:
		HitRules.Reaction.CLICK:
			hit_move.play(data.find_move(&"hit_light"), heading)
		HitRules.Reaction.FLINCH:
			hit_move.play(data.find_move(&"hit_heavy"), heading)
		HitRules.Reaction.STAGGER:
			poise = 0.0
			main_move.play(data.find_move(&"stagger"), heading)
	reacted.emit(reaction, from_position)
	return reaction


func die() -> void:
	if dead:
		return
	dead = true
	hit_move.play(null)
	main_move.play(data.find_move(&"death"))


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


# Shared pieces.


func _pose(delta: float) -> void:
	_pose_trunk()
	_hold_feet(delta)
	_lower_to_reach()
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
	var turned := Basis.from_euler(turn, EULER_ORDER_YXZ)
	var pivot := main_move.pivot
	var shift := _keys[MoveTrack.Channel.BODY_POS] + Vector3(0.0, follow.height, 0.0)
	trunk = Transform3D(turned, pivot - turned * pivot + shift)


## Front feet carried by an attack, and every foot in a death curl.
func _hold_feet(delta: float) -> void:
	var free := _keys[MoveTrack.Channel.FREE]
	for i in data.legs.size():
		var leg := data.legs[i]
		if free.z > 0.0:
			# Legs give way one after another, not in step.
			var late := 0.35 * fposmod(i * 0.377 + 0.1, 1.0)
			var curl := smoothstep(late, late + 0.65, free.z)
			rig.hold_foot(i, curl, frame * (trunk * leg.curl), delta)
		elif i < 2:
			var weight := free.x if i == 0 else free.y
			var offset := _keys[MoveTrack.Channel.FOOT_L + i]
			rig.hold_foot(i, clampf(weight, 0.0, 1.0), frame * (trunk * (leg.foot + offset)), delta)


## Sinks the trunk until every planted leg can reach its foot.
func _lower_to_reach() -> void:
	var into := frame.affine_inverse()
	var drop := 0.0
	for i in data.legs.size():
		if rig.states[i] != LegRig.State.DOWN:
			continue
		var leg := data.legs[i]
		var at := into * rig.feet[i]
		var hip := _hip_place(leg, trunk, at)
		var line := hip - at - _tip_direction(leg, _tip_lean(i)) * leg.tip
		var flat := line.x * line.x + line.z * line.z
		var reach := pow(leg.reach() * SOFT_REACH, 2.0)
		if flat < reach:
			drop = maxf(drop, line.y - sqrt(reach - flat))
	trunk.origin.y -= drop


func _solve_and_set(leg: int, body: Transform3D, at: Vector3) -> void:
	var miss := _solve_leg(leg, body, at, _tip_lean(leg), 1.0)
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
## last one left off, so a step cut short or early never snaps the toe.
func _tip_lean(index: int) -> float:
	var leg := data.legs[index]
	var fold := leg.tip_swing_deg - leg.tip_rest_deg
	var curled := _keys[MoveTrack.Channel.FREE].z
	if curled > 0.0:
		return lerpf(_leans[index], leg.tip_curl_deg - leg.tip_rest_deg, curled)
	match rig.states[index]:
		LegRig.State.HELD:
			var weight := _keys[MoveTrack.Channel.FREE][index & 1]
			return lerpf(_leans[index], 0.7 * fold, clampf(weight, 0.0, 1.0))
		LegRig.State.SWING:
			var t := rig.swings[index]
			var folding := lerpf(_leans[index], fold, smoothstep(0.0, 0.4, t))
			return folding * (1.0 - smoothstep(0.45, 1.0, t))
	var late := rig.phases[index] / rig.duty
	var push := leg.tip_push_deg - leg.tip_rest_deg
	_leans[index] = push * rig.activity * smoothstep(0.45, 1.0, late) if late < 1.0 else 0.0
	return _leans[index]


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


func _parent_place() -> Transform3D:
	if is_inside_tree() and is_physics_interpolated_and_enabled():
		return get_global_transform_interpolated()
	var parent := get_parent() as Node3D
	if parent and parent.is_physics_interpolated_and_enabled():
		return parent.get_global_transform_interpolated() * transform
	return global_transform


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


func _on_contact(move: KeyedMove) -> void:
	contact.emit(move.name, frame * move.strike_point)


func _on_main_finished(move: KeyedMove) -> void:
	if move.hold:
		_finished = true
