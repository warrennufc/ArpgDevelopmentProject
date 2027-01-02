class_name FxActor
extends Node3D
## Wraps an animated character model (assets/characters/*.glb) for combat
## presentation: plays its keyed actions, exposes sockets (hands, weapon tip,
## chest, head), and takes hits: white flash, squash and knockback (no
## hit-stop: 0 ms on every hit, M 18 Dec). Pure presentation; combat logic never needs this node.

signal animation_done(anim: StringName)

## Socket names -> bones of the base character (Godot humanoid profile).
const BONE_ALIAS := {
	&"hand_l": "LeftHand",
	&"hand_r": "RightHand",
	&"chest": "UpperChest",
	&"head": "Head",
}

## Crossfade lengths (seconds) by animation, so nothing pops from one pose to
## the next: quick into hits so they still read on the contact frame, longer
## back to idle so recoveries settle instead of snapping.
const BLEND := {
	&"hit_light": 0.05,
	&"hit_heavy": 0.06,
	&"death": 0.08,
	&"dodge": 0.06,
	&"attack_basic": 0.1,  # retargeted 2H swings move fast from frame one; 0.08 popped on replay
	&"idle": 0.25,
	&"walk": 0.2,
	&"run": 0.15,
}
const DEFAULT_BLEND := 0.08
## Time to swing round to a new facing.
const TURN_SECONDS := 0.12

## Character model scene. Models face +Z on import, so they are turned to -Z.
@export var model_scene: PackedScene
@export var idle_animation: StringName = &"idle"
## Game look (painterly shader). Off shows the raw imported PBR materials.
@export var painterly := true

var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var weapon: MeshInstance3D
var _flash_material: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _speed := 1.0
## The overlay colour between flashes: a status tint (Freeze, Wither) or clear.
var _status_tint := Color(1, 1, 1, 0)
var _flash: Tween
var _turn: Tween


func _ready() -> void:
	if model_scene != null and model == null:
		set_model(model_scene)


