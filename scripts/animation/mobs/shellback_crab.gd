class_name ShellbackCrab
extends ProceduralCreature
## Shellback Crab, Act 1 bruiser: a shore crab under a wreck's hatch cover.
## The body is a skinned model on the bones made here; only these move it.

## Art's model: docs/art/blender/creatures/build_shellback_crab.py.
const MODEL := preload("res://assets/models/creatures/shellback_crab/shellback_crab.glb")
## What the eyes fade to in death.
const EYE_OUT := Color(0.06, 0.065, 0.07)
const EYE := Color(0.713, 1.0, 0.227)

var _carapace: int
var _hatch: int
var _eyes: int
var _arm_bones := PackedInt32Array()
var _fingers := PackedInt32Array()
var _glow: StandardMaterial3D
var _shell_lag := DampedSpring.new()


func _make_bones() -> void:
	super()
	_carapace = _add_bone("Carapace", Transform3D.IDENTITY)
	_hatch = _add_bone("Hatch", Transform3D.IDENTITY)
	_eyes = _add_bone("Eyes", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, -0.46)))
	for side in 2:
		_solve_arm(side, Transform3D.IDENTITY)
		_arm_bones.append(skeleton.get_bone_count())
		var flat := _leg_plane(3)
		for k in 3:
			_add_bone("Arm%d_%d" % [side, k], _bone_place(k, flat))
		_fingers.append(_add_bone("Finger%d" % side, _bone_place(2, flat)))


func _pose_parts(delta: float) -> void:
	var degree := deg_to_rad(1.0)
	skeleton.set_bone_pose(_carapace, trunk)
	# The hatch is only wedged on, so it lags behind every jolt of the body.
	var jolt := Vector3(-follow.push.z, 0.0, -follow.push.x) * 0.25
	var loose := _shell_lag.step(jolt.limit_length(5.0), 4.5, 0.25, maxf(delta, 0.0001))
	var knock := (_keys[MoveTrack.Channel.SHELL_ROT] + loose) * degree
	var seat := about(Vector3(0.0, 0.7, 0.0), Basis.from_euler(knock))
	seat.origin += _keys[MoveTrack.Channel.SHELL_POS]
	skeleton.set_bone_pose(_hatch, trunk * seat)
	var stare := Basis(Vector3.RIGHT, -trunk.basis.get_euler().x * 0.7)
	var eye_rest := skeleton.get_bone_rest(_eyes)
	skeleton.set_bone_pose(_eyes, trunk * eye_rest * Transform3D(stare, Vector3.ZERO))
	if dead:
		# The green goes out of the eyes.
		var gone := clampf(_keys[MoveTrack.Channel.FADE].x, 0.0, 1.0)
		_glow.albedo_color = EYE.lerp(EYE_OUT, gone)
	for side in 2:
		_solve_arm(side, trunk)
		var first := _arm_bones[side]
		var flat := _leg_plane(3)
		for k in 3:
			skeleton.set_bone_pose(first + k, _bone_place(k, flat))
		var grip := _keys[MoveTrack.Channel.GRIP][side] + 0.12
		var hinge := _bone_place(2, flat)
		var inward := Basis(Vector3.RIGHT, -grip * 0.7)
		skeleton.set_bone_pose(_fingers[side], hinge * Transform3D(inward, Vector3.ZERO))


func _solve_arm(side: int, body: Transform3D) -> void:
	var arm := data.arms[side]
	var turn := _keys[MoveTrack.Channel.ARM_L_ROT + side] * deg_to_rad(1.0)
	var pull := _keys[MoveTrack.Channel.ARM_L_POS + side]
	# Claws ride the gait a little, each against the other.
	pull.y += follow.tilt.z * (0.25 if side == 0 else -0.25)
	var back := body.basis * (Basis.from_euler(turn) * arm.tip_axis)
	var tip := body * (arm.foot + pull)
	if built:
		var low := rig.ground_height(frame * tip) - rig.origin.y + 0.07
		tip.y = maxf(tip.y, low)
	LegIK.solve(_joints, 0, arm, body * arm.hip, tip, back, body.basis * arm.bend)


func _revive() -> void:
	_shell_lag.reset()
	_glow.albedo_color = EYE


func _make_body() -> void:
	var parts := CreatureModel.dress(skeleton, MODEL)
	body_mesh = parts[&"Body"]
	# Every crab's eyes go out on their own, so they don't share a material.
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = EYE
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	(parts[&"Glow"] as MeshInstance3D).set_surface_override_material(0, _glow)
