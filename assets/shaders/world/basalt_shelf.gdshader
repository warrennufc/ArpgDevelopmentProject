shader_type spatial;
// Emberfall basalt shelf (World & Levels, the Wrack Mother's lair): the floor of
// a sea-cut lava shore. The tops of basalt columns fit together, no two alike, some
// dished and holding rain, weed and grit in the joints, with banks of shingle
// and, on the monks' skerry, grazed turf. The paving is the same field of columns as
// the rock that stands round it (`columns`, written by tools/world/levels/lair_rock.gd),
// so the floor climbs into the broken columns without a seam.
//
// It is the ground every fight stands on, so its own pattern is held quiet: pale,
// low in contrast, a step lighter than the columns round it.
//
// COLOR.rgb base tone, COLOR.a wetness; UV2.x how much bare paving (1 paving, 0
// shingle, -1 crushed shell), UV2.y how much turf. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform sampler2D columns : filter_nearest, repeat_disable; // per column: its shift off the grid
uniform ivec2 columns_from; // the grid cell of the first texel
uniform float pitch = 0.92; // metres between columns
uniform vec3 sky_color : source_color = vec3(0.42, 0.47, 0.52);
uniform vec3 weed_color : source_color = vec3(0.13, 0.115, 0.045);
uniform vec3 lichen_color : source_color = vec3(0.4, 0.41, 0.35);

varying vec3 v_world;
varying vec3 v_up;
varying float v_gloss;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

// The column under a point (in pitches): xy the point from the column's own middle, zw
// which column it is, and `rim` how far it is to the crack round it.
vec4 column_at(vec2 p, out float rim) {
	const float ROW = 0.8660254;
	vec2 near[25];
	int row = int(floor(p.y / ROW + 0.5));
	float best = 1e9;
	int own = 0;
	vec2 own_id = vec2(0.0);
	for (int dj = -2; dj <= 2; dj++) {
		int j = row + dj;
		float shift = (j & 1) == 1 ? 0.5 : 0.0;
		int mid = int(floor(p.x - shift + 0.5));
		for (int di = -2; di <= 2; di++) {
			ivec2 id = ivec2(mid + di, j);
			vec2 off = texelFetch(columns, id - columns_from, 0).rg;
			int k = (dj + 2) * 5 + di + 2;
			near[k] = vec2(float(id.x) + shift, float(j) * ROW) + off - p;
			float d = off.x > 5.0 ? 1e8 : dot(near[k], near[k]);
			if (d < best) {
				best = d;
				own = k;
				own_id = vec2(id);
			}
		}
	}
	rim = 0.5;
	for (int k = 0; k < 25; k++) {
		vec2 way = near[k] - near[own];
		if (k != own && dot(way, way) < 30.0) {
			rim = min(rim, dot((near[k] + near[own]) * 0.5, normalize(way)));
		}
	}
	return vec4(-near[own], own_id);
}

// Barnacles and lime spots: small round marks of uneven size, 1 inside a spot.
float spots(vec2 p, float share) {
	vec2 c = floor(p);
	vec2 o = fract(p) - 0.5 - (vec2(hash(c + 4.0), hash(c + 8.0)) - 0.5) * 0.5;
	return step(1.0 - share, hash(c)) * smoothstep(0.4, 0.2, length(o) / (0.5 + 0.6 * hash(c + 15.0)));
}

