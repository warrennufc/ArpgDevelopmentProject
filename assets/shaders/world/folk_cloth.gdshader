shader_type spatial;
render_mode cull_disabled;
// Emberfall townsfolk (World & Levels, Act 1): one still figure in wet wool, linen and
// leather, coloured by vertex. The wind off the sea moves only what hangs loose. Vertex
// alpha says how high that hangs: a mantle is held at 2 * (1 - alpha) metres and flies
// more toward its hem; at alpha 1 nothing moves. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

/// Furthest a hem flies in a gust, in metres.
uniform float flight = 0.15;
/// Snow lying on shoulders, hoods and laps, 0 to 1. Off where it only rains.
uniform float snow = 0.0;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
	float held = 2.0 * (1.0 - COLOR.a);
	float loose = held > 0.02 ? 1.0 - smoothstep(0.02, held, VERTEX.y) : 0.0;
	vec3 stand = MODEL_MATRIX[3].xyz;
	float gust = noise(stand.xz * 0.16 - vec2(TIME * 0.9, TIME * 0.22));
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// A slow billow with a quick flap running down it.
	float flap = sin(TIME * 5.2 + at.x * 5.0 + at.z * 4.0 + VERTEX.y * 7.0) * 0.3;
	vec3 push = vec3(0.92, 0.1, -0.38) * (gust * 1.1 - 0.2 + flap * (0.3 + gust));
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push * flight * loose * loose, 0.0)).xyz;
}

void fragment() {
	// Uneven dye and rain soaked in at the shoulders; no pattern finer than a pixel.
	float patchy = noise(v_obj.xy * 9.0 + v_obj.z * 7.0) * 0.6 + noise(v_obj.zy * 21.0) * 0.4;
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float soak = smoothstep(0.2, 0.9, up.y);
	ALBEDO = COLOR.rgb * (0.78 + 0.44 * patchy) * (1.0 - 0.16 * soak);
	float lies = snow * smoothstep(0.62, 0.88, up.y + patchy * 0.25 - 0.12);
	ALBEDO = mix(ALBEDO, vec3(0.5, 0.54, 0.6), lies);
	ROUGHNESS = mix(0.95, 0.68, soak);
	SPECULAR = 0.25;
}
