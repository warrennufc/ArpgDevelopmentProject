extends "res://tools/world/levels/coast_light.gd"
## Lamps and fires of Dunkeel (World & Levels tool, not shipped), with the flame,
## glow and flicker the coast towns use. The town hoards its oil: light leaks
## through shutter slits, and the only open fire is caged. Every lamp stands at
## something the player can see burning. Original work.

## See dunkeel_crag.gd.
const ROCK_LAYER := 2
const HORN := Color(1.0, 0.6, 0.27)

## Kinds of source that light the ground: why, energy, reach, shadow.
const LAMPS := {
	"door_lamp": ["lantern by a house door", 1.7, 6.0, false],
	"hatch": ["lamplight through the chandler's barred hatch", 1.6, 5.5, false],
	"post": ["lantern on a post", 2.1, 8.0, false],
	"tower_lamp": ["lanterns at the tower door", 2.6, 9.0, true],
	"small_cresset": ["cresset in the gate yard", 2.0, 7.5, false],
	"gate lantern": ["lantern under the gate's gallery", 1.0, 7.0, false],
	"loop": ["watcher's lamp behind a loop", 0.5, 2.6, false],
	"slit": ["lamplight through a shutter slit", 0.5, 2.4, false],
}


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# Last light at the bottom of a crack: navy shade, snow that still glows, and
	# amber that has the dark to itself.
	sky.sky_top_color = Color(0.09, 0.125, 0.21)
	sky.sky_horizon_color = Color(0.24, 0.3, 0.42)
	env.ambient_light_color = Color(0.36, 0.45, 0.64)
	env.ambient_light_energy = 0.72
	env.fog_light_color = Color(0.16, 0.22, 0.34)
	env.fog_density = 0.0016
	env.fog_height = 6.0
	env.fog_height_density = 0.05
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color(0.6, 0.68, 0.82)
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.06
	sun.rotation_degrees = Vector3(-50.0, -18.0, 0.0)
	sun.light_color = Color(0.66, 0.77, 1.0)
	sun.light_energy = 0.5
	sun.shadow_opacity = 0.75
	# Two shadow pictures over the frame instead of four: the camera never moves in or
	# out, so the far ones were drawn for nothing. One alone was too coarse for the bridge
	# rail, whose soft edge broke up into dots; with two and half the blur it is smooth.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.0
	sun.directional_shadow_max_distance = 57.0
	sun.directional_shadow_fade_start = 0.95


func build_fires(builder: Object, holder: Node) -> void:
	b = builder
	_fx = holder
	_lamps = b.zroot.get_node("Lights")
	_disc = _soft_disc()
	_flicker.clear()
	var i := 0
	for q in b.dresser.sources:
		_source(String(q[0]), q[1], i)
		i += 1
	_waypoint_ember()
	# Its lamp stands close to pale granite: less of it, or the pillar burns white.
	var ember := _lamp_at("waypoint", Vector3.ZERO)
	if ember:
		ember.light_energy = 0.75
	_bake_flicker()
	_sky_fill(Color(0.62, 0.72, 0.9), 0.24)
	for n in _lamps.get_children():
		if n is OmniLight3D:
			(n as OmniLight3D).shadow_caster_mask = 0xFFFFFFFF & ~ROCK_LAYER
	CoastContact.new().build(b)


func _source(kind: String, at: Vector3, i: int) -> void:
	var id := "%s_%02d" % [kind.replace(" ", "_"), i]
	match kind:
		"oil_fire":
			_oil_fire(at)
		"forge":
			_forge(at)
		"cresset":
			_flame("Flame_" + id, at + Vector3(0, -0.25, 0), Vector2(1.2, 1.7), 1.5, 0.3)
			_glow("Halo_" + id, at + Vector3(0, 0.3, 0), 6.5, FIRE_FAR, 0.2)
			_sparks("Embers_" + id, at + Vector3(0, 0.4, 0), 0.2, 26, EMBER)
			_smoke("Smoke_" + id, at + Vector3(0, 1.3, 0), 0.2, 20, 1.1, true)
			var lamp := _lamp_at("gate cresset", at)
			lamp.position = at + TO_CAMERA * 0.6 + Vector3(0, 0.8, 0)
			_tune(lamp, FIRE_FAR, 3.0, 12.0, 1.0)
			lamp.shadow_enabled = false
		"smoke":
			_smoke("Smoke_" + id, at, 0.2, 18, 1.4, false)
		"adit lamp", "small_lamp", "door":
			_halo(id, at)
			if kind == "adit lamp":
				var lamp := _lamp_at("adit", at)
				lamp.position = at + TO_CAMERA * 0.9 + Vector3(0.9, 0.1, -0.9)
				_tune(lamp, HORN, 2.6, 9.0, 1.0)
				lamp.shadow_enabled = false
		_:
			var how: Array = LAMPS.get(kind, LAMPS["post"])
			var close: bool = kind in ["slit", "loop"]
			_glow("Halo_" + id, at, 1.8 if close else 3.0, FIRE_FAR, 0.2 if close else 0.32)
			if not close:
				_glow("Heart_" + id, at, 0.7, FIRE, 0.7)
			if kind == "small_cresset":
				_flame("Flame_" + id, at + Vector3(0, -0.15, 0), Vector2(0.7, 0.95), 1.4, 0.3)
				_sparks("Embers_" + id, at, 0.15, 14, EMBER)
			if close:
				return
			var lamp := _lamp("Lamp_" + id, how[0], at + TO_CAMERA * 0.45 + Vector3(0, 0.1, 0))
			_tune(lamp, HORN, how[1], how[2], 1.1)
			lamp.shadow_enabled = how[3]


func _halo(id: String, at: Vector3) -> void:
	_glow("Halo_" + id, at, 2.8, FIRE_FAR, 0.3)
	_glow("Heart_" + id, at, 0.7, FIRE, 0.7)


func _oil_fire(at: Vector3) -> void:
	var f := _flame("Flame_oil_fire", at + Vector3(0, -0.02, 0), Vector2(1.35, 1.75), 1.45, 0.4)
	f.set_shader_parameter("spread", 0.2)
	_glow("Halo_oil_fire", at + Vector3(0, 0.6, 0), 6.0, FIRE_FAR, 0.13)
	_sparks("Embers_oil_fire", at + Vector3(0, 0.7, 0), 0.3, 34, EMBER)
	_smoke("Smoke_oil_fire", at + Vector3(0, 1.6, 0), 0.25, 24, 1.2, true)
	var lamp := _lamp_at("caged oil fire", at)
	lamp.position = at + Vector3(0, 1.55, 0)
	_tune(lamp, FIRE_FAR, 3.6, 14.0, 0.9)
	lamp.shadow_enabled = true
	lamp.shadow_opacity = 0.8
	lamp.shadow_blur = 2.0


func _forge(at: Vector3) -> void:
	_flame("Flame_forge", at + Vector3(0, -0.02, 0), Vector2(0.85, 0.8), 1.4, 0.35)
	_glow("Halo_forge", at + Vector3(0, 0.3, 0), 4.6, FIRE_FAR, 0.18)
	_sparks("Embers_forge", at + Vector3(0, 0.2, 0), 0.3, 26, EMBER)
	var lamp := _lamp_at("forge", at)
	lamp.position = at + TO_CAMERA * 1.3 + Vector3(0, 0.9, 0)
	_tune(lamp, FIRE, 3.0, 9.0, 1.0)
	lamp.shadow_enabled = true
	lamp.shadow_blur = 2.0
