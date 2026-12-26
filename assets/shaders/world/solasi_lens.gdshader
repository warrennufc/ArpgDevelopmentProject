shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Emberfall Binding Lens (World & Levels, Act 4): a great disc of old, seedy
// glass that still holds the fallen star's light. UV runs -1..1 across the disc.
// It broke from one wound: long cracks run out to the ring, finer ones fork
// between them, and one shard has fallen out. Cold light only. Original work.

uniform vec3 star_color : source_color = vec3(0.55, 0.72, 1.0);
uniform vec3 glass_color : source_color = vec3(0.1, 0.14, 0.22);
uniform vec2 wound = vec2(0.22, 0.2);
// The missing shard: from this angle, this wide (radians), seen from the wound.
uniform vec2 gap = vec2(-1.7, 0.55);
uniform float energy = 1.0;

varying vec2 v_disc;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

void vertex() {
	v_disc = UV * 2.0 - 1.0;
}

void fragment() {
	vec2 p = v_disc;
	vec2 q = p - wound;
	float r = length(q);
	float a = atan(q.y, q.x) + (noise(p * 7.0) - 0.5) * 0.22 * min(r * 2.0, 1.0);
	float from_gap = mod(a - gap.x + TAU, TAU);
	if (from_gap < gap.y && r > 0.02) {
		discard;
	}
	// Uneven sectors: each long crack keeps its own angle, and its own length.
	float sector = a / TAU * 9.0;
	float line = 9.0;
	float id = 0.0;
	for (int k = -1; k <= 1; k++) {
		float n = floor(sector) + float(k);
		float wrapped = mod(n + 9.0, 9.0);
		float at = n + 0.5 + (hash(vec2(wrapped, 3.0)) - 0.5) * 0.8;
		float d = abs(sector - at) * TAU / 9.0 * r;
		if (d < line) {
			line = d;
			id = hash(vec2(wrapped, 8.0));
		}
	}
	float run = 1.0 - smoothstep(0.7 + id * 0.9, 0.8 + id * 1.1, r);
	float crack = (1.0 - smoothstep(0.003, 0.011, line)) * run;
	// Rings of the blow, broken into arcs.
	float ring = abs(fract(r * 5.2 + (noise(q * 5.0) - 0.5) * 0.7) - 0.5) / 5.2;
	crack += (1.0 - smoothstep(0.0, 0.008, ring)) * step(0.62, noise(vec2(a * 2.2, floor(r * 5.2) * 3.0))) * (1.0 - smoothstep(0.3, 0.8, r));
	float cloud = fbm(p * 2.6 + 4.0);
	float seeds = smoothstep(0.8, 0.95, noise(p * 46.0)) * 0.25;
	float breathe = 0.86 + 0.14 * sin(TIME * 0.8 + r * 4.0);
	float heart = exp(-r * 2.2);
	ALBEDO = glass_color * (0.6 + 0.8 * cloud + seeds);
	ROUGHNESS = 0.5 + 0.4 * cloud;
	SPECULAR = 0.12;
	EMISSION = star_color * energy * breathe * (0.1 + 0.42 * cloud * cloud + 0.6 * heart + seeds * 0.35 + crack * 2.4);
}
