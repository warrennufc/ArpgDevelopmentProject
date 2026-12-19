class_name SkillFxPlayer
extends Node3D
## Plays a SkillFx from start to finish: A (use animation, cast glow, light
## and windup sound), B (swing trail or projectile in flight) and C (impact
## on the enemy, then its lingering status). Every impact layer fires on the
## same frame from one hit event, so sound and visuals never drift apart.

## Emitted on the contact frame with the event that drove every layer.
signal hit_landed(event: Dictionary)
signal skill_finished(skill: SkillFx)

## Sluagh ichor: near-black, never glowing.
const ICHOR := Color(0.03, 0.035, 0.03)

## Camera that takes the directional kick on heavy hits (optional).
@export var camera: Camera3D


func _ready() -> void:
	# Effects spawned under this node are moved by tweens every rendered frame,
	# so physics interpolation would only make them lag a tick behind.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Runs the skill. caster faces the target; target may be null for a dodge.
func perform(
	skill: SkillFx, caster: FxActor, target: FxActor, crit := false, kill := false
) -> void:
	var aim := target.global_position if target != null else caster.global_position
	if skill.delivery == SkillFx.Delivery.DODGE:
		aim = caster.global_position - caster.global_transform.basis.z * skill.dodge_distance
		await _dodge(skill, caster, aim)
		skill_finished.emit(skill)
		return
	caster.face(aim)
	caster.play(skill.animation)
	var color := HitFeel.damage_color(skill.damage_type)
	var cast := _cast(skill, caster, color)
	var nocked := _nock(skill, caster)
	await _wait(skill.contact_time, caster)
	if cast != null:
		cast.queue_free()
	if nocked != null:
		nocked.queue_free()
	SfxBank.play_at(self, skill.release_sound, caster.socket(&"chest"))
	var impact_at := target.global_position
	if skill.delivery == SkillFx.Delivery.PROJECTILE:
		await _fly(skill, caster, target, color)
		impact_at = target.global_position
	else:
		_trail(skill, caster, color)
	_impact(skill, caster, target, impact_at, color, crit, kill)
	var rest := skill.total_time - skill.contact_time
	await get_tree().create_timer(maxf(rest, 0.1) + skill.linger_time * 0.25, false).timeout
	skill_finished.emit(skill)


## Waits game time, counting hit-stop on the caster as frozen time.
func _wait(seconds: float, caster: FxActor) -> void:
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		if not caster.is_frozen():
			left -= get_process_delta_time()


# --------------------------------------------------------------------- A: use
func _cast(skill: SkillFx, caster: FxActor, color: Color) -> Node3D:
	_play_later(skill.windup_sound, caster, skill.cast_socket, skill.windup_sound_at)
	if skill.cast_glow <= 0.0 and skill.cast_light_energy <= 0.0:
		return null
	var holder := _Follower.new()
	holder.actor = caster
	holder.socket_name = skill.cast_socket
	add_child(holder)
	holder.global_position = caster.socket(skill.cast_socket)
	var core := FxFactory.glow(holder, holder.global_position, color, skill.cast_glow)
	core.scale = Vector3.ONE * 0.2
	var tween := core.create_tween()
	tween.tween_property(core, "scale", Vector3.ONE, skill.contact_time).set_ease(Tween.EASE_IN)
	if skill.cast_light_energy > 0.0:
		var omni := FxFactory.light(holder, holder.global_position, color, 0.0, 4.0)
		var t2 := omni.create_tween()
		t2.tween_property(omni, "light_energy", skill.cast_light_energy, skill.contact_time)
	var gather := (
		FxFactory
		. particles(
			holder,
			holder.global_position,
			Color(color, 0.5),
			{
				"one_shot": false,
				"amount": 10,
				"lifetime": 0.35,
				"ring": 0.35,
				"direction": Vector3.UP,
				"speed_min": 0.2,
				"speed_max": 0.6,
				"gravity": Vector3.ZERO,
				"size": 0.05,
			}
		)
	)
	gather.radial_accel_min = -6.0
	gather.radial_accel_max = -4.0
	return holder


## The arrow on the string while the Ranger draws: nock at the draw hand,
## shaft laid along the bow hand, so it travels back with the string.
func _nock(skill: SkillFx, caster: FxActor) -> Node3D:
	if skill.nock_time <= 0.0:
		return null
	var arrow := _NockedArrow.new()
	arrow.actor = caster
	arrow.visible = false
	add_child(arrow)
	_projectile_body(skill, arrow, Vector3.ZERO, Vector3(0, 0, -1))
	for child in arrow.get_children():
		(child as Node3D).position = Vector3(0, 0, -0.375)  # tail at the node: the nock
	get_tree().create_timer(skill.nock_time, false).timeout.connect(
		func() -> void:
			if is_instance_valid(arrow):
				arrow.visible = true
	)
	return arrow


