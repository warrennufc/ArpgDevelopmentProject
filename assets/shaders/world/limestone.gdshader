shader_type spatial;
render_mode cull_disabled;
// Emberfall cave limestone (World & Levels, Act 2's Barrowdeep). The beds, joints and
// flowstone are modelled (barrow_rock.gd); this paints the skin of the rock: pitted
// grain, fine cracks, thin seams of darker stone along the bedding, black weeps under
// the joints, and on flowstone (COLOR.a) a wet, banded, waxy surface. UV.x is how far
// passing hands have rubbed a wall smooth and pale. Original work.

uniform vec3 damp : source_color = vec3(0.13, 0.135, 0.15);
uniform vec3 buff : source_color = vec3(0.5, 0.4, 0.27);
uniform float weep = 0.7;
// Random numbers, 256 x 256 (tools/world/levels/grain_table.gd): g is r shifted by
// GRAIN_STEP, so one read gives two layers.
uniform sampler2D grain : filter_linear, repeat_enable, hint_default_white;

const float GRAIN_SIZE = 256.0;
const vec2 GRAIN_STEP = vec2(37.0, 17.0);

varying vec3 v_world;
varying vec3 v_nrm;

// Read from the table, not worked out from eight hashes a time: this shader asks for it
// fourteen times a pixel and covers most of the screen underground.
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 two = textureLod(grain, (i.xy + GRAIN_STEP * i.z + f.xy + 0.5) / GRAIN_SIZE, 0.0).rg;
	return mix(two.x, two.y, f.z);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = v_world;
	vec3 n = normalize(v_nrm);
	float flow = clamp(COLOR.a, 0.0, 1.0);
	float rock = (1.0 - 0.8 * clamp(UV.x, 0.0, 1.0));
	float bare = rock * (1.0 - flow);
	float side = 1.0 - smoothstep(0.55, 0.9, abs(n.y));
	float lit = clamp(dot(COLOR.rgb, vec3(0.333)) * 5.0, 0.0, 1.0);

	float broad = noise(p * 0.7);
	float mid = noise(p * vec3(2.6, 3.4, 2.6));
	float fine = noise(p * 8.0);
	float speck = noise(p * 23.0);

	vec3 col = COLOR.rgb * (0.74 + 0.3 * broad + 0.22 * mid);
	col *= 1.0 + (0.22 * (fine - 0.5) + 0.26 * (speck - 0.5)) * mix(0.45, 1.0, bare);
	// Pits where softer stone has gone.
	float pit = smoothstep(0.7, 0.9, noise(p * 15.0 + 7.0)) * bare * side;
	col *= 1.0 - 0.22 * pit;
	// Seams along the bedding: thin, broken, darker.
	float lie = p.y + 0.02 * p.x + 0.05 * (mid - 0.5);
	float seam = 1.0 - smoothstep(0.02, 0.09, abs(fract(lie * 3.1) - 0.5));
	seam *= smoothstep(0.5, 0.68, noise(vec3(p.x * 0.6, floor(lie * 3.1) * 3.7, p.z * 0.6))) * bare * side;
	col *= 1.0 - 0.3 * seam;
	// Hair cracks that wander.
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(noise(p * vec3(1.5, 1.1, 1.5) + 0.25 * mid + 20.0) - 0.5));
	crack *= smoothstep(0.5, 0.66, broad) * bare;
	col *= 1.0 - 0.32 * crack;

	// Water: black weeps from the joints, and iron-stained lime beside them.
	float run = noise(vec3(p.x * 2.1, p.y * 0.17, p.z * 2.1));
	float wet = smoothstep(0.56, 0.84, run) * side * weep * bare;
	float lime = smoothstep(0.58, 0.8, noise(vec3(p.x * 1.1 + 9.0, p.y * 0.22, p.z * 1.1))) * side * bare * weep;
	col = mix(col, buff * (0.6 + 0.6 * fine) * lit, lime * 0.35);
	col = mix(col, damp * (0.7 + 0.5 * mid) * lit, wet * 0.6);

	// Flowstone: thin growth bands down the fall, wax and water.
	float band = noise(vec3(p.x * 6.5, p.y * 0.5, p.z * 6.5));
	col = mix(col, col * (0.8 + 0.42 * band), flow);
	col = mix(col, buff * (0.7 + 0.5 * band) * lit, flow * 0.25 * smoothstep(0.45, 0.75, broad));

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));  // see cave_rock (#376)
	float sheen = max(wet, flow * (0.55 + 0.35 * band));
	ROUGHNESS = mix(0.93, 0.36, sheen);
	SPECULAR = mix(0.18, 0.5, sheen);
	vec3 rough = vec3(noise(p * 8.0 + 3.0) - 0.5, (fine - 0.5) - 0.6 * seam * (fract(lie * 3.1) - 0.5), noise(p * 8.0 + 11.0) - 0.5);
	vec3 bent = n + rough * 0.55 * mix(0.3, 1.0, bare) + (vec3(speck) - 0.5) * 0.12 * bare;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bent), 0.0)).xyz);
}
