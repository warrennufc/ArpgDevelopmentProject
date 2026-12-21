class_name PainterlyLook
extends RefCounted
## Puts an imported character or prop into the Emberfall painted look.
##
## Call PainterlyLook.apply(model) once after instancing a glb from the art
## pipeline. Every imported material is swapped for a ShaderMaterial that keeps
## its textures: hair cards (material named "HairCards", alpha cut-out strand
## texture) get hair.gdshader, skin ("Skin*") painterly.gdshader with SKIN_PARAMS,
## eyes ("Eye*") eye.gdshader, everything else painterly.gdshader.
## Non-hair materials that use transparency (alpha scissor, blend, hash) are
## left as imported, because painterly.gdshader is opaque and would fill in
## torn edges and cut-outs. PLACEHOLDER (#70): those cut-out materials (the torn
## rags) keep the stock imported look until painterly.gdshader has an alpha
## scissor variant, so they don't match the painted finish yet.
## Running apply() twice is safe: already restyled surfaces are ShaderMaterials
## and are skipped.

const PAINTERLY := preload("res://assets/shaders/painterly.gdshader")
const HAIR := preload("res://assets/shaders/hair.gdshader")
const EYE := preload("res://assets/shaders/eye.gdshader")
const HAIR_PREFIX := "HairCards"
## Skin gets softer bands, a faint terminator and lowered saturation, so flesh stays a grim,
## cool-leaning tone under warm light (orange is reserved for the ember and fire).
const SKIN_PREFIX := "Skin"
## Eyes get eye.gdshader: lid shadow, grey-blue iris, warm whites and a painted catchlight, so
## they read as wet eyes in a socket close up instead of flat blue slits (QA on #61).
const EYE_PREFIX := "Eye"
## iris_radius matches r_iris in eye_texture() (build_body_mh.py); up_u is where the eye sphere's
## U points up on the castaway export.
## The eye mesh now turns the iris down itself (build_body_mh EYE_TILT, 21 Dec) and its texture
## carries lid shading, so the shader's gaze turn is off and its lid bands are lighter.
const EYE_PARAMS := {
	"iris_radius": 0.17,
	"iris_saturation": 0.6,
	"up_u": 0.75,
	"gaze": 0.0,
	"lid_dark": 0.3,
	"lid_low_dark": 0.12,
}
## Hair cards light as one mass round the head (shell normals) rather than as single flat cards;
## shell_center is the head centre of the shared base body in mesh space.
const HAIR_PARAMS := {
	"shell_center": Vector3(0.0, 1.7, 0.0),
	"shell_blend": 0.65,
}
const SKIN_PARAMS := {
	"shadow_tint": Color(0.4, 0.42, 0.58),
	"shadow_floor": 0.4,
	"terminator_tint": Color(0.78, 0.6, 0.58),
	"terminator_strength": 0.06,
	"band_softness": 0.14,
	"brush_strength": 0.1,
	"saturation": 0.5,
	"value_lift": 1.0,
	"rim_strength": 0.22,
	"ground_fill": Color(0.3, 0.28, 0.28),
	"albedo_lod_bias": 1.0,
	"normal_lod_bias": 1.5,
	"normal_strength": 0.4,
	"normal_fade_texels": 1.5,
}
## Skin albedo is multiplied by this cool tint: it moves weathered flesh away from salmon
## toward a paler, greyer beige before the warm key light lands on it.
const SKIN_TINT := Color(0.9, 0.97, 0.95)
## Painterly emission for an imported multiplier of 1.0 (keeps the ember bright).
## PLACEHOLDER (#71): at 3.0 the ember's orange clips to a near-white yellow blob under
## Filmic tonemapping; the value and the ember's colour still need a tonemap-aware pass.
const EMISSION_SCALE := 3.0
## Textures from a glb read at runtime (GLTFDocument) come without mipmaps, so 4K skin and strand
## textures alias into grain and sparkle at any distance. restyle() builds the missing mip chain
## once per texture; editor-imported textures already have one and are passed through.
static var _mipped := {}


