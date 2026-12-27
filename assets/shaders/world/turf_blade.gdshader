shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Emberfall turf blades (World & Levels, Act 1 clifftop): winter grass, rushes
// and gorse spines as single triangles. Both sides of a blade take the light the
// way the ground under it does, so a field of them never flickers black, and the
// wind off the sea runs over them in gusts. Vertex alpha is how freely a point
// sways (0 at the root). Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform float sway = 0.16;

varying vec3 v_world;
varying vec3 v_up;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world = at;
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float gust = noise(at.xz * 0.16 - vec2(TIME * 0.9, TIME * 0.22));
	float shiver = sin(TIME * 4.1 + at.x * 2.3 + at.z * 1.7) * 0.25;
	vec3 push = vec3(0.92, -0.12 * gust, -0.38) * (gust * 1.2 - 0.35 + shiver * gust) * sway * COLOR.a;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
}

void fragment() {
	float broad = noise(v_world.xz * 0.23 + 4.0);
	vec3 c = COLOR.rgb * (0.72 + 0.56 * broad);
	c = mix(c, c * vec3(1.28, 1.04, 0.72), smoothstep(0.55, 0.8, noise(v_world.xz * 0.5 + 31.0)) * 0.7);
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_up, 0.0)).xyz);
}
