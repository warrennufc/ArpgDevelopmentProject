shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall open flame (World & Levels). One camera-facing quad, its origin at
// the fuel, drawn as soft licking tongues: a teardrop eaten by rising noise,
// hot at the heart and thinning to nothing at the edge. No textures, no script.
// Original work.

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
	vec4 at = VIEW_MATRIX * MODEL_MATRIX[3];
	v_seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.271))) * 17.0;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), at + vec4(0, 0, push, 0));
}

void fragment() {
	float t = TIME * speed + v_seed;
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	// The whole flame leans and snakes, more toward its tip.
	x += (noise(vec2(y * 1.6 - t * 1.3, v_seed)) - 0.5) * 0.9 * y;
	// Three tongues, each rising and falling on its own clock, joined at the root.
	float body = -1.0;
	for (int i = -1; i <= 1; i++) {
		float k = float(i);
		float tall = (0.62 + 0.38 * noise(vec2(k * 5.3 + v_seed, t * 1.1))) * (1.0 - abs(k) * 0.3);
		float h = y / tall;
		float width = (0.72 - spread * 0.7) * sqrt(clamp(h * 5.0, 0.0, 1.0)) * pow(clamp(1.0 - h, 0.0, 1.0), 0.75);
		body = max(body, 1.0 - abs(x - k * spread * (1.0 + 0.4 * y)) / max(width, 0.001));
	}
	float eat = noise(vec2(x * 3.5 + v_seed, y * 2.6 - t * 2.4)) * 0.6 + noise(vec2(x * 7.0, y * 5.0 - t * 3.6)) * 0.4;
	float heat = body - eat * (0.25 + 0.9 * y);
	float a = smoothstep(0.0, 0.5, heat);
	vec3 c = mix(edge_color, body_color, smoothstep(0.05, 0.4, heat));
	c = mix(c, core_color, smoothstep(0.35, 0.8, heat - y * 0.25));
	ALBEDO = c * energy;
	ALPHA = a * 0.92 * smoothstep(0.0, 0.06, y);
}
