shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall house fire (World & Levels, Act 4). One camera-facing quad with its
// origin at the fuel: a broad sheet of flame, torn by rising noise into ragged
// tongues and loose scraps near the top. Meant for timbers and rooms on fire; the
// small teardrop flame of a camp fire is fire_flame.gdshader. Original work.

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
	v_seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.271))) * 37.0;
	MODELVIEW_MATRIX = mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), at + vec4(0, 0, push, 0));
}

void fragment() {
	float t = TIME * speed;
	float y = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	// It leans and snakes, more toward the tips.
	x += (noise(vec2(y * 1.7 - t * 1.2, v_seed)) - 0.5) * 0.8 * y;
	vec2 q = vec2(x * 1.7 * detail + v_seed, y * 1.9 * detail - t * 1.7);
	// Noise that bends itself: licks instead of blobs.
	q.x += (noise(q * 1.6 + vec2(0.0, -t)) - 0.5) * 0.7;
	float n = noise(q) * 0.5 + noise(q * vec2(2.3, 1.7) - vec2(0.0, t * 1.1)) * 0.32 + noise(q * vec2(4.9, 3.1) - vec2(0.0, t * 2.0)) * 0.18;
	float width = mix(0.9, 0.35, y) * smoothstep(-0.08, 0.16, y);
	float side = 1.0 - pow(clamp(abs(x) / max(width, 0.01), 0.0, 1.6), 2.0);
	float heat = side * 0.62 + (n - 0.5) * (0.9 + 1.5 * y) + 0.16 - y * 0.62;
	heat *= smoothstep(1.0, 0.86, y) * (1.0 - smoothstep(0.88, 1.0, abs(UV.x * 2.0 - 1.0)));
	float a = smoothstep(0.0, 0.42, heat);
	vec3 c = mix(edge_color, body_color, smoothstep(0.08, 0.42, heat));
	c = mix(c, core_color, smoothstep(0.5, 0.95, heat + (0.35 - y) * 0.3));
	ALBEDO = c * energy;
	ALPHA = a * 0.86 * smoothstep(0.0, 0.05, y);
}
