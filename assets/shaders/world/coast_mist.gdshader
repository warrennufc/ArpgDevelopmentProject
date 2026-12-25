shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// Emberfall sea mist (World & Levels, Act 1 coast): a flat sheet lying low over
// water whose drifting noise reads as banks and torn wisps. It fades out where
// ground or props come close, so it never shows a cut edge. COLOR.r is how thick
// the mist lies, COLOR.g picks the upper, thinner layer. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform vec3 mist_color : source_color = vec3(0.5, 0.545, 0.585);
uniform float thickness = 0.62;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float upper = COLOR.g;
	vec2 wind = vec2(0.42, 0.1) * (1.0 + upper * 0.6);
	vec2 p = v_world.xz - wind * TIME + upper * 37.0;
	// Long banks lying along the shore, their edges curled by a finer swirl.
	vec2 curl = vec2(noise(p * 0.22 + TIME * 0.03), noise(p * 0.22 + 13.0 - TIME * 0.025)) - 0.5;
	vec2 q = vec2(dot(p, vec2(0.8, 0.6)) * 0.17, dot(p, vec2(-0.6, 0.8)) * 0.075) + curl * 0.4;
	float bank = noise(q) * 0.6 + noise(q * 2.3 + 4.0) * 0.28 + noise(q * 5.1 + 8.0) * 0.12;
	bank = smoothstep(0.36 + upper * 0.06, 0.95, bank);
	bank *= 0.55 + 0.9 * noise(p * vec2(0.9, 0.5) + curl * 2.0);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float room = VERTEX.z - v.z / v.w;
	ALBEDO = mist_color;
	ALPHA = bank * COLOR.r * thickness * smoothstep(0.0, 0.85, room);
}
