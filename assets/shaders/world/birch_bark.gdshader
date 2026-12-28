shader_type spatial;
// Emberfall birch bark (World & Levels, Slieve Morne): papery white bark with dark
// dashes across it, black diamond scars, and a rough dark foot. COLOR.r is the bark's
// lightness from the tree builder; limbs thinner than the paper stage come in dark
// and stay so. Original work.

uniform vec3 paper : source_color = vec3(0.72, 0.68, 0.61);
uniform vec3 scar : source_color = vec3(0.1, 0.08, 0.075);

varying vec3 v_at;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float c = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, c, f.z);
}

void vertex() {
	v_at = VERTEX + fract(MODEL_MATRIX[3].xyz * 0.137) * vec3(40.0, 0.0, 40.0);
}

void fragment() {
	float broad = noise(v_at * vec3(2.0, 1.1, 2.0));
	float dash = noise(v_at * vec3(5.0, 15.0, 5.0));
	float mark = smoothstep(0.66, 0.74, dash) * 0.8;
	mark = max(mark, smoothstep(0.76, 0.84, noise(v_at * vec3(6.0, 3.6, 6.0) + 30.0)));
	float foot = 1.0 - smoothstep(0.2, 1.5, v_at.y + (broad - 0.5) * 1.4);
	float white = smoothstep(0.28, 0.6, COLOR.r);
	vec3 c = mix(COLOR.rgb, paper * (0.78 + 0.34 * broad), white);
	c = mix(c, scar, max(mark, foot * 0.6) * white);
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