func _play_later(sound: StringName, caster: FxActor, socket_name: StringName, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	SfxBank.play_at(self, sound, caster.socket(socket_name))


# ------------------------------------------------------------------ B: motion
func _trail(skill: SkillFx, caster: FxActor, color: Color) -> void:
	if skill.trail_time <= 0.0:
		return
	var holder := _Follower.new()
	holder.actor = caster
	holder.socket_name = &"weapon_tip"
	add_child(holder)
	var streak := (
		FxFactory
		. particles(
			holder,
			caster.socket(&"weapon_tip"),
			color.lerp(Color(1.0, 0.55, 0.2), 0.5),
			{
				"one_shot": false,
				"amount": 60,
				"lifetime": 0.22,
				"speed_min": 0.0,
				"speed_max": 0.3,
				"gravity": Vector3.ZERO,
				"size": 0.16,
				"scale_min": 0.6,
				"scale_max": 1.0,
			}
		)
	)
	streak.emitting = true
	FxFactory.free_after(holder, skill.trail_time + 0.3)
	var stop := get_tree().create_timer(skill.trail_time, false)
	stop.timeout.connect(func() -> void: streak.emitting = false)


func _fly(skill: SkillFx, caster: FxActor, target: FxActor, color: Color) -> void:
	var from := caster.socket(skill.cast_socket)
	var to := target.socket(&"chest")
	var node := Node3D.new()
	add_child(node)
	node.global_position = from
	var size := 0.55 if skill.projectile_kind == &"fireball" else 0.22
	if skill.projectile_kind == &"knife":
		size = 0.16
	var core_color := (
		color.lightened(0.5) if skill.projectile_kind != &"arrow" else Color(1, 0.95, 0.85)
	)
	FxFactory.glow(node, from, core_color, size)
	if skill.projectile_kind == &"fireball":
		FxFactory.glow(node, from, color, size * 2.2)
	_projectile_body(skill, node, from, to)
	var omni: OmniLight3D = null
	if skill.projectile_light_energy > 0.0:
		omni = FxFactory.light(node, from, color, skill.projectile_light_energy, 4.5)
	var trail_color := color if skill.projectile_kind != &"arrow" else Color(0.9, 0.85, 0.7, 0.6)
	var is_fire := skill.projectile_kind == &"fireball"
	var trail_options := {
		"one_shot": false,
		"amount": 70 if is_fire else 30,
		"lifetime": 0.3,
		"speed_min": 0.1,
		"speed_max": 0.8,
		"gravity": Vector3(0, 1.5, 0) if is_fire else Vector3.ZERO,
		"size": size * 0.8,
		# stretched along the flight so 30 fps steps leave no gaps
		"box": Vector3(0.04, 0.04, skill.projectile_speed / 60.0),
	}
	var trail := FxFactory.particles(self, from, trail_color, trail_options)
	trail.look_at_from_position(from, to, Vector3.UP)
	var loop := SfxBank.play_at(node, skill.travel_sound, from, -6.0)
	var distance := from.distance_to(to)
	var travelled := 0.0
	while travelled < distance:
		await get_tree().process_frame
		travelled += skill.projectile_speed * get_process_delta_time()
		var pos := from.lerp(to, minf(travelled / distance, 1.0))
		node.global_position = pos
		trail.global_position = pos
		if omni != null:
			omni.light_energy = skill.projectile_light_energy * (0.85 + randf() * 0.3)
	trail.emitting = false
	FxFactory.free_after(trail, 0.5)
	if loop != null:
		loop.stop()
	node.queue_free()


func _projectile_body(skill: SkillFx, node: Node3D, from: Vector3, to: Vector3) -> void:
	var knife := skill.projectile_kind == &"knife"
	if not knife and skill.projectile_kind != &"arrow" and skill.projectile_kind != &"blast_arrow":
		return
	var shaft := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.004 if knife else 0.012
	mesh.bottom_radius = 0.02 if knife else 0.012
	mesh.height = 0.25 if knife else 0.75
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.62, 0.65) if knife else Color(0.35, 0.25, 0.15)
	mat.metallic = 1.0 if knife else 0.0
	mesh.material = mat
	shaft.mesh = mesh
	node.add_child(shaft)
	shaft.look_at_from_position(from, to, Vector3.UP)
	shaft.rotate_object_local(Vector3.RIGHT, PI / 2)
	shaft.position = Vector3.ZERO


