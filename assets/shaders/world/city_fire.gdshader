shader_type spatial;
render_mode unshaded, fog_disabled;
// Emberfall burning surfaces (World & Levels, Act 4): the inside of a burning
// house seen through its openings, coals, candle flames. Vertex colour green
// says how hot the piece is (0.3 dull coal, 0.6 open fire). Fire climbs and
// breathes in world space, so no two windows match. Original work.

uniform vec3 deep_color : source_color = vec3(0.42, 0.035, 0.005);
uniform vec3 body_color : source_color = vec3(1.0, 0.24, 0.03);
uniform vec3 core_color : source_color = vec3(1.0, 0.62, 0.2);
uniform float energy = 1.5;

varying vec3 v_world;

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
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(v_world.x + v_world.z * 0.83, v_world.y);
	float t = TIME;
	float tongues = noise(vec2(p.x * 3.1, p.y * 1.5 - t * 1.6)) * 0.6 + noise(vec2(p.x * 6.7 + 5.0, p.y * 3.4 - t * 2.9)) * 0.4;
	float breath = 0.88 + 0.12 * sin(t * 5.1 + p.x * 2.0) * sin(t * 2.3 + p.x);
	float heat = clamp((COLOR.g - 0.28) * 1.5 + tongues * 0.95, 0.0, 1.4) * breath;
	vec3 c = mix(deep_color, body_color, smoothstep(0.2, 0.62, heat));
	c = mix(c, core_color, smoothstep(0.68, 1.12, heat));
	ALBEDO = c * energy * (0.65 + 0.6 * heat);
}
