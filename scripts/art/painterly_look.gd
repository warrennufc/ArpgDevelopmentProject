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
	"hero_key": 1.0,
}
## Hair cards light as one mass round the head (shell normals) rather than as single flat cards;
## shell_center is the head centre of the shared base body at rest, in mesh space; apply() then
## keeps it on the Head bone (see _follow_head). light_neutral takes out most of the warm key's hue
## and the ground bounce is neutral, so dark brown hair doesn't read copper (orange is reserved).
const HAIR_PARAMS := {
	"shell_center": Vector3(0.0, 1.7, 0.0),
	"shell_blend": 0.65,
	"light_neutral": 0.7,
	"ground_fill": Color(0.27, 0.27, 0.29),
	# the shell normals turn away early, and a full edge made a grey cap of the crown
	"hero_edge": 0.02,
	# seen from above the crown faces the hero light square on: more than this and brown hair
	# comes out as pale as the face under it
	"hero_key": 0.2,
}
## Cropped hair ("HairCardsCrop"): the locks are 1 to 3 cm long, so dark roots on every one would
## draw them as rows of shingles.
const CROP_PREFIX := "HairCardsCrop"
const CROP_PARAMS := {
	"root_dark": 0.06,
	"root_length": 0.03,
	"clump_shade": 0.12,
	"shell_blend": 0.8,
	# greying hair has to stay grey under the dusk key: at the long hair's values it went black there
	"value_scale": 0.52,
	"shadow_floor": 0.52,
	# short locks all run the same way over the shell-smoothed normals, so the highlight
	# joined into one warm band across the back of the head (QA, PR 145): keep a faint,
	# broken-up sheen only
	"spec1_strength": 0.003,
	"spec2_strength": 0.012,
	"strand_jitter": 0.5,
}
const HEAD_BONE := "Head"
## The rags' surface also holds the scalp under the hair: whatever of it hangs on the Head bone.
const SCALP_PREFIX := "Kit_castaway"
const SKIN_PARAMS := {
	"shadow_tint": Color(0.4, 0.42, 0.58),
	"shadow_floor": 0.4,
	"terminator_tint": Color(0.78, 0.6, 0.58),
	"terminator_strength": 0.06,
	"band_softness": 0.14,
	"brush_strength": 0.1,
	"saturation": 0.5,
	"value_lift": 1.0,
	"rim_strength": 0.35,
	"ground_fill": Color(0.3, 0.28, 0.28),
	"albedo_lod_bias": 1.0,
	"normal_lod_bias": 1.5,
	"normal_strength": 0.4,
	"normal_fade_texels": 1.5,
	# pale already: a stronger key turns faces and arms to chalk. The colour taken out above
	# comes back in that light, or lit skin is as grey as the shirt
	"hero_key": 0.9,
	"hero_color": 1.8,
}
## Worn cloth (the rags) folds sharply under the arms and at the waist. With the hard bands
## that suit stone and steel, the darkest one cut a toothed, near-black patch out of the armpit
## at the end of the axe swing (#101); this wide it shades off like a fold. A kit with plate on
## the same surface should keep the hard bands, so new cloth outfits are named here one by one.
const CLOTH_PREFIX := "Kit_castaway"
const CLOTH_PARAMS := {"band_softness": 0.2}
## Skin albedo is multiplied by this cool tint: it moves weathered flesh away from salmon
## toward a paler, greyer beige before the warm key light lands on it.
const SKIN_TINT := Color(0.9, 0.97, 0.95)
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
			var sm := restyle(src)
			mi.set_surface_override_material(s, sm)
			if src.resource_name.begins_with(SCALP_PREFIX):
				sm.set_shader_parameter("scalp_bone", head_in_skin(mi))
			elif is_hair(src):
				_follow_head(mi, sm)
			count += 1
	return count


## Which of the skin's bones is the head, as the mesh's vertices count them; -1 without one.
static func head_in_skin(mi: MeshInstance3D) -> int:
	var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if mi.skin == null or skel == null:
		return -1
	# imported scenes name the bone of each bind, a glb read at runtime gives its number
	for bind in mi.skin.get_bind_count():
		if mi.skin.get_bind_name(bind) == HEAD_BONE:
			return bind
		if (
			mi.skin.get_bind_name(bind) == &""
			and (mi.skin.get_bind_bone(bind) == skel.find_bone(HEAD_BONE))
		):
			return bind
	return -1


## Hair shell normals point away from the head centre, and the shader sees vertices already posed.
## So whenever the skeleton moves, hand the material the head centre carried by the Head bone;
## without this a crouching or rolling hero's hair is lit from the wrong side.
static func _follow_head(mi: MeshInstance3D, sm: ShaderMaterial) -> void:
	var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	if skel == null or skel.find_bone(HEAD_BONE) < 0:
		return
	var head := skel.find_bone(HEAD_BONE)
	var rest_center: Vector3 = HAIR_PARAMS["shell_center"]
	var in_head := skel.get_bone_global_rest(head).affine_inverse() * rest_center
	var update := func() -> void:
		sm.set_shader_parameter("shell_center", skel.get_bone_global_pose(head) * in_head)
	skel.skeleton_updated.connect(update)
	update.call()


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
	# drop copies whose source texture is gone, so switching hero doesn't pile up 85 MB images
	for old in _mipped.keys():
		if _mipped[old][0].get_ref() == null:
			_mipped.erase(old)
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
		if src.resource_name.begins_with(CROP_PREFIX):
			for key in CROP_PARAMS:
				sm.set_shader_parameter(key, CROP_PARAMS[key])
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
	# the glb's own strength, unscaled: 2.5 is what keeps the ember orange under Filmic (#71)
	var glow := src.emission_energy_multiplier if src.emission_enabled else 0.0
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
	elif src.resource_name.begins_with(CLOTH_PREFIX):
		for key in CLOTH_PARAMS:
			sm.set_shader_parameter(key, CLOTH_PARAMS[key])
	return sm
