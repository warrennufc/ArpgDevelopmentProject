shader_type spatial;
render_mode cull_disabled;
// Emberfall black bog water (World & Levels). Peat-stained, nearly opaque, glassy:
// it mirrors the dusk sky and fires through screen-space reflections, with slow
// wind ripples and a faint brown tint at the shallow rim. Original work.

uniform vec3 deep_color : source_color = vec3(0.02, 0.025, 0.03);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.08, 0.05);
uniform float ripple_scale = 0.9;
uniform float ripple_speed = 0.05;
uniform float ripple_strength = 0.18;
// The game camera looks down at 35 degrees, so little sky is on screen for real
// reflections: a dusk-sky sheen stands in where screen-space reflection has nothing.
uniform vec3 sky_sheen : source_color = vec3(0.3, 0.3, 0.34);
uniform float sheen_strength = 0.18;
// Raise it where a strong lamp or daylight shaft would glint white on the ripples.
uniform float water_roughness : hint_range(0.0, 1.0) = 0.04;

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
	vec2 p = v_world.xz * ripple_scale;
	float t = TIME * ripple_speed;
	float a = noise(p + vec2(t, t * 0.6));
	float b = noise(p * 1.9 - vec2(t * 0.8, t * 1.3));
	vec2 n = vec2(a - 0.5, b - 0.5) * ripple_strength;
	// COLOR.r carries the rim mask from the generator (1 at the shore).
	ALBEDO = mix(deep_color, shallow_color, COLOR.r * 0.6);
	float glint = smoothstep(0.62, 0.9, noise(p * 0.35 + vec2(t * 0.3, 0.0)));
	EMISSION = sky_sheen * sheen_strength * (0.35 + 0.65 * glint) * (1.0 - COLOR.r * 0.5);
	METALLIC = 0.0;
	ROUGHNESS = water_roughness;
	SPECULAR = 0.65;
	NORMAL_MAP = normalize(vec3(0.5 + n.x, 0.5 + n.y, 1.0));
}
