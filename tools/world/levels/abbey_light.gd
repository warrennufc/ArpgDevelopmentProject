extends "res://tools/world/levels/kilfarrow_light.gd"
## Dusk and lamps of the Thorn Abbey (World & Levels tool, not shipped). Violet is
## the Abbess: her panes, her flowers, the glow in the drowned garth. Warm light is
## what the living left or still keep: prickets, lanterns, the one hearth. Every lamp
## stands at something the player can see; a pane in a wall that opens gets a lamp but
## no halo, because the halo would hang in the air. Original work.

## The engine takes its highlights from an eye that fans out, which the fixed camera does
## not: on wet flags a lamp shone up from bare floor metres away from its flame.
const TRUE_SHINE := 0.0


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# An hour later than in the town, and hers: slate-violet shade, a cold last light.
	sky.sky_top_color = Color(0.12, 0.13, 0.22)
	sky.sky_horizon_color = Color(0.33, 0.29, 0.42)
	env.ambient_light_color = Color(0.45, 0.45, 0.55)
	env.ambient_light_energy = 1.55
	env.fog_light_color = Color(0.17, 0.15, 0.27)
	env.volumetric_fog_albedo = Color(0.62, 0.58, 0.8)
	env.volumetric_fog_density = 0.005
	sun.light_color = Color(0.82, 0.78, 0.88)
	sun.light_energy = 1.9


func _source(kind: String, at: Vector3, i: int) -> void:
	var id := "%s_%02d" % [kind, i]
	match kind:
		"prickets":
			_glow("Halo_" + id, at, 2.2, FIRE_FAR, 0.26)
			var lamp := _one_lamp(id, "candles left on a pricket stand", at, 1.7, 6.5)
			lamp.light_color = HORN
			lamp.light_specular = TRUE_SHINE
		"grave_candles":
			_glow("Halo_" + id, at, 1.5, FIRE_FAR, 0.2)
			var lamp := _one_lamp(
				id, "candles the chandler lights at the graves", at + TO_CAMERA * 0.6, 0.75, 4.5
			)
			lamp.light_color = HORN
		"hearth":
			_flame("Flame_" + id, at, Vector2(1.5, 1.3), 1.4, 0.3)
			_glow("Halo_" + id, at + Vector3(0, 0.5, 0), 5.0, FIRE_FAR, 0.18)
			_sparks("Embers_" + id, at + Vector3(0, 0.3, 0), 0.4, 30, EMBER)
			var from := at + TO_CAMERA * 1.7 + Vector3(0, 0.9, 0)
			var lamp := _one_lamp(id, "the last hearth, kept by the fire-keeper", from, 3.6, 13.0)
			lamp.shadow_enabled = true
			lamp.light_specular = TRUE_SHINE
		"last_ember":
			_glow("Halo_" + id, at, 1.6, EMBER, 0.2)
			_one_lamp(id, "embers of the thrown-down beacon", at + Vector3(0, 0.3, 0), 0.9, 4.0)
		"violet_pane":
			var lamp := _one_lamp(id, "the abbess's light behind the glass", at, 1.5, 6.5)
			lamp.light_color = THORN
		"great_bloom":
			_glow("Halo_" + id, at, 5.0, THORN, 0.2)
			var lamp := _one_lamp(id, "the abbess's great blossoms", at + TO_CAMERA, 2.4, 11.0)
			lamp.light_color = THORN
			_flicker[String(lamp.name)] = 0.05
		"crown":
			# Behind her and up the screen: she and the hero stand dark against it.
			_glow("Halo_" + id, at, 7.0, THORN, 0.16)
			var lamp := _one_lamp(id, "the abbess's crowned bloom", at + TO_CAMERA * 1.2, 3.0, 13.0)
			lamp.light_color = THORN
			_flicker[String(lamp.name)] = 0.05
		_:
			super(kind, at, i)
