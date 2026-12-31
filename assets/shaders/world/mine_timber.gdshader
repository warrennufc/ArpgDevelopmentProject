shader_type spatial;
render_mode cull_disabled;
// Emberfall mine timber (World & Levels, Act 2's Ember Mines): split and sawn oak
// that has stood in the wet for years. The vertex colour is the wood; UV2 is metres
// across and along the grain (zero: no grain, for small things made of tubes). Fine
// grain, long drying splits, a knot here and there, damp in the low places, and the
// pale dust of the haul road on whatever faces up. Original work.

uniform vec3 dust : source_color = vec3(0.6, 0.52, 0.42);
uniform float dusty = 0.32;

varying vec3 v_world;
varying vec3 v_nrm;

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
	v_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 g = UV2;
	float cut = step(0.5, g.x + g.y);
	// The grain bends round a knot.
	vec2 cell = floor(g * vec2(2.2, 0.8));
	vec2 knot = (g - (cell + 0.3 + 0.4 * vec2(hash(cell), hash(cell + 5.0))) / vec2(2.2, 0.8)) * vec2(1.0, 0.45);
	float near_knot = exp(-dot(knot, knot) * 420.0) * step(0.72, hash(cell + 9.0)) * cut;
	g.x += near_knot * 0.05;
	float line = noise(vec2(g.x * 46.0, g.y * 1.5));
	float band = noise(vec2(g.x * 13.0 + 7.0, g.y * 0.55));
	float split = abs(noise(vec2(g.x * 11.0 + 31.0, g.y * 0.42)) - 0.5);
	float crack = (1.0 - smoothstep(0.01, 0.06, split)) * smoothstep(0.5, 0.66, noise(g * vec2(3.0, 0.8) + 60.0));
	vec3 col = COLOR.rgb * vec3(1.1, 1.0, 0.88);
	col *= mix(1.0, 0.62 + 0.42 * line + 0.36 * band, cut);
	col *= 1.0 - 0.5 * crack * cut;
	col = mix(col, col * vec3(0.5, 0.42, 0.36), near_knot);
	// Damp, in broad patches: darker, and it takes a sheen.
	float damp = smoothstep(0.5, 0.75, noise(v_world.xz * 0.7 + v_world.y * 0.9));
	col *= 1.0 - 0.28 * damp;
	float up = smoothstep(0.55, 0.95, normalize(v_nrm).y);
	float lies = up * dusty * smoothstep(0.25, 0.7, noise(v_world.xz * 3.1) * 0.7 + 0.45 * band);
	lies *= smoothstep(0.01, 0.05, COLOR.g);  // a black hole stays black
	col = mix(col, dust * (0.6 + 0.5 * line), lies * (1.0 - crack));
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));  // see cave_rock (#376)
	ROUGHNESS = mix(0.92, 0.55, damp * (1.0 - lies));
	SPECULAR = 0.3;
}
