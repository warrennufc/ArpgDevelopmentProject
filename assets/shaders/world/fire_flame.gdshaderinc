// The drawn flame of fire_flame.gdshader, by itself (World & Levels), so that a wet
// street can show the same flame (town_mirror.gdshader). `uv` as on the flame's quad,
// `seed` from the place of its foot. Colour before energy, and how thick it stands.
// Original work.

float flame_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float flame_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(flame_hash(i), flame_hash(i + vec2(1, 0)), f.x), mix(flame_hash(i + vec2(0, 1)), flame_hash(i + vec2(1, 1)), f.x), f.y);
}

float flame_seed(vec2 foot) {
	return fract(dot(foot, vec2(0.137, 0.271))) * 17.0;
}

vec4 flame_at(vec2 uv, float t, float seed, float spread, vec3 core, vec3 middle, vec3 edge) {
	float x = uv.x * 2.0 - 1.0;
	float y = 1.0 - uv.y;
	// The whole flame leans and snakes, more toward its tip.
	x += (flame_noise(vec2(y * 1.6 - t * 1.3, seed)) - 0.5) * 0.9 * y;
	// Three tongues, each rising and falling on its own clock, joined at the root.
	float body = -1.0;
	for (int i = -1; i <= 1; i++) {
		float k = float(i);
		float tall = (0.62 + 0.38 * flame_noise(vec2(k * 5.3 + seed, t * 1.1))) * (1.0 - abs(k) * 0.3);
		float h = y / tall;
		float width = (0.72 - spread * 0.7) * sqrt(clamp(h * 5.0, 0.0, 1.0)) * pow(clamp(1.0 - h, 0.0, 1.0), 0.75);
		body = max(body, 1.0 - abs(x - k * spread * (1.0 + 0.4 * y)) / max(width, 0.001));
	}
	float eat = flame_noise(vec2(x * 3.5 + seed, y * 2.6 - t * 2.4)) * 0.6 + flame_noise(vec2(x * 7.0, y * 5.0 - t * 3.6)) * 0.4;
	float heat = body - eat * (0.25 + 0.9 * y);
	float a = smoothstep(0.0, 0.5, heat);
	vec3 c = mix(edge, middle, smoothstep(0.05, 0.4, heat));
	c = mix(c, core, smoothstep(0.35, 0.8, heat - y * 0.25));
	return vec4(c, a * 0.92 * smoothstep(0.0, 0.06, y));
}