# ------------------------------------------------------------------ C: impact
func _impact(
	skill: SkillFx,
	caster: FxActor,
	target: FxActor,
	at: Vector3,
	color: Color,
	crit: bool,
	kill: bool,
) -> void:
	var direction := (target.global_position - caster.global_position).normalized()
	var hit_stop := HitFeel.hit_stop_seconds(skill.weight, crit, kill)
	var event := {
		"skill": skill.id,
		"weight": skill.weight,
		"damage_type": skill.damage_type,
		"crit": crit,
		"kill": kill,
		"hit_stop": hit_stop,
		"position": at,
		"direction": direction,
	}
	hit_landed.emit(event)
	# 1 hit-stop: attacker and target only
	caster.hit_stop(hit_stop)
	target.hit_stop(hit_stop)
	# 2 flash and squash
	target.flash()
	# 3 body reaction
	if kill and target.has_animation(&"death"):
		target.play(&"death")
	elif skill.weight == HitFeel.Weight.HEAVY:
		target.play(&"hit_heavy")
	else:
		target.play(&"hit_light")
	target.knockback(
		direction, HitFeel.knockback_meters(skill.weight, crit) * (1.5 if kill else 1.0)
	)
	# 4 particles: element burst plus black ichor (Sluagh), sprayed away from the attacker
	var chest := target.socket(&"chest")
	(
		FxFactory
		. particles(
			self,
			chest,
			color,
			{
				"amount": skill.impact_particles,
				"direction": direction + Vector3.UP * 0.4,
				"spread": 55.0,
				"speed_min": 2.0,
				"speed_max": 6.0,
				"size": 0.14,
			}
		)
	)
	(
		FxFactory
		. particles(
			self,
			chest,
			ICHOR,
			{
				"amount": 10 + skill.impact_particles / 2,
				"direction": direction + Vector3.UP * 0.6,
				"spread": 40.0,
				"speed_min": 1.5,
				"speed_max": 5.0,
				"size": 0.1,
				"additive": false,
				"gravity": Vector3(0, -12, 0),
				"lifetime": 0.6,
			}
		)
	)
	_fade_flash(chest, color)
	FxFactory.flash_light(self, chest, color, skill.impact_light_energy, 0.35, 6.0)
	if skill.splash_radius > 0.0:
		var floor_at := Vector3(at.x, 0.0, at.z)
		FxFactory.ring(self, floor_at, color, skill.splash_radius, 0.35)
		(
			FxFactory
			. particles(
				self,
				floor_at,
				color.darkened(0.3) if skill.damage_type == HitFeel.DamageType.PHYSICAL else color,
				{
					"amount": 30,
					"ring": skill.splash_radius * 0.3,
					"direction": Vector3.UP,
					"spread": 80.0,
					"speed_min": 2.0,
					"speed_max": 4.0,
					"damping": 3.0,
					"size": 0.3,
					"additive": skill.damage_type != HitFeel.DamageType.PHYSICAL,
					"lifetime": 0.6,
				}
			)
		)
	if skill.leaves_decal:
		var mark_color := (
			Color(1, 1, 1)
			if skill.damage_type == HitFeel.DamageType.PHYSICAL
			else Color(0.2, 0.1, 0.05)
		)
		FxFactory.floor_mark(
			self, Vector3(at.x, 0.0, at.z), mark_color, maxf(skill.splash_radius, 1.0), 2.0
		)
	# 5 camera: directional kick on heavy hits only, never zoom
	_kick(direction, HitFeel.kick_pixels(skill.weight, crit))
	# 6 sound on the contact frame
	SfxBank.play_at(self, skill.impact_sound, chest)
	if kill:
		SfxBank.play_at(self, &"ash_death", chest, -3.0)
	FxFactory.damage_number(
		self, chest + Vector3(0, 0.5, 0), skill.display_damage * (2 if crit else 1), crit
	)
	if skill.linger_status != &"" and not kill:
		StatusFx.apply(target, skill.linger_status, skill.linger_time)


func _fade_flash(at: Vector3, color: Color) -> void:
	var core := FxFactory.glow(self, at, color.lightened(0.7), 1.1)
	var tween := core.create_tween()
	tween.tween_property(core, "scale", Vector3.ONE * 1.6, 0.12)
	tween.parallel().tween_property(core, "transparency", 1.0, 0.12)
	tween.tween_callback(core.queue_free)


func _kick(direction: Vector3, px: float) -> void:
	if camera == null or px <= 0.0:
		return
	var viewport_h := float(camera.get_viewport().get_visible_rect().size.y)
	var world_per_px := camera.size / viewport_h
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y
	var offset := Vector2(direction.dot(right), direction.dot(up)).normalized() * px * world_per_px
	var tween := camera.create_tween()
	tween.tween_property(camera, "h_offset", offset.x, 0.03)
	tween.parallel().tween_property(camera, "v_offset", offset.y, 0.03)
	tween.tween_property(camera, "h_offset", 0.0, 0.09)
	tween.parallel().tween_property(camera, "v_offset", 0.0, 0.09)