func set_model(scene: PackedScene) -> void:
	if model != null:
		model.queue_free()
	model = scene.instantiate() as Node3D
	model.rotation.y = PI
	add_child(model)
	if painterly:
		Painterly.apply(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null and skeleton.find_bone("SkirtFront1") >= 0:
		# Skirts, robes and capes swing on the art pipeline's cloth chains.
		skeleton.add_child(ClothRig.new())
	_meshes.clear()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		_meshes.append(mesh)
		if mesh.name.begins_with("MainHand"):
			weapon = mesh
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = Color(1, 1, 1, 0)
	if anim != null:
		anim.animation_finished.connect(_on_animation_finished)
		for loop in [idle_animation, &"walk", &"run"]:
			if anim.has_animation(loop):
				anim.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
		if anim.has_animation(idle_animation):
			anim.play(idle_animation)


## Crossfades into animation from whatever pose the actor is in now. A blend
## below zero uses the BLEND table. Replaying the clip that is already running
## restarts it; the crossfade still starts from the pose it was in. speed
## scales this clip only (the actor's status speed still applies on top).
func play(animation: StringName, blend := -1.0, speed := 1.0) -> void:
	if anim == null or not anim.has_animation(animation):
		return
	if blend < 0.0:
		blend = blend_time(animation)
	var replay := anim.is_playing() and anim.current_animation == animation
	anim.play(animation, blend, speed)
	if replay:
		anim.seek(0.0, true)


## From the contact pose the skill's clip goes on at the speed of the recovery.
func carry_on(skill: SkillFx) -> void:
	if anim == null or anim.current_animation != skill.animation:
		return
	anim.play(skill.animation, -1.0, skill.recovery_speed(anim.current_animation_length))


static func blend_time(animation: StringName) -> float:
	return BLEND.get(animation, DEFAULT_BLEND)


func has_animation(animation: StringName) -> bool:
	return anim != null and anim.has_animation(animation)


## Animation speed (Chill slows it, Freeze/Stun stop it).
func set_speed(speed: float) -> void:
	_speed = speed
	if anim != null:
		anim.speed_scale = speed


## 60 ms white flash and a 5% squash along the hit direction.
## Always settles back to the status tint, even when hits land on the same tick.
func flash(color := Color.WHITE, seconds := 0.06) -> void:
	if _flash != null:
		_flash.kill()
	_set_overlay(Color(color, 0.85))
	_flash = create_tween()
	_flash.tween_property(_flash_material, "albedo_color", _status_tint, seconds).set_delay(
		seconds * 0.5
	)
	_flash.tween_callback(func() -> void: _set_overlay(_status_tint))
	var squash := Vector3(1.04, 0.95, 1.04)
	model.scale = squash
	_flash.parallel().tween_property(model, "scale", Vector3.ONE, 0.12)


## Steady tint on the overlay (Freeze, Wither); alpha 0 clears it.
func tint(color: Color) -> void:
	_status_tint = color
	if _flash == null or not _flash.is_running():
		_set_overlay(color)


func overlay_color() -> Color:
	return _flash_material.albedo_color


func _set_overlay(color: Color) -> void:
	_flash_material.albedo_color = color
	var overlay: Material = _flash_material if color.a > 0.0 else null
	for mesh in _meshes:
		mesh.material_overlay = overlay


func knockback(direction: Vector3, meters: float, seconds := 0.18) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	var tween := create_tween()
	(
		tween
		. tween_property(self, "position", position + flat * meters, seconds)
		. set_ease(Tween.EASE_OUT)
		. set_trans(Tween.TRANS_CUBIC)
	)


## Turns to face point over seconds (eased), so the body swings round instead
## of snapping; 0 turns at once.
func face(point: Vector3, seconds := TURN_SECONDS) -> void:
	var offset := Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	if offset.length() <= 0.01:
		return
	var yaw := atan2(-offset.x, -offset.z)
	if _turn != null:
		_turn.kill()
	if seconds <= 0.0:
		rotation.y = yaw
		return
	var goal := rotation.y + wrapf(yaw - rotation.y, -PI, PI)
	_turn = create_tween()
	_turn.tween_property(self, "rotation:y", goal, seconds).set_trans(Tween.TRANS_SINE)


## World position of a named socket: hand_l, hand_r, weapon_tip, chest,
## head, feet. Falls back to sensible heights when a bone is missing.
func socket(socket_name: StringName) -> Vector3:
	match socket_name:
		&"weapon_tip":
			var hand := socket(&"hand_r")
			if weapon != null:
				# Held weapons are built with the head along +Z in rest space.
				var box := weapon.get_aabb()
				var tip := Vector3(box.get_center().x, box.get_center().y, box.end.z)
				var world := weapon.global_transform * tip
				if world.distance_to(hand) < 1.0:
					return world
			# Short or differently framed weapons: a hand's length past the grip.
			return hand + _bone_axis(&"RightHand") * 0.25
		&"feet":
			return global_position
	var bone_name: String = BONE_ALIAS.get(socket_name, String(socket_name))
	if skeleton != null:
		var idx := skeleton.find_bone(bone_name)
		if idx >= 0:
			var pose := skeleton.get_bone_global_pose(idx)
			var reach := 0.09 if bone_name.ends_with("Hand") else 0.0
			return skeleton.global_transform * (pose.origin + pose.basis.y.normalized() * reach)
	return global_position + Vector3(0, 1.2, 0)


func _bone_axis(bone_name: StringName) -> Vector3:
	if skeleton == null or skeleton.find_bone(bone_name) < 0:
		return -global_transform.basis.z
	var pose := skeleton.get_bone_global_pose(skeleton.find_bone(bone_name))
	return (skeleton.global_transform.basis * pose.basis.y).normalized()


func _on_animation_finished(animation: StringName) -> void:
	animation_done.emit(animation)
	if animation != idle_animation and animation != &"death" and has_animation(idle_animation):
		anim.play(idle_animation, blend_time(idle_animation))
