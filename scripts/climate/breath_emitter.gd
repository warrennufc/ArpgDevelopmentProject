class_name BreathEmitter
extends Node3D
## Visible breath: soft painterly puffs from the nose or mouth in cold air.
##
## Attach under the head: a BoneAttachment3D on the "Head" bone for skinned
## characters, or a fixed point at mouth height on stand-in bodies. This node's
## origin is the tip of the nose and its -Z axis is the way the face looks.
##
## Every out-breath of the [BreathCycle] lets a puff of breath go: through the
## nostrils, angled down, while the hero is calm; through the mouth, forwards
## and bigger, once they are out of breath. How much shows depends on the
## hidden climate where the hero stands ([method ClimateZone.profile_at]), so
## nothing shows in warm zones and it fades in when walking into a cold pocket.
##
## Puffs live in world space: they stay behind and drift on the zone's wind
## while the hero runs on. One MultiMesh draw call for all of them.

const PUFF_SHADER := preload("res://assets/shaders/breath_puff.gdshader")
const CLIMATE_CHECK_INTERVAL := 0.25

## Body whose movement drives exertion. Uses its current_speed() and
## get_effective_move_speed() when it has them (the Player does), otherwise its
## measured speed against [member run_speed]. Empty: the nearest Node3D parent
## that is a CharacterBody3D.
@export var body_path: NodePath
## Speed treated as a full run when the body cannot say its own top speed.
@export var run_speed := 6.0
## Effort of running flat out (0..1). Exertion eases toward it while running.
@export_range(0.0, 1.0) var run_effort := 0.5
## Climate to use instead of looking up the zones (previews, tests).
@export var climate_override: ClimateProfile
## Seconds for the breath to fade in or out when the climate changes.
@export var climate_fade_time := 1.2
@export_group("Look")
## Breath colour where the cloud is thick, and where it is thin.
@export var light_color := Color(0.87, 0.9, 0.93)
@export var shade_color := Color(0.55, 0.62, 0.74)
## Opacity of the thickest part of a fresh puff at full visibility.
@export_range(0.0, 1.0) var peak_alpha := 0.4
## Puff diameter in metres as it leaves, and fully spread.
@export var start_size := 0.03
@export var end_size := 0.14
## Share of the zone wind that pushes breath. Kept low: breath fades within
## about 10 cm (M, 2026-12-20), long before wind can carry it far.
@export_range(0.0, 1.0) var wind_share := 0.3
@export var max_puffs := 96
@export var random_seed := 7
@export_group("Flow")
## Puffs a second at full out-flow, through the nose (shared by both nostrils)
## and through the mouth.
@export var nose_rate := 8.0
@export var mouth_rate := 10.0
## Out-flow speed in m/s at full flow.
@export var nose_speed := 0.35
@export var mouth_speed := 0.5
## Degrees below the facing direction that nose and mouth breath leave at.
@export var nose_angle := 50.0
@export var mouth_angle := 14.0
## Half distance between the nostrils, metres.
@export var nostril_spread := 0.012
## Mouth position relative to the nose tip (this node), in its local space.
@export var mouth_offset := Vector3(0.0, -0.045, 0.012)

## The breathing clock. Read it to sync a chest breathing layer.
## PLACEHOLDER: no chest breathing layer reads it yet (issue #97).
var cycle := BreathCycle.new()
## How much breath shows in the current climate, 0..1 (smoothed).
var visibility := 0.0

var _target_visibility := 0.0
var _profile: ClimateProfile
var _climate_timer := 0.0
var _spawn_accumulator := 0.0
var _last_position := Vector3.ZERO
var _head_velocity := Vector3.ZERO
var _has_last_position := false
var _body_last := Vector3.ZERO
var _has_body_last := false
var _rng := RandomNumberGenerator.new()
var _puffs: Array[Dictionary] = []
var _mesh_instance: MultiMeshInstance3D
var _multimesh: MultiMesh
var _material: ShaderMaterial


