extends RefCounted
## Sky, fog, grading, lights and fire effects for the Act 1 coast (World & Levels
## tool, not shipped). Called by dress_coast.gd while build_zone.gd builds the
## zone. Every light has a visible source. Original work.

const CoastWeather := preload("res://tools/world/levels/coast_weather.gd")

var b: Object


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	# Grey hour after the storm: cold blue-grey overcast, steady rain, sea fog
	# closing the view within a few dune ridges (dunes and living-sea packs).
	sky.sky_top_color = Color(0.17, 0.2, 0.24)
	sky.sky_horizon_color = Color(0.44, 0.47, 0.5)
	sky.ground_horizon_color = Color(0.3, 0.32, 0.34)
	sky.ground_bottom_color = Color(0.1, 0.11, 0.12)
	env.ambient_light_color = Color(0.56, 0.56, 0.56)
	env.ambient_light_sky_contribution = 0.4
	env.ambient_light_energy = 0.78
	env.tonemap_exposure = 1.0
	env.fog_light_color = Color(0.47, 0.49, 0.51)
	env.fog_density = 0.0022
	env.fog_height = 1.0
	env.fog_height_density = 0.05
	env.volumetric_fog_density = 0.0055
	env.volumetric_fog_albedo = Color(0.7, 0.74, 0.78)
	env.volumetric_fog_emission = Color(0.03, 0.035, 0.045)
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.14
	sun.rotation_degrees = Vector3(-34.0, -100.0, 0.0)
	sun.light_color = Color(0.86, 0.84, 0.82)
	sun.light_energy = 0.62
	sun.shadow_blur = 2.5


func build_fires(builder: Object, holder: Node) -> void:
	b = builder
	for lm in b.z["landmarks"]:
		var p := w3(lm["pos"][0], lm["pos"][1], b.h_at(lm["pos"][0], lm["pos"][1]))
		if lm["kind"] == "campfire":
			b.call(
				"_particles",
				holder,
				"Flame_%s" % lm["id"],
				p + Vector3(0, 0.35, 0),
				Vector3(0.22, 0.05, 0.22),
				60,
				Color(1.0, 0.45, 0.14),
				7.0,
				0.55,
				Vector3(0, 1.0, 0),
				0.16
			)
			b.call(
				"_particles",
				holder,
				"Embers_%s" % lm["id"],
				p + Vector3(0, 0.5, 0),
				Vector3(0.35, 0.2, 0.35),
				50,
				Color(1.0, 0.5, 0.18),
				6.0,
				2.4,
				Vector3(0.3, 1.3, 0),
				0.035
			)
			CoastWeather.soft(
				b,
				holder,
				"Smoke_%s" % lm["id"],
				p + Vector3(0, 1.6, 0),
				Vector3(0.4, 0.6, 0.4),
				40,
				Color(0.34, 0.33, 0.33, 0.35),
				0.0,
				6.0,
				Vector3(0.6, 0.9, 0.2),
				1.4
			)
		elif lm["kind"] == "round_tower":
			CoastWeather.soft(
				b,
				holder,
				"Smoke_%s" % lm["id"],
				p + Vector3(0, 13.0, 0),
				Vector3(1.2, 0.8, 1.2),
				30,
				Color(0.34, 0.33, 0.33, 0.3),
				0.0,
				7.0,
				Vector3(0.7, 0.8, 0.2),
				2.0
			)
		elif lm["kind"] == "banner_spar":
			b.call(
				"_particles",
				holder,
				"WitchMotes_%s" % lm["id"],
				p + Vector3(0, 3.0, 0),
				Vector3(1.5, 1.5, 1.5),
				24,
				Color(0.45, 0.9, 0.5),
				3.0,
				3.0,
				Vector3(0, 0.3, 0),
				0.05
			)
