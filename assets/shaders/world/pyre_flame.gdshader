shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A broad fire drawn on one camera-facing sheet (World & Levels, Kilfarrow's pyre): seven
// tongues of their own height and clock grow out of one bed, lean together in the wind,
// lick, tear off at the tips and burn out. Painted in three flat heats with soft borders: a
// yellow-white heart, orange, and a deep orange rim. No textures, no script. Original work.

uniform vec3 heart : source_color = vec3(1.0, 0.84, 0.5);
uniform vec3 body : source_color = vec3(1.0, 0.36, 0.045);
uniform vec3 rim : source_color = vec3(0.8, 0.11, 0.012);
uniform float energy = 1.25;
// Sets this sheet's tongues apart from the next one's.
uniform float own = 0.0;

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
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), at);
}

void fragment() {
	float t = TIME;
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	float sway = (noise(vec2(y * 2.1 - t * 1.5, own)) - 0.5) * 0.75;
	sway += (noise(vec2(x * 3.0 + own, y * 4.0 - t * 2.6)) - 0.5) * 0.34;
	float fire = 0.0;
	for (int i = 0; i < 7; i++) {
		float k = float(i);
		float id = hash(vec2(k, own + 2.0));
		float mid = (k - 3.0) / 3.0 * 0.66 + (id - 0.5) * 0.12;
		// Tallest in the middle, and never two alike.
		float tall = (1.0 - 0.62 * mid * mid) * (0.34 + 0.34 * id + 0.34 * noise(vec2(t * (0.8 + id), k * 7.0 + own)));
		float h = clamp(y / tall, 0.0, 1.0);
		float curl = sin(y * 7.0 - t * 3.0 + id * 6.28) * 0.085 * h;
		float wide = 0.27 * (0.75 + 0.5 * id) * pow(1.0 - h, 0.8) * (0.75 + 0.9 * h * (1.0 - h) * 2.0);
		float here = 1.0 - abs(x + sway * y - curl - mid * (1.0 - 0.3 * y)) / max(wide, 0.001);
		fire = max(fire, here * smoothstep(1.0, 0.9, h)) + 0.25 * max(min(fire, here), 0.0);
	}
	// Rising gaps tear the tongues, more toward their tips.
	float gaps = noise(vec2(x * 5.0 + own, y * 3.0 - t * 2.2)) * 0.6 + noise(vec2(x * 11.0, y * 6.5 - t * 3.9)) * 0.4;
	float heat = fire - gaps * (0.22 + 0.85 * y);
	vec3 col = mix(rim, body, smoothstep(0.08, 0.3, heat));
	col = mix(col, heart, smoothstep(0.34, 0.66, heat - y * 0.4));
	ALBEDO = col * energy;
	ALPHA = smoothstep(0.0, 0.2, heat) * smoothstep(0.0, 0.22, y - 0.2 * noise(vec2(x * 6.0 + own, t))) * 0.96;
}
