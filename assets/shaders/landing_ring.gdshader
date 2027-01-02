shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, fog_disabled;

// The ground answering a Leap's landing (LandingRing), on one mesh that lies over the
// ground: a front of thrown-up dust that runs out to exactly the reach of the push, and
// cracks that stay a while. UV.x is the distance from the middle in metres, seen from
// above. Pale dust and dark cracks, never red: red rings are an enemy's warning. It takes the
// zone's light, so that the dust does not glow in a dark cave.

uniform vec3 dust : source_color = vec3(0.86, 0.79, 0.66);
uniform vec3 crack : source_color = vec3(0.03, 0.025, 0.02);
// Metres: where the front stops, and how far the cracks go.
uniform float radius = 1.8;
uniform float cracked = 1.3;
// How far out the front is, 0 to 1, and how much of it and of the cracks is left.
uniform float front = 0.0;
uniform float front_left = 1.0;
uniform float cracks_left = 1.0;
// Another pattern for every landing.
uniform float seed = 0.0;

varying vec2 place;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 in_cell = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), in_cell.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), in_cell.x), in_cell.y);
}

// 1 on the lines of a crazed pattern, 0 between them.
float crazed(vec2 p) {
	float nearest = 8.0;
	float second = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = floor(p) + vec2(float(x), float(y));
			float away = distance(p, cell + vec2(hash(cell), hash(cell + 17.0)));
			second = min(second, max(away, nearest));
			nearest = min(nearest, away);
		}
	}
	return 1.0 - smoothstep(0.02, 0.09, second - nearest);
}

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	float out_here = UV.x;
	vec2 way = place / max(out_here, 0.001);
	// Torn into tongues on both sides, and none of it goes past the edge of the push.
	float torn = noise(way * 3.0) * 0.5 + noise(way * 8.0) * 0.3 + noise(way * 21.0) * 0.2;
	float edge = radius * front;
	float tip = edge * (1.0 - 0.3 * noise(way * 5.0 + 3.0) * noise(way * 13.0));
	float width = mix(0.25, 0.8, front) * (0.3 + 1.2 * torn);
	float ring = smoothstep(tip - width, tip - 0.1, out_here) * (1.0 - smoothstep(tip - 0.22, tip, out_here));
	// Lumps of dust, and the last of it goes in shreds.
	float lumps = noise(place * 5.0) * 0.6 + noise(place * 13.0) * 0.4;
	ring *= smoothstep(1.0 - front_left, 1.3 - front_left, lumps + 0.3) * (0.4 + 0.6 * lumps) * 1.3;
	ring *= smoothstep(0.0, 0.15, front_left);
	// Long cracks run further than short ones.
	float reach = cracked * (0.45 + 0.55 * noise(way * 2.6 + 5.0));
	float lines = crazed(place * 2.3 + seed) * (1.0 - smoothstep(reach * 0.55, reach, out_here));
	lines *= cracks_left * step(out_here, edge + 0.01) * 0.8;
	ring = min(ring, 1.0) * 0.85;
	float all = ring + lines * (1.0 - ring);
	ALBEDO = mix(crack, dust, ring / max(all, 0.001));
	EMISSION = dust * 0.06 * ring / max(all, 0.001);
	ROUGHNESS = 1.0;
	// Lit from above, like the ground it lies on.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = all;
}
