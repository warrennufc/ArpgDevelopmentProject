// Emberfall painterly shading v2 (art direction v1.1, 2026-12-19).
// Goal from M: look like a painted adventure game, not a dark low-detail MMO.
// What carries the painted look:
//  - soft three-step light ramp whose edges are broken by world-space brush strokes,
//  - hue-shifted shading: cool violet shadows, a warm saturated band at the terminator,
//  - hemisphere fill (cool sky from above, warm bounce from the ground) instead of flat ambient,
//  - a painted top light (upper surfaces a touch lighter), a broad soft rim,
//  - stylised metal: dark body, crisp painted highlight, sky sheen on up-facing planes.
// Use it on characters, gear and world props. Original work.
// Two shaders are made of this file: painterly.gdshader for everything, and painterly_under_armour.gdshader
// for the hero's rags while he wears body armour. Only that one throws pixels away (HIDES_UNDER_ARMOUR),
// because a shader that may do so is drawn more slowly.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap; // G roughness, B metal (glTF)
uniform float metallic_scale = 1.0;
uniform sampler2D normal_tex : hint_roughness_normal, filter_linear_mipmap;
uniform bool use_normal = false;
uniform float normal_strength = 0.6;
// Detail control (look pass, 21 Dec): high-frequency texture detail (pores, weave) turns into grain
// once a texel is smaller than a pixel. The normal map fades out between normal_fade_texels and
// twice that many texels per pixel (down to normal_far of its strength), and both textures can be
// sampled a little blurrier (mip bias) for soft painted surfaces such as skin.
uniform float normal_fade_texels = 2.0;
uniform float normal_far = 0.35;
uniform float normal_lod_bias = 0.0;
uniform float albedo_lod_bias = 0.0;
// Emission follows glTF: texture (white when absent) x emissive colour x strength.
// A colour-only glow (ember, rune) therefore still lights up; energy 0 keeps it dark.
uniform sampler2D emission_tex : source_color, hint_default_white;
uniform vec3 emission_color : source_color = vec3(1.0);
uniform float emission_energy = 0.0;
uniform float saturation = 1.25;
uniform float value_lift = 0.82; // gamma on albedo: lifts dark gear into a readable mid range
uniform vec3 shadow_tint : source_color = vec3(0.36, 0.38, 0.72);
uniform float shadow_floor = 0.3;
uniform vec3 terminator_tint : source_color = vec3(0.85, 0.7, 0.62);
uniform float terminator_strength = 0.12;
uniform float band_softness = 0.08;
uniform float brush_scale = 9.0;
uniform float brush_strength = 0.18;
uniform vec3 sky_fill : source_color = vec3(0.42, 0.5, 0.72);
uniform vec3 ground_fill : source_color = vec3(0.36, 0.28, 0.22);
uniform float fill_strength = 0.32;
uniform float top_light = 0.12;
uniform vec3 rim_color : source_color = vec3(0.62, 0.78, 1.0);
uniform float rim_strength = 0.6;
// How much of the surface's own colour the rim takes, close up. It used to be plain near-white with a hard
// inner side, and any surface seen at a slant turned into a white band (a leaning back, a thigh in the Leap).
uniform float rim_tint = 0.7;
// The same from far away, where the rim is a pixel wide and has to part dark cloth from dark ground.
uniform float rim_tint_far = 0.35;

#include "res://assets/shaders/hero_light.gdshaderinc"

// The scalp under the hair is part of the clothes' surface, and from the game camera it shows between
// the locks. So it takes this share of the hero light, which leaves it as much as the hair gets.
// The scalp is what hangs on this bone of the skin (the collar hangs on the neck and chest);
// PainterlyLook sets it, -1 = this surface has no scalp.
uniform int scalp_bone = -1;
uniform float scalp_share = 0.15;
// Worn armour: points of the hero under a piece (docs/art/blender/gear/covers.py) are drawn this
// many metres further in, so skin and rags never come through it. Row 0 is his skin, 1 his rags,
// -1 nothing worn. Under the arms the shirt folds and stretches too far for that: dots with an alpha over
// GONE are not drawn at all.
uniform sampler2D covers : filter_nearest, repeat_disable, hint_default_transparent;
uniform int covers_row = -1;
const float UNDER = 0.02;
const float PRESSED = 0.25;
const float GONE = 0.99;
#ifdef HIDES_UNDER_ARMOUR
varying float v_gone;
#endif
varying float v_scalp;

varying float v_metal;
varying float v_rough;
varying vec3 v_world;
varying float v_brush;
varying float v_far; // 0 close up, 1 where a pixel covers 8 mm or more (the game camera)

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
#ifdef HIDES_UNDER_ARMOUR
	v_gone = 0.0;
#endif
	if (covers_row >= 0) {
		vec2 dot_at = vec2(UV.x, (UV.y + float(covers_row)) * 0.5);
		float covered = textureLod(covers, dot_at, 0.0).a;
		VERTEX -= NORMAL * UNDER * step(PRESSED, covered);
#ifdef HIDES_UNDER_ARMOUR
		v_gone = step(GONE, covered);
#endif
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_scalp = 0.0;
	if (scalp_bone >= 0) {
		vec4 on_head = vec4(equal(ivec4(BONE_INDICES), ivec4(scalp_bone)));
		v_scalp = smoothstep(0.3, 0.6, dot(on_head, BONE_WEIGHTS));
	}
}