void fragment() {
	vec2 p = v_world.xz;
	float broad = fbm(p * 0.16);
	float mid = noise(p * 0.9 + 5.0);
	float fine = noise(p * 9.0) * 0.6 + noise(p * 23.0) * 0.4;
	float level = smoothstep(0.93, 0.995, normalize(v_up).y);
	float wet = clamp(COLOR.a + (broad - 0.5) * 0.4, 0.0, 1.0);

	// Paving: each column its own tone, tilt and height, joints of uneven width.
	vec2 wobble = (vec2(noise(p * 2.3), noise(p * 2.3 + 19.0)) - 0.5) * 0.1;
	float rim;
	vec4 hx = column_at(p / pitch + wobble, rim);
	vec2 id = hx.zw;
	float tone = hash(id + 3.0);
	float dish = hash(id + 11.0);
	float worn = 0.02 + 0.05 * noise(p * 1.4 + 8.0);
	float joint = 1.0 - smoothstep(worn * 0.4, worn + 0.02, rim);
	float bevel = 1.0 - smoothstep(worn, worn + 0.12, rim);
	// The tide has planed some of the shelf smooth: there the columns only ghost through.
	float planed = smoothstep(0.34, 0.52, noise(p * 0.17 + 71.0) * 0.7 + noise(p * 0.7 + 33.0) * 0.3);
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(noise(p * 0.8 + 90.0) - 0.5));
	tone = mix(tone, 0.3 + 0.45 * noise(p * 0.8 + 55.0), planed * 0.9);
	// Old flow tops lie one over another there: thin ledges, a pale lip and its shade.
	float flow = noise(p * 0.21 + 14.0) * 5.0 + noise(p * 0.8 + 2.0) * 0.9 + noise(p * 3.1) * 0.18;
	float ledge = fract(flow);
	float runs = smoothstep(0.42, 0.6, noise(p * 0.55 + 66.0)) * planed; // each ledge dies out again
	float lip = smoothstep(0.8, 0.94, ledge) * smoothstep(1.0, 0.97, ledge) * runs;
	float under = smoothstep(0.16, 0.02, ledge) * smoothstep(0.0, 0.02, ledge) * runs;
	joint = max(joint * (1.0 - 0.9 * planed), crack * planed * 0.45);
	bevel *= 1.0 - 0.9 * planed;
	vec3 rock = COLOR.rgb * (0.82 + 0.34 * tone) * (0.86 + 0.28 * fine) * (0.84 + 0.32 * broad);
	rock *= mix(vec3(1.0), vec3(1.12, 1.0, 0.86), step(0.8, hash(id + 23.0)) * 0.7);
	rock = mix(rock, lichen_color * (0.7 + 0.5 * fine), smoothstep(0.66, 0.82, noise(p * 3.1 + 40.0)) * smoothstep(0.6, 1.4, v_world.y) * 0.5);
	rock = mix(rock, vec3(0.5, 0.49, 0.44), spots(p * 13.0, 0.4) * smoothstep(0.56, 0.7, noise(p * 0.7 + 60.0)) * 0.2); // barnacles
	rock *= 1.0 - 0.35 * bevel;
	rock *= (1.0 + 0.4 * lip) * (1.0 - 0.5 * under) * (1.0 + 0.16 * (hash(vec2(floor(flow), 3.0)) - 0.5) * planed);
	// Mussels bed blue-black along the ledges the tide covers.
	float bed = smoothstep(0.6, 0.72, noise(p * 0.5 + 44.0) * 0.75 + noise(p * 2.2) * 0.25) * (1.0 - smoothstep(0.9, 1.5, v_world.y)) * level;
	rock = mix(rock, mix(vec3(0.035, 0.04, 0.055), vec3(0.17, 0.18, 0.21), spots(p * 9.0, 0.75)), bed * 0.75);
	rock = mix(rock, mix(vec3(0.03), weed_color * 0.7, step(0.5, tone)), joint * 0.48);
	vec2 lean = (vec2(hash(id + 5.0), hash(id + 7.0)) - 0.5) * 0.2;

	// Shingle: rounded stones in two sizes.
	vec2 g = p * 4.6 + (vec2(noise(p * 3.0), noise(p * 3.0 + 7.0)) - 0.5);
	vec2 cell = floor(g);
	vec2 off = fract(g) - 0.5 - (vec2(hash(cell + 2.0), hash(cell + 6.0)) - 0.5) * 0.4;
	float stone = smoothstep(0.48, 0.3, length(off * vec2(1.0, 0.8 + 0.5 * hash(cell))));
	vec3 grit = COLOR.rgb * mix(vec3(0.72), vec3(1.3, 1.24, 1.14) * (0.72 + 0.42 * hash(cell + 9.0)), stone);
	grit *= 0.8 + 0.4 * fine;

	// Crushed shell: trodden to grit too fine to see, so what shows is where the tide
	// left it thick or thin, in patches wider than the hero is tall. A few whole shells.
	float shell = smoothstep(0.1, 0.6, -UV2.x + (noise(p * 0.75 + 35.0) - 0.5) * 0.7 + (noise(p * 2.6 + 51.0) - 0.5) * 0.35);
	float drift = noise(p * 0.3 + 17.0) * 0.75 + noise(p * 0.8 + 47.0) * 0.25;
	vec3 crushed = COLOR.rgb * mix(vec3(0.68, 0.66, 0.63), vec3(0.95, 0.9, 0.81), smoothstep(0.28, 0.72, drift));
	crushed *= 0.95 + 0.1 * fine;
	crushed = mix(crushed, vec3(0.6, 0.58, 0.52), stone * step(0.96, hash(cell + 31.0)) * 0.4);
	grit = mix(grit, crushed, shell);

	float bare = smoothstep(0.32, 0.5, UV2.x + (noise(p * 0.55 + 13.0) - 0.5) * 0.7 + (tone - 0.5) * 0.3);
	vec3 col = mix(grit, rock, bare);
	vec2 tilt = mix(off * stone * 0.55 * (1.0 - 0.85 * shell), lean - hx.xy * bevel * 0.5, bare);

	// Turf on the skerry, worn through to the rock along its edges.
	float turf = smoothstep(0.4, 0.56, UV2.y * 0.8 + (noise(p * 0.35 + 3.0) - 0.5) * 0.75 + (noise(p * 1.3 + 3.0) - 0.5) * 0.4);
	vec3 grass = mix(vec3(0.075, 0.095, 0.04), vec3(0.21, 0.175, 0.085), smoothstep(0.25, 0.75, noise(p * 0.45 + 9.0) * 0.6 + noise(p * 1.7) * 0.4)) * (0.5 + 1.0 * fine);
	col = mix(col, grass, turf);
	tilt *= 1.0 - turf * 0.7;

	// Weed lies where the tide reaches.
	float weedy = smoothstep(0.52, 0.7, noise(p * 0.42 + 27.0) + 0.16 * (1.0 - smoothstep(0.2, 1.1, v_world.y)));
	float strands = noise(vec2(dot(p, vec2(0.8, 0.6)) * 3.0, dot(p, vec2(-0.6, 0.8)) * 13.0));
	weedy = smoothstep(0.5, 1.05, weedy * 0.9 + (noise(p * 2.6 + 6.0) - 0.5) * 0.8 + (strands - 0.5) * 0.7); // torn edges
	weedy *= 1.0 - 0.8 * shell; // she has trodden it out
	weedy *= (1.0 - turf) * (1.0 - smoothstep(1.2, 1.9, v_world.y));
	col = mix(col, weed_color * (0.6 + 1.5 * strands) * (0.7 + 0.6 * fine), weedy * 0.55);

	// A dished column top holds a pool of rain its own shape.
	float fill = step(0.93, dish) * smoothstep(0.1, 0.14, rim + (fine - 0.5) * 0.04);
	// Wider puddles lie across many columns.
	fill = max(fill, smoothstep(0.66, 0.7, noise(p * 0.5 + 81.0) * 0.8 + noise(p * 1.9) * 0.2 + 0.05 * joint));
	float pool = fill * bare * level * (1.0 - turf) * (1.0 - weedy);
	float soak = smoothstep(0.3, 0.9, wet);
	col *= mix(1.0, 0.74, soak * (1.0 - turf * 0.5));
	float rough = mix(0.92, 0.5, soak * (1.0 - turf) * (1.0 - weedy * 0.4));
	vec3 n = NORMAL;
	vec3 lift = vec3(tilt.x, 0.0, tilt.y);
	vec3 glow = vec3(0.0);
	if (pool > 0.01) {
		vec3 rings = rain_ring(p, 0.45, TIME) + rain_ring(p + 5.3, 0.6, TIME + 0.3);
		lift = mix(lift, vec3(rings.x, 0.0, rings.y) * 0.35, pool);
		col = mix(col, vec3(0.05, 0.06, 0.065), pool * 0.85);
		rough = mix(rough, 0.3, pool);
		glow = sky_color * (0.2 + 0.5 * noise(p * vec2(0.7, 1.6) + 4.0) + rings.z * 0.6) * 0.3 * pool;
	}
	// Broken faces drop away into their own shade.
	float steep = smoothstep(0.88, 0.66, normalize(v_up).y);
	vec3 side = normalize(vec3(v_up.z, 0.0, -v_up.x) + vec3(1e-4, 0.0, 0.0));
	vec2 face = vec2(dot(v_world, side), v_world.y);
	float stave = noise(vec2(face.x * 3.1, face.y * 0.3 + 3.0));
	vec3 broken = COLOR.rgb * (0.22 + 0.6 * stave) * (0.75 + 0.5 * noise(face * vec2(6.0, 2.0)));
	broken *= 1.0 - 0.6 * smoothstep(0.07, 0.0, abs(stave - 0.5));
	col = mix(col, broken, steep);
	v_gloss = max(pool * 0.4, soak * 0.14 * (1.0 - turf)) * smoothstep(0.6, 0.9, normalize(v_up).y);
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.4, max(soak, pool) * (1.0 - turf));
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(lift, 0.0)).xyz);
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR / PI;
	vec3 mirrored = reflect(-eye_dir(VIEW, PROJECTION_MATRIX), NORMAL);
	float along = clamp(dot(mirrored, LIGHT), 0.0, 1.0);
	// Lamps smear across the wet rock; the storm sun leaves only a glint.
	float lobe = LIGHT_IS_DIRECTIONAL ? pow(along, 24.0) * 0.06 : pow(along, 7.0) * 0.9 + pow(along, 60.0) * 1.6;
	SPECULAR_LIGHT += lobe * v_gloss * ATTENUATION * LIGHT_COLOR;
}
