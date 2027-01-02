extends "res://tools/world/levels/coast_light.gd"
## Dusk, lamps and fires of Kilfarrow (World & Levels tool, not shipped), with the
## flame, glow and flicker the coast towns use. Warm light is people: horn lanterns,
## candles, the forge, the pyre. Violet light is the Abbess: her blooms and what
## burns in the abbey. Every lamp stands at something the player can see. Original
## work.

const PYRE_FIRE := preload("res://tools/world/levels/kilfarrow_fire.gd")
const HORN := Color(1.0, 0.57, 0.24)
const THORN := Color(0.52, 0.3, 1.0)

## Kinds of source that light the ground: why, energy, reach, shadow, halo size.
const LAMPS := {
	"lantern": ["horn lantern", 2.3, 8.5, false, 3.4],
	# Small, for the goods under the awning: a street lamp here drowned the hero at the stone.
	"stall_lantern": ["horn lantern on a stall", 1.4, 6.5, false, 2.6],
	# He walks right in front of it: a street lamp's glow there was as bright as he is.
	"gate_lantern": ["lantern under the gate's vault", 0.8, 8.5, false, 3.0],
	"window": ["candlelight through a leaded window", 1.25, 4.6, false, 2.0],
	"hall": ["hearth light through an open door", 2.4, 7.0, true, 2.6],
	"loop": ["watcher's lamp behind a loop", 0.0, 0.0, false, 1.4],
	"candle": ["candles", 0.55, 2.6, false, 0.9],
}

## The open flames lit so far, for the wet street to mirror (dress_kilfarrow._lay_mirror):
## the foot, then width, height, energy and spread.
var flames: Array = []


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# After sundown: violet-grey cloud with a last rose bar in the west. The shade
	# is blue-violet, never black, and warm light has the town to itself.
	sky.sky_top_color = Color(0.15, 0.17, 0.25)
	sky.sky_horizon_color = Color(0.4, 0.37, 0.43)
	env.ambient_light_color = Color(0.45, 0.46, 0.57)
	env.ambient_light_energy = 0.85
	env.tonemap_exposure = 1.08
	env.fog_light_color = Color(0.19, 0.2, 0.28)
	env.fog_density = 0.0012
	env.fog_height = 1.2
	env.fog_height_density = 0.04
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color(0.62, 0.62, 0.74)
	env.adjustment_saturation = 0.98
	env.adjustment_contrast = 1.05
	sun.rotation_degrees = Vector3(-38.0, -62.0, 0.0)
	sun.light_color = Color(0.86, 0.79, 0.84)
	sun.light_energy = 0.85
	sun.light_specular = 0.12
	sun.shadow_opacity = 0.75
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# The coast's wide, soft sun broke up in a grid of dots on every pale step and cap.
	sun.light_angular_distance = 0.35
	sun.shadow_blur = 1.1


func build_fires(builder: Object, holder: Node) -> void:
	b = builder
	_fx = holder
	_lamps = b.zroot.get_node("Lights")
	_disc = _soft_disc()
	_flicker.clear()
	flames.clear()
	var i := 0
	for q in b.dresser.sources:
		_source(String(q[0]), q[1], i)
		i += 1
	_waypoint_ember()
	# Dimmer than on the coast: here the cobbles round the stone are the hero's ground.
	_lamp_at("waypoint", b.zroot.get_node("Props/WaypointStone").position).light_energy = 0.25
	_bake_flicker()
	_sky_fill(Color(0.62, 0.72, 0.9), 0.24)
	CoastContact.new().build(b)