func _ready() -> void:
	_rng.seed = random_seed
	_build_mesh()
	_refresh_climate(true)


func _process(delta: float) -> void:
	tick(delta)


## One update: breathing, climate, spawning and puff motion. Public so tests
## and capture drivers can step it with a fixed delta.
func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	_track_head(delta)
	cycle.step(delta, _effort(delta))
	_climate_timer -= delta
	if _climate_timer <= 0.0:
		_refresh_climate(false)
	visibility = move_toward(visibility, _target_visibility, delta / maxf(climate_fade_time, 0.01))
	_spawn(delta)
	_update_puffs(delta)
	_write_mesh()


## Extra effort from an action, e.g. 0.06 per swing, 0.08 per dodge.
## PLACEHOLDER: nothing calls this yet; swings and dodges hook in with issue #98.
func add_exertion(amount: float) -> void:
	cycle.add_burst(amount)


## The climate the breath is reacting to right now.
func current_profile() -> ClimateProfile:
	return _profile


## Number of puffs alive (for tests and the debug readout).
func puff_count() -> int:
	return _puffs.size()


## World positions of the live puffs, oldest first (for tests and tools).
func puff_positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for puff in _puffs:
		out.append(puff["pos"])
	return out


func _body() -> Node3D:
	if not body_path.is_empty():
		return get_node_or_null(body_path) as Node3D
	var node := get_parent()
	while node != null:
		if node is CharacterBody3D:
			return node
		node = node.get_parent()
	return null


func _effort(delta: float) -> float:
	var body := _body()
	if body == null:
		return 0.0
	var speed := 0.0
	var top := run_speed
	if body.has_method("current_speed"):
		speed = body.call("current_speed")
		if body.has_method("get_effective_move_speed"):
			top = body.call("get_effective_move_speed")
	else:
		var here := drawn_transform(body).origin
		if _has_body_last:
			var moved := here - _body_last
			speed = Vector2(moved.x, moved.z).length() / delta
		_body_last = here
		_has_body_last = true
	return run_effort * clampf(speed / maxf(top, 0.01), 0.0, 1.0)


## Where a node is drawn this render frame. With physics interpolation on,
## global_transform is the latest physics tick, up to one tick ahead of the
## drawn hero, and above 120 fps it holds still on frames with no tick.
static func drawn_transform(node: Node3D) -> Transform3D:
	if node.is_inside_tree() and node.is_physics_interpolated_and_enabled():
		return node.get_global_transform_interpolated()
	return node.global_transform


func _track_head(delta: float) -> void:
	var here := drawn_transform(self).origin
	if _has_last_position:
		var measured := (here - _last_position) / delta
		_head_velocity = _head_velocity.lerp(measured, 1.0 - exp(-delta / 0.05))
	_last_position = here
	_has_last_position = true


func _refresh_climate(immediate: bool) -> void:
	_climate_timer = CLIMATE_CHECK_INTERVAL
	if climate_override != null:
		_profile = climate_override
	elif is_inside_tree():
		_profile = ClimateZone.profile_at(get_tree(), global_position)
	else:
		_profile = ClimateProfile.new()
	_target_visibility = _profile.breath_visibility()
	if immediate:
		visibility = _target_visibility


func _spawn(delta: float) -> void:
	var flow := cycle.exhale_flow()
	if flow <= 0.0 or visibility <= 0.01:
		_spawn_accumulator = 0.0
		return
	var mouth := cycle.through_mouth
	var rate := mouth_rate if mouth else nose_rate
	_spawn_accumulator += rate * flow * delta
	while _spawn_accumulator >= 1.0:
		_spawn_accumulator -= 1.0
		_emit_puff(mouth, flow)


