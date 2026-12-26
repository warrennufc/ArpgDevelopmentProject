shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall fire halo (World & Levels): the soft bloom of a flame, lantern or
// ember in wet sea air. One additive camera-facing quad that breathes slowly.
// Original work.

uniform vec3 color : source_color = vec3(1.0, 0.45, 0.14);
uniform float strength = 0.35;
uniform float flicker = 0.18;
// Metres nearer the camera (no shift on screen: the camera is orthographic), so
// the ground does not cut the halo in half.
uniform float push = 2.0;

varying float v_beat;

void vertex() {
	vec4 at = VIEW_MATRIX * MODEL_MATRIX[3];
	float s = dot(MODEL_MATRIX[3].xz, vec2(0.7, 1.3));
	v_beat = 1.0 + flicker * (sin(TIME * 7.3 + s) * 0.5 + sin(TIME * 12.7 + s * 2.0) * 0.3 + sin(TIME * 2.9 + s) * 0.4);
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), at + vec4(0, 0, push, 0));
}

void fragment() {
	float r = clamp(length(UV - 0.5) * 2.0, 0.0, 1.0);
	float g = pow(1.0 - r, 2.6);
	ALBEDO = color * strength * v_beat * g;
}