## Returns how many surfaces were restyled.
static func apply(root: Node) -> int:
	var count := 0
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as BaseMaterial3D
			if src == null or not should_restyle(src):
				continue
			mi.set_surface_override_material(s, restyle(src))
			count += 1
	return count


static func is_hair(src: BaseMaterial3D) -> bool:
	return src.resource_name.begins_with(HAIR_PREFIX)


static func is_skin(src: BaseMaterial3D) -> bool:
	return src.resource_name.begins_with(SKIN_PREFIX)


static func is_eye(src: BaseMaterial3D) -> bool:
	return src.resource_name.begins_with(EYE_PREFIX)


## Hair and eyes always; anything else only when it is opaque.
static func should_restyle(src: BaseMaterial3D) -> bool:
	return is_hair(src) or is_eye(src) or src.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED


## The colour the painterly shader multiplies the emission texture by.
## Godot's glTF import sets emission to black whenever there is an emissive
## texture and relies on the ADD operator (black + texture), so a textured
## ADD glow is tinted white; otherwise the colour is used as it is.
static func emission_tint(src: BaseMaterial3D) -> Color:
	if src.emission_texture and src.emission_operator == BaseMaterial3D.EMISSION_OP_ADD:
		return Color.WHITE
	return src.emission


## The texture with a full mip chain (normal maps are renormalised per level).
static func with_mipmaps(tex: Texture2D, normal_map := false) -> Texture2D:
	if tex == null or not tex is ImageTexture:
		return tex
	var key := tex.get_instance_id()
	if _mipped.has(key) and _mipped[key][0].get_ref() == tex:
		return _mipped[key][1]
	var img := tex.get_image()
	if img == null or img.has_mipmaps() or img.is_compressed():
		return tex
	img = img.duplicate()
	img.generate_mipmaps(normal_map)
	var out := ImageTexture.create_from_image(img)
	out.resource_name = tex.resource_name
	_mipped[key] = [weakref(tex), out]
	return out


static func restyle(src: BaseMaterial3D) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.resource_name = src.resource_name
	if is_hair(src):
		sm.shader = HAIR
		sm.set_shader_parameter("albedo_tex", with_mipmaps(src.albedo_texture))
		sm.set_shader_parameter("albedo_color", src.albedo_color)
		sm.set_shader_parameter("alpha_cut", src.alpha_scissor_threshold)
		for key in HAIR_PARAMS:
			sm.set_shader_parameter(key, HAIR_PARAMS[key])
		return sm
	if is_eye(src):
		sm.shader = EYE
		sm.set_shader_parameter("albedo_tex", with_mipmaps(src.albedo_texture))
		sm.set_shader_parameter("albedo_color", src.albedo_color)
		for key in EYE_PARAMS:
			sm.set_shader_parameter(key, EYE_PARAMS[key])
		return sm
	sm.shader = PAINTERLY
	sm.set_shader_parameter("albedo_tex", with_mipmaps(src.albedo_texture))
	sm.set_shader_parameter("albedo_color", src.albedo_color)
	sm.set_shader_parameter("emission_tex", with_mipmaps(src.emission_texture))
	sm.set_shader_parameter("emission_color", emission_tint(src))
	var glow := EMISSION_SCALE * src.emission_energy_multiplier if src.emission_enabled else 0.0
	sm.set_shader_parameter("emission_energy", glow)
	var mr: Texture2D = src.metallic_texture if src.metallic_texture else src.roughness_texture
	sm.set_shader_parameter("mr_tex", with_mipmaps(mr))
	sm.set_shader_parameter("metallic_scale", 1.0 if src.metallic_texture else src.metallic)
	if src.normal_enabled and src.normal_texture:
		sm.set_shader_parameter("normal_tex", with_mipmaps(src.normal_texture, true))
		sm.set_shader_parameter("use_normal", true)
	if is_skin(src):
		sm.set_shader_parameter("albedo_color", src.albedo_color * SKIN_TINT)
		for key in SKIN_PARAMS:
			sm.set_shader_parameter(key, SKIN_PARAMS[key])
	return sm
