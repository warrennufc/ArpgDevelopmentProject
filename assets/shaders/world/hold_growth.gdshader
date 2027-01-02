shader_type spatial;
render_mode cull_disabled;
// Emberfall hold growth (World & Levels, Act 2): the snow-laden pines, bare trees and dead
// grass round Dunkeel (dunkeel_pine.gd). Vertex colour is the thing itself, its alpha how
// much snow lies there; the noise below breaks the edge between the two. UV.x picks the
// grain: 0 bark, 1 needles, 2 grass. UV.y runs along it. Original work.

#include "res://assets/shaders/world/hold_common.gdshaderinc"

uniform vec3 snow_color : source_color = vec3(0.74, 0.79, 0.88);

varying vec3 v_own;
varying vec3 v_normal_w;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float high = UV.x > 1.5 ? 0.035 * VERTEX.y : 0.0025 * VERTEX.y;
	float phase = root.x * 0.4 + root.z * 0.3;
	VERTEX.xz += vec2(sin(TIME * 1.1 + phase), cos(TIME * 0.9 + phase)) * high;
	v_own = VERTEX;
	// Both sides take the light of the upper one: a flipped normal turns grass black.
	v_normal_w = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(v_normal_w);
	vec2 p = vec2(v_own.x + v_own.z * 0.6, v_own.y + v_own.z * 0.5);
	float broad = noise(p * 1.7);
	float fine = noise(p * 8.0);
	vec3 col = COLOR.rgb;
	if (UV.x < 0.5) {
		// Plates of bark with dark furrows between them.
		float furrow = noise(vec2((v_own.x - v_own.z) * 13.0, v_own.y * 2.2));
		col *= 0.55 + 0.85 * smoothstep(0.25, 0.7, furrow) * (0.7 + 0.6 * fine);
	} else if (UV.x < 1.5) {
		// Sprays of needles: short strokes, light over dark.
		float spray = noise(vec2(UV.y * 9.0, fine * 2.0 + broad * 4.0));
		col *= 0.55 + 0.9 * spray * (0.6 + 0.8 * broad);
	}
	float cover = smoothstep(0.42, 0.56, COLOR.a + (fine - 0.5) * 0.45 + (broad - 0.5) * 0.3);
	col = mix(col, snow_color * (0.86 + 0.18 * broad), cover);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
