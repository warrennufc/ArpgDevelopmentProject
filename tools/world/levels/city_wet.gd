extends RefCounted
## Rain standing in the streets of Act 4 (World & Levels tool, not shipped).
##
## Two things make the paving mirror the fires. The ground and any open water get a
## second, additive pass that walks a mirrored ray through the picture (city_mirror
## .gdshader): burning windows, the Binding Lens, lamps, walls, the hero. Flames are
## see-through and so missing from that picture, so each one that stands low by a
## paved street gets its own image laid on the ground in front of it
## (city_flame_mirror.gdshader). Original work.

const MIRROR := preload("res://assets/shaders/world/city_mirror.gdshader")
const FLAME_MIRROR := preload("res://assets/shaders/world/city_flame_mirror.gdshader")
const GRAIN := preload("res://tools/world/levels/grain_table.gd")
## Level directions of the fixed game camera (yaw 45): right on the screen, and out
## of the screen toward the viewer.
const RIGHT := Vector2(0.7071, 0.7071)
const NEARER := Vector2(0.7071, -0.7071)
## Metres of ground one metre of height covers in the mirror: 1 / tan(35.264 deg).
const REACH := 1.4142
## A flame's quad faces the camera, so a metre of it stands for this much height.
const LEAN := 1.2247
## A flame with its foot higher than this burns behind a wall, not by the street.
const LOW := 1.3
const COLS := 4
const ROWS := 8

var d: Object  # the city dresser
var b: Object  # the zone builder
var _level := 0.6


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.get("b")
	var set_level: Variant = _ground_material().get_shader_parameter("puddle_level")
	if set_level != null:
		_level = set_level


func _ground_material() -> ShaderMaterial:
	return load("%s/terrain_material.res" % b.out_dir) as ShaderMaterial


## Hangs the mirror pass on the ground, and on the fosse or leat if there is one.
func lay() -> void:
	var env := (b.zroot.get_node("WorldEnvironment") as WorldEnvironment).environment
	var dusk := env.sky.sky_material as ProceduralSkyMaterial
	var sky := dusk.sky_horizon_color.lerp(dusk.sky_top_color, 0.35)
	var ground := _ground_material()
	ground.next_pass = _pass("street_mirror", sky, 0.0)
	ground.set_shader_parameter("grain", GRAIN.texture(b))  # the cobbles are laid by it
	b.save_res(ground, "terrain_material")
	if not (b.z["pools"] as Array).is_empty():
		var water := load("%s/water_material.res" % b.out_dir) as ShaderMaterial
		water.next_pass = _pass("water_mirror", sky, 1.0)
		b.save_res(water, "water_material")


func _pass(res_name: String, sky: Color, flood: float) -> Material:
	var m := ShaderMaterial.new()
	m.shader = MIRROR
	m.set_shader_parameter("puddle_level", _level)
	m.set_shader_parameter("sky_color", sky)
	m.set_shader_parameter("flood", flood)
	if flood > 0.0:
		m.set_shader_parameter("mirror_strength", 0.4)  # open water has its own sheen
	return b.save_res(m, res_name)


## The image of one flame in the street before it, or nothing where the ground is
## bare or the fire stands too high. `foot` is the flame's own origin.
func flame_image(
	holder: Node, node_name: String, foot: Vector3, size: Vector2, look: ShaderMaterial
) -> void:
	var p := Vector2(foot.x, -foot.z)
	var lift: float = foot.y - float(d.call("ground", p.x, p.y))
	if lift > LOW:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var street := 0.0
	for r in range(ROWS + 1):
		var up := float(r) / ROWS
		for c in range(COLS + 1):
			var across := float(c) / COLS
			var q := p + RIGHT * (across - 0.5) * size.x
			q += NEARER * (lift + up * size.y * LEAN) * REACH
			var paved: float = b.lerp_field(d.get("paved"), q.x, q.y)
			# As rained_on() in city_wet.gdshaderinc.
			paved *= 1.0 - 0.8 * float(d.call("ash_at", q))
			paved *= 1.0 - 0.6 * smoothstep(0.75, 1.0, float(d.call("trodden_at", q)))
			street = maxf(street, paved)
			var rain: float = d.call("rain_at", q)
			st.set_color(Color(clampf(paved, 0.0, 1.0), rain, 0))
			st.set_uv(Vector2(across, 1.0 - up))
			st.add_vertex(Vector3(q.x, float(d.call("ground", q.x, q.y)) + 0.02, -q.y) - foot)
	if street < 0.5:
		return
	for r in range(ROWS):
		for c in range(COLS):
			var i := r * (COLS + 1) + c
			for k in [0, 1, COLS + 1, 1, COLS + 2, COLS + 1]:
				st.add_index(i + k)
	var m := ShaderMaterial.new()
	m.shader = FLAME_MIRROR
	for key in ["energy", "detail", "speed"]:
		m.set_shader_parameter(key, look.get_shader_parameter(key))
	m.set_shader_parameter("puddle_level", _level)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = foot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add(holder, mi, node_name.replace("Flame_", "Mirror_"))
