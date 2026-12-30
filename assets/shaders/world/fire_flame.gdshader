shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall open flame (World & Levels). One camera-facing quad, its origin at
// the fuel, drawn as soft licking tongues: a teardrop eaten by rising noise,
// hot at the heart and thinning to nothing at the edge. No textures, no script.
// Original work.

#include "res://assets/shaders/world/fire_flame.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 0.76, 0.3);
uniform vec3 body_color : source_color = vec3(1.0, 0.36, 0.05);
uniform vec3 edge_color : source_color = vec3(0.75, 0.13, 0.015);
uniform float energy = 1.7;
uniform float speed = 1.5;
// How far the side tongues stand from the middle one: 0 is a single lamp flame,
// 0.35 a spread of driftwood.
uniform float spread : hint_range(0.0, 0.6) = 0.0;
// Metres the quad is drawn nearer the camera (no shift on screen: the camera is
// orthographic), so a pot or a door frame does not slice it.
uniform float push = 0.0;

varying float v_seed;

void vertex() {
	vec4 at = VIEW_MATRIX * MODEL_MATRIX[3];
	v_seed = flame_seed(MODEL_MATRIX[3].xz);
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), at + vec4(0, 0, push, 0));
}

void fragment() {
	vec4 f = flame_at(UV, TIME * speed + v_seed, v_seed, spread, core_color, body_color, edge_color);
	ALBEDO = f.rgb * energy;
	ALPHA = f.a;
}
