extends "res://tools/world/levels/ballywrack_light.gd"
## Light in the Wrack Mother's lair (World & Levels tool, not shipped). Three
## kinds, each with a source in view: the last warm fires of Ballywrack's stair
## and the monks' skerry, the corpse-lights the drowned fleet burns (the only
## green, and always hostile ground), and grey dusk falling through the torn
## vault. Original work.

const DUSK := Color(0.62, 0.74, 0.95)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# The strand's storm again, paler, as in the lair packs: grey light off the sea
	# all round, so black rock keeps its form and dark mobs stand out against it.
	env.ambient_light_color = Color(0.48, 0.52, 0.57)
	env.ambient_light_energy = 1.0
	env.adjustment_saturation = 1.04
	sun.light_color = Color(0.86, 0.88, 0.9)
	sun.light_energy = 1.0
	# No cliff shades the way here, and a sun this strong grains a wide soft shadow.
	sun.light_angular_distance = 0.4
	sun.shadow_blur = 2.0
	sun.shadow_opacity = 0.7


func build_fires(builder: Object, holder: Node) -> void:
	b = builder
	_fx = holder
	_lamps = b.zroot.get_node("Lights")
	_disc = _soft_disc()
	_flicker.clear()
	_stair_lanterns()
	for lm in b.z["landmarks"]:
		var at := _spot(lm["pos"], 0.0)
		match String(lm["kind"]):
			"cresset":
				_cresset(at)
			"monks_cell":
				var p := at + TO_CAMERA * 3.0 + Vector3(0, 0.75, 0)
				var lamp := _lamp("Rushlight_cell", "rushlight inside the monks' cell", p)
				_tune(lamp, FIRE, 0.9, 5.0, 1.1)
				_glow("Halo_cell", p, 2.2, FIRE_FAR, 0.16)
			"dead_lighthouse":
				_vault_dusk(at)
	for q in b.z["lair"]["witch_lights"]:
		_corpse_light(String(q[0]))
	_waypoint_ember()
	_bake_flicker()
	_sky_fill()
	CoastContact.new().build(b)


func _stair_lanterns() -> void:
	var gate: Node3D = b.zroot.get_node("Props/LM_stair_gate")
	var spots: Array = b.dresser._panes(gate)
	for i in range(spots.size()):
		_hang(spots[i], "stair lantern, %s" % ["left", "right"][i % 2])
	for n in b.zroot.get_node("Props").get_children():
		if String(n.name).ends_with("lantern_post"):
			for s: Vector3 in b.dresser._panes(n):
				_hang(s, "")


func _hang(at: Vector3, why: String) -> void:
	var lamp := (
		_lamp("Lantern_%d_%d" % [int(at.x), int(-at.z)], "lantern on a post", at)
		if why == ""
		else _lamp_at(why, at)
	)
	lamp.position = at + TO_CAMERA * 0.4 + Vector3(0, 0.1, 0)
	_tune(lamp, HORN, 2.0, 7.5, 1.1)
	lamp.shadow_enabled = false
	var id := "%d_%d" % [int(at.x * 10.0), int(-at.z * 10.0)]
	_glow("Halo_lantern_" + id, at, 2.8, FIRE_FAR, 0.3)
	_glow("Heart_lantern_" + id, at, 0.7, FIRE, 0.7)


func _cresset(at: Vector3) -> void:
	var top := at + Vector3(0, 1.5, 0)
	var f := _flame("Flame_cresset", top, Vector2(1.15, 1.7), 1.5, 0.5)
	f.set_shader_parameter("spread", 0.22)
	_glow("Halo_cresset", top + Vector3(0, 0.6, 0), 6.0, FIRE_FAR, 0.13)
	_sparks("Embers_cresset", top + Vector3(0, 0.6, 0), 0.25, 36, EMBER)
	_smoke("Smoke_cresset", top + Vector3(0, 1.4, 0), 0.22, 24, 1.1, true)
	var lamp := _lamp_at("cresset", at)
	lamp.position = top + Vector3(0, 1.0, 0) + TO_CAMERA * 0.3
	_tune(lamp, FIRE_FAR, 3.4, 13.5, 0.9)
	lamp.shadow_enabled = true
	lamp.shadow_opacity = 0.75
	lamp.shadow_blur = 2.0


func _corpse_light(id: String) -> void:
	var node: Node3D = b.zroot.get_node("Props/Corpse_%s" % id)
	for p: Vector3 in b.dresser._panes(node):
		var f := _flame("Flame_" + id, p + Vector3(0, -0.1, 0), Vector2(0.5, 0.8), 1.3, 0.35)
		f.set_shader_parameter("core_color", Color(0.75, 1.0, 0.72))
		f.set_shader_parameter("body_color", Color(0.3, 0.85, 0.42))
		f.set_shader_parameter("edge_color", Color(0.05, 0.32, 0.2))
		f.set_shader_parameter("speed", 0.7)
		_glow("Halo_" + id, p, 3.6, WITCH, 0.3)
		_sparks("Motes_" + id, p - Vector3(0, 1.0, 0), 1.0, 12, WITCH)
		var lamp := _lamp_at("corpse-light", p)
		lamp.position = p + TO_CAMERA * 0.5 - Vector3(0, 0.3, 0)
		_tune(lamp, WITCH, 1.7, 9.0, 1.0)
		lamp.shadow_enabled = false


func _vault_dusk(at: Vector3) -> void:
	## The vault's crown is gone, so the evening falls down the tower's throat onto
	## the black water: one soft cone, and the drips and dust that show it.
	var lamp := _lamp_at("vault", at)
	lamp.position = Vector3(at.x - 1.6, 5.4, at.z - 1.2)
	_tune(lamp, DUSK, 1.1, 9.5, 0.9)
	_flicker.erase(String(lamp.name))
	lamp.shadow_enabled = false
	var shaft := SpotLight3D.new()
	shaft.position = Vector3(at.x - 1.2, 13.0, at.z - 1.8)
	shaft.basis = Basis.looking_at(Vector3(-0.12, -1.0, 0.16).normalized(), Vector3.FORWARD)
	shaft.light_color = DUSK
	shaft.light_energy = 2.4
	shaft.spot_range = 17.0
	shaft.spot_angle = 26.0
	shaft.spot_attenuation = 0.6
	shaft.spot_angle_attenuation = 0.6
	shaft.light_specular = 0.2
	shaft.light_volumetric_fog_energy = 6.0
	shaft.set_meta("why", "dusk falling through the torn vault")
	b.add(_lamps, shaft, "VaultShaft")
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.0, 0.2, 4.0)
	pm.direction = Vector3.DOWN
	pm.spread = 0.0
	pm.initial_velocity_min = 5.0
	pm.initial_velocity_max = 7.0
	pm.gravity = Vector3(0, -4.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color = Color(0.6, 0.7, 0.85, 0.7)
	_puffs("VaultDrips", Vector3(at.x - 1.5, 7.4, at.z - 1.5), pm, 26, 1.0, 0.07, 0.8)
