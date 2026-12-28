shader_type spatial;
// Emberfall mine rock (World & Levels, Act 2's Ember Mines): jointed granite that
// people have cut a road through. The blocks themselves are modelled
// (mine_rock.gd); this paints one block's face: speckled grain, slanting pick
// strokes as high as an arm reaches, pale quartz veins that run on from block to
// block, and rusty weeps. COLOR.a is how freshly cut the face is (pick strokes),
// UV.x how far passing hands have rubbed it smooth, UV.y 1 on the empire's squared
// masonry. Original work.

uniform vec3 quartz : source_color = vec3(0.5, 0.45, 0.39);
uniform vec3 rust : source_color = vec3(0.25, 0.13, 0.075);
uniform vec3 damp : source_color = vec3(0.075, 0.078, 0.09);
uniform float weep = 0.6;

varying vec3 v_world;
varying vec3 v_nrm;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = v_world;
	vec3 n = normalize(v_nrm);
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-4, 0.0, 0.0));
	float rough_left = 1.0 - 0.8 * clamp(UV.x, 0.0, 1.0);
	float side = 1.0 - smoothstep(0.6, 0.9, abs(n.y));
	float broad = noise(p * 0.8);
	float fine = noise(p * 6.0);
	float speck = noise(p * 21.0);
	float lit = clamp(dot(COLOR.rgb, vec3(0.333)) * 5.0, 0.0, 1.0);

	vec3 col = COLOR.rgb * (0.68 + 0.34 * broad + 0.3 * fine);
	// Feldspar and mica: light and dark grains, never a flat grey.
	col *= 1.0 + (smoothstep(0.62, 0.8, speck) * 0.4 - (1.0 - smoothstep(0.22, 0.4, speck)) * 0.32) * rough_left;

	// Pick strokes: short grooves, each block face cut at its own slant.
	float turn = 0.75 + 0.5 * floor(noise(p * 0.55 + n * 3.0) * 4.0) / 4.0;
	vec2 q = vec2(dot(p, across), p.y);
	vec2 cut = vec2(q.x * cos(turn) + q.y * sin(turn), -q.x * sin(turn) + q.y * cos(turn));
	float row = floor(cut.x * 1.7);
	float groove = fract(cut.y * 6.5 + hash(vec3(row, 3.0, 1.0)) + 0.35 * (fine - 0.5));
	float struck = smoothstep(0.38, 0.6, noise(vec3(row * 1.7, floor(cut.y * 6.5) * 0.37, 5.0)));
	struck *= COLOR.a * side * rough_left;
	float lip = smoothstep(0.55, 0.9, groove) - smoothstep(0.9, 1.0, groove);
	col *= 1.0 + struck * (0.42 * lip - 0.26 * (1.0 - smoothstep(0.1, 0.5, groove)));

	// Quartz: thin pale veins, two or three to a wall, straight on through the joints.
	vec3 lay = p * vec3(0.31, 0.62, 0.31) + 0.22 * (broad - 0.5) + 0.03 * (fine - 0.5);
	float vein = abs(noise(lay + 40.0) - 0.5);
	float band = (1.0 - smoothstep(0.006, 0.02, vein)) * smoothstep(0.42, 0.62, noise(p * 0.3 + 11.0));
	band *= 1.0 - UV.y;  // squared stone was cut from many places
	col = mix(col, quartz * (0.7 + 0.5 * fine) * lit, band * 0.75);

	// Water finds the joints and brings the iron out with it.
	float run = noise(vec3(p.x * 1.5, p.y * 0.14, p.z * 1.5));
	float wet = smoothstep(0.56, 0.86, run) * side * weep * rough_left;
	float bleed = smoothstep(0.5, 0.8, noise(vec3(p.x * 0.6 + 7.0, p.y * 0.2, p.z * 0.6))) * wet;
	col = mix(col, damp * lit, wet * 0.55);
	col = mix(col, rust * (0.6 + 0.7 * fine) * lit, bleed * 0.6);

	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.42, max(wet, band * 0.6));
	SPECULAR = mix(0.22, 0.45, max(wet, band));
	vec3 bent = n + across * (fine - 0.5) * 0.4 * rough_left + vec3(0.0, (speck - 0.5) * 0.25 + struck * (groove - 0.5) * 0.7, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bent), 0.0)).xyz);
}