void fragment() {
#ifdef HIDES_UNDER_ARMOUR
	if (v_gone > 0.0001) { // every triangle that has a hidden corner, whole: no torn edge
		discard;
	}
#endif
	vec3 c = pow(texture(albedo_tex, UV, albedo_lod_bias).rgb * albedo_color.rgb, vec3(value_lift));
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 mr = texture(mr_tex, UV).rgb;
	v_rough = mr.g;
	v_metal = clamp(mr.b * metallic_scale, 0.0, 1.0);
	c = clamp(mix(vec3(l), c, saturation), 0.0, 1.0);
	// brush strokes: stretched noise, so shading edges look dabbed on rather than computed
	vec3 bp = v_world * brush_scale;
	// the fine stroke octave fades once its strokes get under about 3 pixels (game camera), where it
	// only adds shimmer
	float px = max(length(fwidth(v_world)), 1e-5);
	float fine = smoothstep(1.5, 4.0, 1.0 / (brush_scale * 2.3 * px));
	v_brush = noise(bp * vec3(1.0, 2.6, 1.0)) * 0.65 + (noise(bp * 2.3) - 0.5) * 0.35 * fine
		+ 0.175 - 0.5;
	v_far = smoothstep(0.002, 0.008, length(vec2(dFdx(VERTEX.x), dFdy(VERTEX.x))));
	vec3 glow = texture(emission_tex, UV).rgb * emission_color;
	// a glowing thing makes its own light: warm key and fill on top would bleach the ember's orange
	float glow_mask = min(emission_energy, 1.0) * clamp(max(glow.r, max(glow.g, glow.b)), 0.0, 1.0);
	c *= 1.0 - glow_mask;
	ALBEDO = c * mix(1.0, 0.62, v_metal);
	if (use_normal) {
		vec2 ts = vec2(textureSize(normal_tex, 0));
		float tpp = max(length(dFdx(UV) * ts), length(dFdy(UV) * ts)); // texels per pixel
		float keep = mix(1.0, normal_far, smoothstep(normal_fade_texels, normal_fade_texels * 2.0, tpp));
		NORMAL_MAP = texture(normal_tex, UV, normal_lod_bias).rgb;
		NORMAL_MAP_DEPTH = normal_strength * keep;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = glow * emission_energy;
	// hemisphere fill in world space: cool sky above, warm bounce below
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 fill = mix(ground_fill, sky_fill, wn.y * 0.5 + 0.5);
	EMISSION += ALBEDO * fill * fill_strength * (1.0 + v_brush * 0.5);
	// painted top light: the upper body and up-facing planes read a touch lighter
	EMISSION += ALBEDO * top_light * smoothstep(-0.2, 0.9, wn.y);
	// painted sheen on metal: a cool sky band on up-facing planes, cheap stand-in for reflections
	float sky = smoothstep(0.15, 0.55, wn.y) - smoothstep(0.75, 0.95, wn.y) * 0.5;
	EMISSION += c * v_metal * sky * vec3(0.55, 0.65, 0.85) * 0.5;
	EMISSION += hero_glow(c, NORMAL, VIEW, wn.y, v_brush * brush_strength)
		* mix(1.0, scalp_share, v_scalp);
}

void light() {
	float ndl = dot(NORMAL, LIGHT) + v_brush * brush_strength;
	float s = band_softness;
	// three soft steps: core shadow, half tone, full light
	float band = smoothstep(-0.15 - s, -0.15 + s, ndl) * 0.45
		+ smoothstep(0.2 - s, 0.2 + s, ndl) * 0.35
		+ smoothstep(0.62 - s, 0.62 + s, ndl) * 0.2;
	float lit = band * ATTENUATION;
	vec3 shade = mix(shadow_tint * shadow_floor, vec3(1.0), lit);
	// warm, saturated band where light turns to shadow (painters push colour there)
	float term = smoothstep(-0.35, -0.1, ndl) * (1.0 - smoothstep(-0.05, 0.3, ndl));
	shade += terminator_tint * term * terminator_strength * ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * shade / PI * 1.7;
	vec3 h = normalize(LIGHT + VIEW);
	float spec_pow = mix(80.0, 8.0, v_rough);
	// a soft painted highlight: a crisp threshold on mail's noisy normals breaks into blotches
	float spec = smoothstep(0.35, 0.8, pow(max(dot(NORMAL, h), 0.0), spec_pow)) * ATTENUATION * 0.6;
	SPECULAR_LIGHT += mix(vec3(0.04), ALBEDO * 2.5, v_metal) * spec * LIGHT_COLOR
		* mix(0.2, 1.1, v_metal) * (1.0 - v_rough * 0.7);
	// soft rim on the edge facing the light: full only at the very edge, so a slanted flat gets a faint
	// lift and not a band with hard sides. In a tight fold (an armpit) the smoothed normals point away from
	// the eye: that is no edge, and lit as one it glowed
	float to_eye = dot(NORMAL, VIEW);
	float rim = pow(1.0 - clamp(to_eye, 0.0, 1.0), 2.5) * smoothstep(-0.12, 0.03, to_eye);
	float facing = smoothstep(-0.3, 0.4, ndl);
	vec3 own = min(ALBEDO / mix(1.0, 0.62, v_metal) * 2.0, vec3(1.0)); // metal's own colour, not its dark body
	vec3 rim_light = rim_color * mix(vec3(1.0), own, mix(rim_tint, rim_tint_far, v_far));
	DIFFUSE_LIGHT += rim_light * smoothstep(0.25, mix(1.0, 0.75, v_far), rim) * facing * rim_strength * ATTENUATION * LIGHT_COLOR;
}
