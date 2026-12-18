class_name FxActor
extends Node3D
## Wraps an animated character model (assets/characters/*.glb) for combat
## presentation: plays its keyed actions, exposes sockets (hands, weapon tip,
## chest, head), and takes hits: local hit-stop, white flash, squash and
## knockback. Pure presentation; combat logic never needs this node.

signal animation_done(anim: StringName)

## Socket names -> bones of the base character (Godot humanoid profile).
const BONE_ALIAS := {
	&"hand_l": "LeftHand",
	&"hand_r": "RightHand",
	&"chest": "UpperChest",
	&"head": "Head",
}

## Character model scene. Models face +Z on import, so they are turned to -Z.
@export var model_scene: PackedScene
@export var idle_animation: StringName = &"idle"

var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var weapon: MeshInstance3D
var _flash_material: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _frozen := 0.0
var _speed := 1.0


func _ready() -> void:
	if model_scene != null and model == null:
		set_model(model_scene)


func set_model(scene: PackedScene) -> void:
	if model != null:
		model.queue_free()
	model = scene.instantiate() as Node3D
	model.rotation.y = PI
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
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
		if anim.has_animation(idle_animation):
			anim.get_animation(idle_animation).loop_mode = Animation.LOOP_LINEAR
			anim.play(idle_animation)


func _process(delta: float) -> void:
	if _frozen > 0.0:
		_frozen -= delta
		if _frozen <= 0.0 and anim != null:
			anim.speed_scale = _speed


func play(animation: StringName, blend := 0.06) -> void:
	if anim != null and anim.has_animation(animation):
		anim.play(animation, blend)
		anim.seek(0.0, true)


func has_animation(animation: StringName) -> bool:
	return anim != null and anim.has_animation(animation)


## Animation speed outside hit-stop (Chill slows it, Freeze/Stun stop it).
func set_speed(speed: float) -> void:
	_speed = speed
	if _frozen <= 0.0 and anim != null:
		anim.speed_scale = speed


## Freeze this actor's animation only, so the rest of the world keeps moving.
func hit_stop(seconds: float) -> void:
	if anim == null or seconds <= 0.0:
		return
	_frozen = maxf(_frozen, seconds)
	anim.speed_scale = 0.0


func is_frozen() -> bool:
	return _frozen > 0.0


## 60 ms white flash and a 5% squash along the hit direction.
func flash(color := Color.WHITE, seconds := HitFeel.FLASH_SECONDS) -> void:
	var resting := _flash_material.albedo_color
	_set_overlay(Color(color, 0.85))
	var tween := create_tween()
	tween.tween_property(_flash_material, "albedo_color", resting, seconds).set_delay(seconds * 0.5)
	tween.tween_callback(func() -> void: _set_overlay(resting))
	var squash := Vector3(1.04, 0.95, 1.04)
	model.scale = squash
	tween.parallel().tween_property(model, "scale", Vector3.ONE, 0.12)


## Steady tint on the overlay (Freeze, Wither); alpha 0 clears it.
func tint(color: Color) -> void:
	_set_overlay(color)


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


func face(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if flat.distance_to(global_position) > 0.01:
		look_at(flat, Vector3.UP)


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
		anim.play(idle_animation, 0.15)
