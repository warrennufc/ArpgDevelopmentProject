shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall fire in a wet street (World & Levels, Act 4): the mirror image of one
// city_flame quad, laid on the ground in front of it. The game camera's angle is
// fixed, so a flame's image always falls the same way: down the screen, 1.41 m of
// ground for each metre of height. city_fire.gd lays the patch over the real ground
// and writes how paved each corner is into COLOR.r and how wet into COLOR.g, as the
// ground itself has them; only standing water and the film of rain on the
// setts show the fire. Original work.

#include "res://assets/shaders/world/city_wet.gdshaderinc"
#include "res://assets/shaders/world/city_flame.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 0.68, 0.24);
uniform vec3 body_color : source_color = vec3(1.0, 0.29, 0.035);
uniform vec3 edge_color : source_color = vec3(0.6, 0.075, 0.008);
uniform float energy = 1.35;
uniform float detail = 1.0;
uniform float speed = 1.0;
uniform float puddle_level = 0.6;
uniform float water_strength = 0.75;
uniform float damp_strength = 0.34;

varying vec3 v_world;
varying float v_seed;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The same seed as the flame that stands here.
	v_seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.271))) * 37.0;
	// Lifted a hand's breadth toward the eye (no shift on screen), clear of the ground.
	VERTEX += (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[2].xyz * 0.1, 0.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 water = standing_water(p, puddle_level, COLOR.r, COLOR.g, fbm(p * 2.6));
	float damp = water.y * damp_strength * (1.0 - water.x);
	float keep = water.x * water_strength + damp;
	if (keep < 0.01) {
		discard;
	}
	// The picture shivers in the water and breaks up on the setts.
	vec2 uv = UV;
	float shake = mix(0.3, 0.07, water.x);
	uv.x += (noise(vec2(p.x * 3.0 + p.y, p.y * 3.0 - p.x + TIME * 0.9)) - 0.5) * shake;
	uv.y += (noise(p * 6.0 + 11.0) - 0.5) * shake;
	vec4 f = flame(clamp(uv, vec2(0.0), vec2(1.0)), TIME * speed, v_seed, detail, core_color, body_color, edge_color);
	ALBEDO = f.rgb * f.a * energy * keep;
}
