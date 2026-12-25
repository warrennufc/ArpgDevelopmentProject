shader_type spatial;
// Emberfall star-glass (World & Levels, Act 4): dark crystal grown where the star
// fell. Nearly black glass with a cold sky sheen; cold blue-white light runs in a
// few thin veins and pulses slowly along them. Never green (hostile colour) and
// never orange (fire only). Vertex colour red scales the vein strength per piece.
// Original work.

uniform vec3 glass_color : source_color = vec3(0.02, 0.025, 0.04);
uniform vec3 vein_color : source_color = vec3(0.62, 0.76, 1.0);
uniform float vein_energy = 7.0;
uniform float vein_scale = 0.55;
uniform float pulse_speed = 0.35;

varying vec3 v_world;
varying vec3 v_local;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local = VERTEX;
}

void fragment() {
	vec3 p = v_world * vein_scale;
	// Thin ridged veins: where a smooth noise crosses one value.
	float n = noise(p) * 0.65 + noise(p * 2.3 + 5.0) * 0.35;
	float vein = 1.0 - smoothstep(0.004, 0.02, abs(n - 0.5));
	float halo = 1.0 - smoothstep(0.0, 0.09, abs(n - 0.5));
	float sparse = smoothstep(0.4, 0.7, noise(p * 0.4 + 11.0));
	float pulse = 0.6 + 0.4 * sin(TIME * pulse_speed * 6.2831 + v_world.y * 0.35 + n * 6.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Each facet is its own shade of dark glass, with cold light held deep inside.
	float facet = hash(floor(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * 6.0));
	ALBEDO = glass_color * (0.6 + 1.2 * facet);
	METALLIC = 0.0;
	ROUGHNESS = 0.16 + 0.14 * facet;
	SPECULAR = 0.42;
	EMISSION = vein_color * (vein * sparse * pulse * vein_energy * 0.45 + halo * halo * sparse * 0.07 + 0.003 + facet * 0.008) * COLOR.r;
	EMISSION += vein_color * fres * 0.1;
}