# ------------------------------------------------------------------- dodges
func _dodge(skill: SkillFx, caster: FxActor, to: Vector3) -> void:
	var from := caster.global_position
	caster.play(skill.animation)
	SfxBank.play_at(self, skill.windup_sound, from)
	await _wait(skill.dodge_start, caster)
	var tween := caster.create_tween()
	match skill.dodge:
		SkillFx.Dodge.LEAP:
			tween.tween_method(
				func(k: float) -> void:
					# Eased take-off and landing; the arc stays a clean parabola.
					var glide := k * k * (3.0 - 2.0 * k)
					caster.global_position = from.lerp(to, glide) + Vector3.UP * sin(k * PI) * 1.2,
				0.0,
				1.0,
				skill.dodge_time
			)
		SkillFx.Dodge.DASH:
			(
				tween
				. tween_property(caster, "global_position", to, skill.dodge_time)
				. set_ease(Tween.EASE_OUT)
				. set_trans(Tween.TRANS_CUBIC)
			)
			_after_images(caster, skill.dodge_time)
		SkillFx.Dodge.BLINK:
			_blink_burst(from + Vector3.UP, skill)
			caster.visible = false
			tween.tween_interval(skill.dodge_time)
			tween.tween_callback(
				func() -> void:
					caster.global_position = to
					caster.visible = true
			)
	await tween.finished
	_land(skill, caster, to)
	await (
		get_tree()
		. create_timer(maxf(skill.total_time - skill.dodge_start - skill.dodge_time, 0.1), false)
		. timeout
	)


func _land(skill: SkillFx, caster: FxActor, at: Vector3) -> void:
	SfxBank.play_at(self, skill.land_sound, at)
	match skill.dodge:
		SkillFx.Dodge.LEAP:
			FxFactory.ring(self, at, Color(0.8, 0.72, 0.6), 2.5, 0.35)
			FxFactory.floor_mark(self, at, Color(1, 1, 1), 1.3, 2.0, 0.5)
			(
				FxFactory
				. particles(
					self,
					at,
					Color(0.55, 0.5, 0.42),
					{
						"amount": 30,
						"ring": 0.5,
						"direction": Vector3.UP,
						"spread": 75.0,
						"speed_min": 2.0,
						"speed_max": 4.0,
						"damping": 4.0,
						"size": 0.4,
						"additive": false,
						"lifetime": 0.8,
					}
				)
			)
			_kick(Vector3.DOWN, 5.0)
		SkillFx.Dodge.BLINK:
			_blink_burst(at + Vector3.UP, skill)
			caster.flash(Color(0.6, 0.8, 1.0), 0.15)


func _blink_burst(at: Vector3, _skill: SkillFx) -> void:
	var cold := Color(0.55, 0.75, 1.0)
	FxFactory.flash_light(self, at, cold, 4.0, 0.25)
	FxFactory.particles(
		self,
		at,
		cold,
		{"amount": 30, "size": 0.08, "speed_min": 1.0, "speed_max": 3.5, "gravity": Vector3.ZERO}
	)
	_fade_flash(at, cold)


func _after_images(caster: FxActor, seconds: float) -> void:
	var steps := 4
	for i in steps:
		await get_tree().create_timer(seconds / steps, false).timeout
		var ghost := FxFactory.glow(
			self, caster.global_position + Vector3.UP * 0.9, Color(0.6, 0.55, 0.45, 0.5), 1.6
		)
		ghost.scale = Vector3(0.6, 1.2, 0.6)
		var tween := ghost.create_tween()
		tween.tween_property(ghost, "transparency", 1.0, 0.25)
		tween.tween_callback(ghost.queue_free)
		FxFactory.particles(
			self,
			caster.global_position,
			Color(0.5, 0.45, 0.38),
			{
				"amount": 6,
				"size": 0.25,
				"additive": false,
				"speed_max": 1.0,
				"gravity": Vector3.ZERO
			}
		)


## Keeps a node on an actor's socket every frame (cast glows, weapon trails).
class _Follower:
	extends Node3D
	var actor: FxActor
	var socket_name: StringName

	func _process(_delta: float) -> void:
		if is_instance_valid(actor):
			global_position = actor.socket(socket_name)


class _NockedArrow:
	extends Node3D
	var actor: FxActor

	func _process(_delta: float) -> void:
		if not is_instance_valid(actor):
			return
		var nock := actor.socket(&"hand_r")
		var grip := actor.socket(&"hand_l")
		if nock.distance_to(grip) > 0.05:
			look_at_from_position(nock, grip, Vector3.UP)
