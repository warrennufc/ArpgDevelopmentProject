shader_type spatial;
render_mode cull_disabled;
// Emberfall oakwood solids (World & Levels): bark, dead wood and mossed stone in
// one shader. The mesh gives COLOR.r = moss, COLOR.g = shade, COLOR.b = how much
// of a twig this is (0 trunk, 1 twig), COLOR.a = the branch's own random number,
// and UV in metres (round the trunk, along it) for the bark's furrows.
//
// Cutaway: as in leaf_card.gdshader, only wood above INSTANCE_CUSTOM.x (the
// height at which this tree would start to cover walkable ground) can go, twigs
// whole and trunks along a ragged edge. INSTANCE_CUSTOM.y: how deep in the wood it
// stands (wood_haze.gdshaderinc). Original work.

#include "res://assets/shaders/world/cutaway.gdshaderinc"
#include "res://assets/shaders/world/wood_haze.gdshaderinc"

uniform vec3 dark_color : source_color = vec3(0.13, 0.112, 0.1);
uniform vec3 light_color : source_color = vec3(0.4, 0.36, 0.32);
uniform vec3 moss_dark : source_color = vec3(0.085, 0.11, 0.05);
uniform vec3 moss_light : source_color = vec3(0.3, 0.335, 0.15);
// Furrows per metre round and along; equal numbers read as stone.
uniform vec2 grain = vec2(16.0, 2.2);
uniform float moss_on_top = 0.5;
uniform float roughness = 0.92;
uniform bool cut_wood = false;
uniform vec2 fight_radius = vec2(9.5, 6.2);

varying vec3 v_world;
varying float v_over;
varying float v_tall;
varying vec3 v_up;
varying float v_deep;
varying float v_rise;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_deep = INSTANCE_CUSTOM.y;
	v_rise = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	// UV2.x: a limb answers for its own highest point, so it goes or stays whole.
	float tall = (UV2.x > 0.0 ? UV2.x : VERTEX.y) * length(MODEL_MATRIX[1].xyz);
	// No height given (0) means nothing behind this tree needs clearing.
	v_over = cut_wood && INSTANCE_CUSTOM.x > 0.0 ? smoothstep(-0.2, 0.6, tall - INSTANCE_CUSTOM.x) : 0.0;
	v_tall = cut_wood && INSTANCE_CUSTOM.x > 0.0 ? smoothstep(0.8, 1.5, tall) : 0.0;
}

void fragment() {
	float ragged = noise(UV * vec2(9.0, 5.0));
	if (!IN_SHADOW_PASS && max(v_over, v_tall) > 0.0) {
		float cut = v_over * cutaway_amount(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX);
		// Right round the hero everything tall on the camera side goes, even what
		// only covers bank, so the fight itself is always seen clean.
		cut = max(cut, v_tall * cutaway_shaped(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX, fight_radius));
		if (cut > mix(0.25 + 0.7 * ragged, COLOR.a * 0.98 + 0.01, step(0.001, UV2.x))) {
			discard;
		}
	}
	vec2 g = UV * grain;
	float furrow = noise(g + vec2(noise(UV * 3.0) * 1.6, 0.0)) * 0.65 + noise(g * 2.3 + 7.0) * 0.35;
	vec3 col = mix(dark_color, light_color, smoothstep(0.2, 0.8, furrow));
	float up = clamp(v_up.y * 0.5 + 0.5, 0.0, 1.0);
	float patch_n = noise(v_world.xz * 1.7 + v_world.y * 1.3) * 0.6 + noise(UV * 7.0) * 0.4;
	float moss = smoothstep(0.42, 0.62, COLOR.r * 0.75 + moss_on_top * up * COLOR.r + (patch_n - 0.5) * 0.7);
	float fuzz = noise(UV * 38.0 + v_world.y);
	col = mix(col, mix(moss_dark, moss_light, fuzz * 0.55 + up * 0.45), moss);
	ALBEDO = col * COLOR.g;
	if (!FRONT_FACING) {
		// Looking into a cut trunk: broken heartwood, not a black hole.
		ALBEDO = mix(vec3(0.03, 0.026, 0.022), vec3(0.1, 0.082, 0.062), furrow);
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	if (v_deep > 0.0) {
		float haze = wood_haze(v_world, v_rise, v_deep, TIME);
		ALBEDO *= (1.0 - haze);
		EMISSION = haze_color * haze;
	}
	ROUGHNESS = mix(roughness, 1.0, moss);
	SPECULAR = 0.25;
	NORMAL_MAP = vec3(0.5 + (furrow - 0.5) * 0.5 * (1.0 - moss * 0.6), 0.5 + (fuzz - 0.5) * 0.4 * moss, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
}
