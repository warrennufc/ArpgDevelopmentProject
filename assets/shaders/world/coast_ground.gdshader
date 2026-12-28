shader_type spatial;
// Emberfall coast ground (World & Levels, Act 1 coast). The level generator
// bakes the base colour into the vertex colour and the wetness into its alpha.
// This shader paints it: brush breakup, and on sand a wind-and-tide ripple,
// pebbly grain, the dark wet band toward the water and small rain puddles that
// hold the sky and any fire nearby. Kept low in contrast so characters and
// telegraphs read on top. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform float breakup_scale = 0.16;
uniform float breakup_strength = 0.2;
uniform vec3 wet_tint : source_color = vec3(0.72, 0.78, 0.86);
uniform vec3 puddle_color : source_color = vec3(0.12, 0.125, 0.13);
// Where bare sand meets turf or marram, how sharply the grass ends (0 = the soft blend
// of the 1 m vertex colours; UV2.x = 1 keeps that blend), and the step in colour from the one to the other.
uniform float sod_edge = 0.0;
uniform vec3 sod_step = vec3(0.24, 0.215, 0.185);
uniform vec3 sky_color : source_color = vec3(0.42, 0.47, 0.52);

varying vec3 v_world;
varying vec3 v_up;
varying float v_gloss; // 1 in a puddle, a little on wet sand

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	vec3 base = COLOR.rgb;
	// Grass ends in tongues and tufts a hand across, never in a smear a metre wide.
	if (sod_edge > 0.0) {
		float bare = smoothstep(0.15, 0.36, dot(base, vec3(0.3, 0.55, 0.15)));
		vec2 laid = vec2(dot(p, vec2(0.94, -0.34)) * 0.55, dot(p, vec2(0.34, 0.94)));
		float torn = noise(p * 1.3 + 3.0) * 0.26 + noise(p * 4.3 + 19.0) * 0.26 + noise(laid * 11.0) * 0.26 + noise(laid * 27.0) * 0.22;
		float into = bare - 0.1 - torn * 0.8;
		// Along some stretches the wind has blown sand in over the grass: there the edge is
		// a wide, streaked thinning and not a lip.
		float blown = smoothstep(0.42, 0.66, noise(p * 0.19 + 50.0));
		into += blown * (0.05 + (noise(laid * vec2(5.0, 12.0)) - 0.5) * 0.28 + (noise(p * 13.0) - 0.5) * 0.24 + (noise(p * 31.0) - 0.5) * 0.3);
		float feather = mix(0.13, 0.34, blown);
		float cut = smoothstep(-feather, feather, into);
		// Wet sand is dark too, and has no edge to cut.
		float dry = sod_edge * smoothstep(0.55, 0.4, COLOR.a) * smoothstep(0.8, 0.94, normalize(v_up).y) * (1.0 - UV2.x);
		// Nor has the brown stain the tide's wrack leaves: redder than any sod.
		dry *= smoothstep(0.185, 0.155, (base.r - base.g) / max(dot(base, vec3(0.3, 0.55, 0.15)), 0.01));
		base = max(base + (cut - bare) * sod_step * dry, base * 0.45);
		// The sod stands a finger proud of the sand and shades its own edge.
		base *= 1.0 - 0.26 * (1.0 - blown) * dry * smoothstep(0.09, 0.0, abs(into - 0.02)) * smoothstep(0.02, 0.2, bare) * smoothstep(1.0, 0.85, bare);
	}
	// Sand is redder than it is green; marram and turf are not.
	float sand = smoothstep(0.0, 0.035, base.r - base.g);
	float flat_ground = smoothstep(0.93, 0.985, normalize(v_up).y);
	float big = fbm(p * breakup_scale);
	float mid = noise(p * 0.9 + 5.0);
	float fine = noise(p * 9.0) * 0.6 + noise(p * 23.0) * 0.4;
	float wet = clamp(COLOR.a + (big - 0.5) * 0.5, 0.0, 1.0);

	// Ripple marks: bent, forking ridges a hand apart, only in patches.
	vec2 rd = vec2(0.9, 0.42);
	float bend = (noise(p * 0.45 + 2.0) - 0.5) * 7.0 + (noise(p * 1.5) - 0.5) * 2.4;
	float phase = dot(p, rd) * 15.0 + bend;
	float patches = smoothstep(0.48, 0.72, noise(p * 0.13 + 11.0)) * sand * flat_ground;
	float ridge = sin(phase);
	ridge = ridge * 0.5 + 0.5;
	ridge *= ridge;

	// Puddles: small, long in the ripple direction, on flat sand only.
	vec2 q = vec2(dot(p, vec2(0.42, -0.9)) * 0.3, dot(p, rd) * 0.62);
	float hollow = noise(q + 3.0) * 0.72 + noise(q * 2.7 + 8.0) * 0.28;
	hollow -= ridge * patches * 0.015;
	// Water will not lie on a slope or in turf: tighten the pool instead of cutting it off.
	hollow -= smoothstep(0.997, 0.955, normalize(v_up).y) * 0.4 + (1.0 - sand) * 0.35;
	// The brim wanders: water creeps into every dint in the sand.
	// Only on pale beach sand: a trodden lane's puddles are cut by feet and wheels.
	float pale = sand * smoothstep(0.24, 0.36, base.g);
	hollow += ((noise(p * 3.1 + 14.0) - 0.5) * 0.05 + (noise(p * 8.0) - 0.5) * 0.02) * pale;
	float line = 0.79 - 0.05 * wet;
	float pool = smoothstep(line, line + mix(0.012, 0.045, pale), hollow) * smoothstep(0.972, 0.9995, normalize(v_up).y);
	float damp = smoothstep(line - 0.13, line, hollow);

	vec3 col = base * (1.0 - breakup_strength + 2.0 * breakup_strength * big);
	col *= 0.94 + 0.12 * mid;
	// Broad damp and dry stretches, so the strand is no single plate.
	col *= mix(1.0, 0.78 + 0.4 * smoothstep(0.25, 0.75, noise(p * vec2(0.07, 0.05) + 21.0)), sand);
	col *= 0.86 + 0.28 * fine;
	col *= 1.0 + (ridge - 0.38) * 0.13 * patches;
	// Shell grit and pebbles: one chance per small cell.
	vec2 g = p * 3.4;
	vec2 cell = floor(g);
	float pick = hash(cell);
	vec2 off = fract(g) - vec2(hash(cell + 2.3), hash(cell + 6.1)) * 0.6 - 0.2;
	float size = 0.05 + 0.1 * hash(cell + 9.7);
	float gravel = step(0.93 - 0.3 * smoothstep(0.5, 0.8, noise(p * 0.4 + 30.0)), pick) * sand;
	float stone = smoothstep(size, size * 0.6, length(off)) * gravel;
	float shade = smoothstep(size * 1.7, size * 0.8, length(off - vec2(0.05, 0.04))) * gravel;
	col *= 1.0 - 0.28 * shade;
	col = mix(col, mix(vec3(0.16, 0.165, 0.17), vec3(0.42, 0.41, 0.38), step(0.96, pick)), stone * 0.8);

	float soak = clamp(max(smoothstep(0.35, 0.95, wet), damp * 0.3), 0.0, 1.0);
	col = mix(col, col * wet_tint * 0.6, soak);
	// Storm light: the sand holds little of its own warmth.
	col = mix(col, vec3(dot(col, vec3(0.3, 0.55, 0.15))) * vec3(0.98, 1.0, 1.03), 0.1 * sand) * mix(1.0, 0.86, sand);
	// Winter turf: keep it dull so the only strong green is the hostile one.
	col = mix(col, vec3(dot(col, vec3(0.3, 0.55, 0.15))) * vec3(1.06, 1.0, 0.88), 0.45 * (1.0 - sand));
	if (sod_edge > 0.0) {
		// Grazed turf is never one green: moss in the hollows, straw where it has died back,
		// and the sand it grows on showing through where it is thin.
		float turf = (1.0 - sand) * flat_ground;
		float moss = smoothstep(0.5, 0.74, noise(p * 0.62 + 71.0));
		float dead = smoothstep(0.54, 0.78, noise(p * 0.85 + 90.0) * 0.7 + noise(p * 3.4 + 7.0) * 0.3);
		col = mix(col, col * vec3(0.7, 0.8, 0.66), moss * turf * 0.8);
		col = mix(col, col * vec3(1.62, 1.4, 1.05), dead * turf * 0.75);
		float thin = smoothstep(0.7, 0.8, noise(p * 1.7 + 33.0) * 0.6 + noise(p * 7.0 + 2.0) * 0.4);
		col = mix(col, vec3(0.27, 0.25, 0.19), thin * turf * 0.5);
	}
	float ripple_n = cos(phase) * ridge * patches * (1.0 - pool);

	vec3 n = NORMAL;
	vec3 tilt = vec3(rd.x, 0.0, rd.y) * ripple_n * 0.13;
	vec2 r = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * p * 13.0;
	tilt += vec3(noise(r) - 0.5, 0.0, noise(r + 7.3) - 0.5) * 0.12 * (1.0 - pool);
	float rough = mix(0.96, 0.5, soak);
	float spec = mix(0.2, 0.45, soak);
	vec3 glow = vec3(0.0);
	if (pool > 0.01) {
		vec3 rings = rain_ring(p, 0.45, TIME) + rain_ring(p + 5.3, 0.6, TIME + 0.3);
		vec3 chop = vec3(noise(p * 4.0 + TIME) - 0.5, 0.0, noise(p * 4.0 + 9.0 - TIME) - 0.5);
		tilt = mix(tilt, vec3(rings.x, 0.0, rings.y) * 0.35 + chop * 0.16, pool);
		n = normalize(mix(n, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, pool));
		col = mix(col, puddle_color, pool * mix(0.85, 0.6, pale));
		rough = mix(rough, 0.2, pool);
		spec = mix(spec, 0.4, pool);
		// The sky lies in broken bands, and a thin bright lip shows at the brim.
		float brim = smoothstep(line + 0.03, line + 0.008, hollow);
		float sky = 0.22 + 0.75 * smoothstep(0.28, 0.78, noise(p * vec2(0.7, 1.6) + 4.0 + chop.xz * 0.5));
		sky += rings.z * 0.7 + brim * 0.55;
		// Against pale sand the sky has to win, or a puddle reads as a hole.
		glow = sky_color * sky * mix(0.36, 0.62, pale) * pool;
	}
	v_gloss = max(pool, soak * 0.12);
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = spec;
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(tilt, 0.0)).xyz);
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR / PI;
	vec3 mirrored = reflect(-eye_dir(VIEW, PROJECTION_MATRIX), NORMAL);
	float along = clamp(dot(mirrored, LIGHT), 0.0, 1.0);
	// Fires and lamps smear wide across rain-struck puddles; the storm sun only
	// leaves a faint glint, so the wet sand never flares white.
	float lobe = LIGHT_IS_DIRECTIONAL ? pow(along, 24.0) * 0.06 : pow(along, 7.0) * 0.9 + pow(along, 60.0) * 2.0;
	SPECULAR_LIGHT += lobe * v_gloss * ATTENUATION * LIGHT_COLOR;
}
