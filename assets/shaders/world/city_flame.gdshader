shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall house fire (World & Levels, Act 4). One camera-facing quad with its
// origin at the fuel: a broad sheet of flame, torn by rising noise into ragged
// tongues and loose scraps near the top. Meant for timbers and rooms on fire; the
// small teardrop flame of a camp fire is fire_flame.gdshader. Original work.

#include "res://assets/shaders/world/city_wet.gdshaderinc"
#include "res://assets/shaders/world/city_flame.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 0.68, 0.24);
uniform vec3 body_color : source_color = vec3(1.0, 0.29, 0.035);
uniform vec3 edge_color : source_color = vec3(0.6, 0.075, 0.008);
uniform float energy = 1.35;
// Licks per quad: raise it on a big fire, so its tongues stay the size of a man.
uniform float detail = 1.0;
uniform float speed = 1.0;
// Metres the quad is drawn nearer the camera (no shift on screen: the camera is
// orthographic), so the wood it burns on does not slice it.
uniform float push = 0.6;

varying float v_seed;

void vertex() {
	vec4 at = VIEW_MATRIX * MODEL_MATRIX[3];
	v_seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.271))) * 37.0;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), at + vec4(0, 0, push, 0));
}

void fragment() {
	vec4 f = flame(UV, TIME * speed, v_seed, detail, core_color, body_color, edge_color);
	ALBEDO = f.rgb * energy;
	ALPHA = f.a;
}