func _emit_puff(mouth: bool, flow: float) -> void:
	if _puffs.size() >= max_puffs:
		_puffs.pop_front()
	var drawn := drawn_transform(self)
	var basis := drawn.basis.orthonormalized()
	var forward := -basis.z
	var down := -basis.y
	var angle := deg_to_rad(mouth_angle if mouth else nose_angle)
	var direction := (forward * cos(angle) + down * sin(angle)).normalized()
	var spread := deg_to_rad(14.0 if mouth else 10.0)
	direction = direction.rotated(basis.x, _rng.randf_range(-spread, spread))
	direction = direction.rotated(basis.y, _rng.randf_range(-spread, spread))
	var origin := drawn.origin
	if mouth:
		origin = drawn * mouth_offset
	else:
		var side := nostril_spread if _rng.randf() < 0.5 else -nostril_spread
		origin += basis.x * side
	var speed := (mouth_speed if mouth else nose_speed) * lerpf(0.45, 1.0, flow)
	var life := lerpf(0.35, 0.5, visibility) * _rng.randf_range(0.85, 1.15)
	var size_scale := 1.0 if mouth else 0.85
	(
		_puffs
		. append(
			{
				"pos": origin,
				"vel": _head_velocity + direction * speed,
				"age": 0.0,
				"life": life,
				"size0": start_size * size_scale,
				"size1": end_size * size_scale * lerpf(0.8, 1.0, cycle.depth()),
				"alpha": peak_alpha * lerpf(0.55, 1.0, flow),
				"spin": _rng.randf_range(0.0, TAU),
				"seed": _rng.randf(),
			}
		)
	)


func _update_puffs(delta: float) -> void:
	var wind := _profile.wind if _profile != null else Vector3.ZERO
	var drag := 1.0 - exp(-delta / 0.28)
	var alive: Array[Dictionary] = []
	for puff in _puffs:
		puff["age"] += delta
		if puff["age"] >= puff["life"]:
			continue
		# Breath slows into the surrounding air, drifts with the wind and rises a
		# little because it is warmer than the air.
		var vel: Vector3 = puff["vel"]
		vel = vel.lerp(wind * wind_share, drag) + Vector3.UP * 0.12 * delta
		puff["vel"] = vel
		puff["pos"] += vel * delta
		alive.append(puff)
	_puffs = alive


func _build_mesh() -> void:
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_multimesh.mesh = quad
	_multimesh.instance_count = max_puffs
	_multimesh.visible_instance_count = 0
	_material = ShaderMaterial.new()
	_material.shader = PUFF_SHADER
	_material.set_shader_parameter("light_color", light_color)
	_material.set_shader_parameter("shade_color", shade_color)
	_mesh_instance = MultiMeshInstance3D.new()
	_mesh_instance.name = "BreathPuffs"
	_mesh_instance.multimesh = _multimesh
	_mesh_instance.material_override = _material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.top_level = true
	add_child(_mesh_instance, false, Node.INTERNAL_MODE_FRONT)
	_mesh_instance.global_transform = Transform3D.IDENTITY


func _write_mesh() -> void:
	if _multimesh == null:
		return
	var count := mini(_puffs.size(), max_puffs)
	_multimesh.visible_instance_count = count
	for i in count:
		var puff: Dictionary = _puffs[i]
		var t: float = puff["age"] / puff["life"]
		var size: float = lerpf(puff["size0"], puff["size1"], pow(t, 0.35))
		# Breath shows right at the nostril (M: "come out naturally"). Puffs
		# spread fast, so a running hero leaves one cloud, not a string of beads.
		var fade := smoothstep(0.0, 0.04, t) * pow(1.0 - t, 1.6)
		var xform := Transform3D(Basis.from_scale(Vector3.ONE * size), puff["pos"])
		_multimesh.set_instance_transform(i, xform)
		_multimesh.set_instance_color(i, Color(1, 1, 1, puff["alpha"] * fade * visibility))
		_multimesh.set_instance_custom_data(i, Color(puff["spin"], puff["seed"], t, 0.0))
