shader_type spatial;
render_mode cull_disabled;
// Emberfall moor grass (World & Levels). Winter moor-grass and heather tufts as
// thin bent blades with baked vertex colour (dark root, pale tip). The shader
// drifts each patch between straw, rust and olive by world position so a slope
// reads as mixed moor, lights blades like the ground they stand on (soft, no
// sparkle), and rolls slow south-west gusts over them. Original work.

uniform float sway_strength = 0.16;
uniform float gust_scale = 0.09;
uniform float gust_speed = 0.55;
uniform float hue_drift = 0.55;
uniform vec3 rust : source_color = vec3(0.42, 0.24, 0.12);
uniform vec3 olive : source_color = vec3(0.3, 0.3, 0.16);

varying float v_drift;
varying float v_drift2;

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
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Gusts travel to the north-east (+x, -z), the way the trees are flagged.
	vec2 wind = normalize(vec2(1.0, -1.0));
	float gust = noise(world.xz * gust_scale - wind * TIME * gust_speed);
	float flutter = sin(TIME * 2.3 + world.x * 1.7 + world.z * 1.3) * 0.15;
	float bend = (gust * gust + flutter * gust) * sway_strength * VERTEX.y * VERTEX.y * 2.0;
	vec3 push = vec3(wind.x, -0.25, wind.y) * bend;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.35);
	v_drift = noise(root.xz * 0.11 + 4.0);
	v_drift2 = noise(root.xz * 0.23 + 19.0) * 0.6 + hash(root.xz) * 0.4;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float lum = dot(c, vec3(0.35, 0.5, 0.15));
	c = mix(c, rust * lum * 3.2, smoothstep(0.55, 0.8, v_drift) * hue_drift);
	c = mix(c, olive * lum * 3.4, smoothstep(0.45, 0.2, v_drift) * hue_drift * 0.7);
	ALBEDO = c * (0.72 + 0.5 * v_drift2);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