func _source(kind: String, at: Vector3, i: int) -> void:
	var id := "%s_%02d" % [kind, i]
	match kind:
		"pyre":
			PYRE_FIRE.burn(self, id, at)
		"cook_fire":
			_big_fire(id, at, Vector2(1.0, 1.15), 2.8, 9.5, "the refugees' cooking fire")
		"gate_cresset":
			_flame("Flame_" + id, at + Vector3(0, -0.15, 0), Vector2(0.95, 1.25), 1.5, 0.3)
			_glow("Halo_" + id, at + Vector3(0, 0.3, 0), 4.5, FIRE_FAR, 0.2)
			_sparks("Embers_" + id, at + Vector3(0, 0.4, 0), 0.2, 24, EMBER)
			_one_lamp(
				id, "cresset before the gate", at + TO_CAMERA * 0.6 + Vector3(0, 0.7, 0), 1.8, 6.5
			)
		"forge":
			_flame("Flame_" + id, at, Vector2(0.9, 0.75), 1.35, 0.3)
			_glow("Halo_" + id, at + Vector3(0, 0.2, 0), 4.2, FIRE_FAR, 0.2)
			_sparks("Embers_" + id, at + Vector3(0, 0.2, 0), 0.3, 26, EMBER)
			var lamp := _one_lamp(
				id, "the farrier's hearth", at + TO_CAMERA * 1.3 + Vector3(0, 0.7, 0), 3.2, 9.0
			)
			lamp.shadow_enabled = true
		"ashes":
			_smoke("Smoke_" + id, at, 0.9, 12, 1.5, false)
		"smoke":
			_smoke("Smoke_" + id, at, 0.16, 16, 1.2, false)
		"violet_door", "violet_window":
			_glow("Halo_" + id, at, 5.0, THORN, 0.16)
			var lamp := _one_lamp(id, "the abbess's light in the abbey", at, 1.2, 8.0)
			lamp.light_color = THORN
		"bloom":
			_glow("Halo_" + id, at, 2.4, THORN, 0.16)
			var lamp := _one_lamp(id, "briar blooms", at + TO_CAMERA * 0.5, 0.8, 4.5)
			lamp.light_color = THORN
			_flicker[String(lamp.name)] = 0.05
		_:
			_town_lamp(kind, id, at)


func _flame(
	node_name: String, p: Vector3, size: Vector2, energy: float, push: float
) -> ShaderMaterial:
	flames.append([p, Vector4(size.x, size.y, energy, 0.0)])
	return super(node_name, p, size, energy, push)


func _town_lamp(kind: String, id: String, at: Vector3) -> void:
	var how: Array = LAMPS[kind]
	_glow("Halo_" + id, at, how[4], FIRE_FAR, 0.3 if kind != "window" else 0.2)
	if kind.ends_with("lantern"):
		_glow("Heart_" + id, at, 0.8, FIRE, 0.6)
	if float(how[1]) <= 0.0:
		return
	# In front of the glass, on the side the camera sees, or the wall eats the light.
	var off := 0.4 if kind != "window" else 0.8
	var lamp := _one_lamp(id, how[0], at + TO_CAMERA * off, how[1], how[2])
	lamp.light_color = HORN
	lamp.shadow_enabled = how[3]


func _one_lamp(id: String, why: String, at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var lamp := _lamp("Lamp_" + id, why, at)
	_tune(lamp, FIRE_FAR, energy, reach, 1.0)
	return lamp


func _big_fire(
	id: String, at: Vector3, size: Vector2, energy: float, reach: float, why: String
) -> void:
	var f := _flame("Flame_" + id, at + Vector3(0, -0.05, 0), size, 1.4, 0.4)
	f.set_shader_parameter("spread", 0.3)
	flames[-1][1].w = 0.3
	_glow("Halo_" + id, at + Vector3(0, size.y * 0.35, 0), size.x * 4.0, FIRE_FAR, 0.13)
	_sparks("Embers_" + id, at + Vector3(0, 0.6, 0), size.x * 0.3, int(22 * size.x), EMBER)
	_smoke("Smoke_" + id, at + Vector3(0, size.y * 0.8, 0), size.x * 0.22, 14, size.x * 0.5, true)
	var lamp := _one_lamp(id, why, at + Vector3(0, size.y * 0.75 + 0.4, 0), energy, reach)
	lamp.shadow_enabled = true
	lamp.shadow_opacity = 0.8
	lamp.shadow_blur = 2.0
