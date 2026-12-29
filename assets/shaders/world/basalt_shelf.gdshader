shader_type spatial;
// Emberfall basalt shelf (World & Levels, the Wrack Mother's lair): the floor of
// a sea-cut lava shore. The tops of basalt columns fit together, no two alike, some
// dished and holding rain, weed and grit in the joints, with banks of shingle
// and, on the monks' skerry, grazed turf. The paving is the same field of columns as
// the rock that stands round it (`columns`, written by tools/world/levels/lair_rock.gd),
// so the floor climbs into the broken columns without a seam.
//
// It is the ground every fight stands on, so its own pattern is held quiet: pale,
// low in contrast, a step lighter than the columns round it. What breaks it up is big
// and soft: drifts of rolled stones, silted joints, weed creeping out of the cracks.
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

// Water-rolled stones packed in grit, no two of a size: x how far inside a stone (0 at
// its rim, 1 on its crown), y which stone, zw the way its side falls.
vec4 cobbles(vec2 p) {
	vec2 cell = floor(p);
	vec4 best = vec4(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 id = cell + vec2(float(i), float(j));
			vec2 at = id + 0.15 + 0.7 * vec2(hash(id + 2.0), hash(id + 6.0)) - p;
			float turn = hash(id + 13.0) * 3.14159;
			at = vec2(at.x * cos(turn) + at.y * sin(turn), (at.y * cos(turn) - at.x * sin(turn)) * 1.35);
			float big = mix(0.2, 0.62, pow(hash(id + 21.0), 1.7));
			float high = 1.0 - dot(at, at) / (big * big);
			if (high > best.x) {
				best = vec4(high, hash(id + 9.0), at / big);
			}
		}
	}
	return best;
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
	float worn = 0.012 + 0.04 * noise(p * 1.4 + 8.0);
	float joint = 1.0 - smoothstep(worn * 0.4, worn + 0.018, rim + (fine - 0.5) * 0.02);
	float bevel = 1.0 - smoothstep(worn, worn + 0.14, rim);
	// The tide has worn some of the shelf nearly flush: there the joints are silted up and
	// neighbours have taken one colour, but it is still the same columns.
	float planed = smoothstep(0.34, 0.6, noise(p * 0.17 + 71.0) * 0.7 + noise(p * 0.7 + 33.0) * 0.3);
	tone = mix(tone, 0.3 + 0.4 * noise(p * 0.8 + 55.0), planed * 0.85);
	joint *= 1.0 - 0.85 * planed;
	bevel *= 1.0 - 0.85 * planed;
	vec3 rock = COLOR.rgb * (0.74 + 0.42 * tone) * (0.88 + 0.24 * fine) * (0.72 + 0.48 * broad);
	rock *= mix(vec3(1.0), vec3(1.1, 1.0, 0.88), smoothstep(0.55, 0.9, hash(id + 23.0)) * 0.7);
	rock = mix(rock, lichen_color * (0.7 + 0.5 * fine), smoothstep(0.66, 0.82, noise(p * 3.1 + 40.0)) * smoothstep(0.6, 1.4, v_world.y) * 0.4);
	rock *= 1.0 - 0.28 * bevel;
	// Fine cracks, a few to a column top, as frost starts them.
	float split = abs(noise(p * 1.9 + tone * 7.0) - 0.5) + 0.03 * noise(p * 7.0);
	rock *= 1.0 - 0.3 * smoothstep(0.026, 0.012, split) * smoothstep(0.5, 0.62, noise(p * 0.9 + 90.0));
	rock = mix(rock, mix(vec3(0.03), weed_color * 0.7, step(0.5, tone)), joint * 0.6);
	vec2 lean = (vec2(hash(id + 5.0), hash(id + 7.0)) - 0.5) * 0.2;

	// Shingle: rounded stones of every size bedded in dark grit, thick in drifts and
	// thinning out to nothing.
	vec4 pebble = cobbles(p * 3.4 + (vec2(noise(p * 1.1), noise(p * 1.1 + 7.0)) - 0.5) * 1.6);
	vec4 small = cobbles(p * 8.3 + 41.0);
	float drifts = smoothstep(0.34, 0.6, noise(p * 0.8 + 61.0) * 0.65 + noise(p * 2.3 + 5.0) * 0.35);
	vec4 own_stone = pebble.x > 0.02 && pebble.y < 0.25 + 0.75 * drifts ? pebble : small * vec4(0.8, 1.0, 0.6, 0.6);
	float stone = smoothstep(0.0, 0.35, own_stone.x);
	vec3 grit = COLOR.rgb * (0.8 + 0.34 * fine);
	vec3 rolled = COLOR.rgb * mix(vec3(0.72, 0.76, 0.84), vec3(1.2, 1.08, 0.92), own_stone.y) * (0.72 + 0.4 * fract(own_stone.y * 7.0));
	grit = mix(grit, rolled * (0.78 + 0.3 * own_stone.x), stone * 0.9);
	vec2 off = -own_stone.zw;

	// Crushed shell: trodden to grit too fine to see, so what shows is where the tide
	// left it thick or thin, in patches wider than the hero is tall. A few whole shells.
	float shell = -UV2.x + (noise(p * 0.75 + 35.0) - 0.5) * 0.7 + (noise(p * 2.6 + 51.0) - 0.5) * 0.4 + (fine - 0.5) * 0.35;
	// The backwash leaves a crisp edge and a line of whole shells along it.
	float rimmed = smoothstep(0.12, 0.3, shell) * smoothstep(0.62, 0.36, shell);
	shell = smoothstep(0.22, 0.44, shell);
	float drift = noise(p * 0.3 + 17.0) * 0.75 + noise(p * 0.8 + 47.0) * 0.25;
	vec3 crushed = COLOR.rgb * mix(vec3(0.68, 0.66, 0.63), vec3(0.95, 0.9, 0.81), smoothstep(0.28, 0.72, drift));
	crushed *= 0.95 + 0.1 * fine;
	crushed = mix(crushed, vec3(0.6, 0.58, 0.52), smoothstep(0.0, 0.3, small.x) * step(mix(0.95, 0.35, rimmed), small.y) * mix(0.4, 0.75, rimmed));
	grit = mix(grit, crushed, shell);

	// Here and there a column has snapped off low, and shingle fills the socket.
	float socket = step(0.91, hash(id + 37.0)) * (1.0 - planed) * smoothstep(0.03, 0.09, rim);
	float bare = smoothstep(0.32, 0.5, UV2.x - 0.75 * socket + (noise(p * 0.55 + 13.0) - 0.5) * 0.7 + (tone - 0.5) * 0.3);
	vec3 col = mix(grit, rock, bare);
	vec2 tilt = mix(off * stone * 0.55 * (1.0 - 0.85 * shell), lean - hx.xy * bevel * 0.5, bare);

	// Turf on the skerry, worn through to the rock along its edges.
	float turf = smoothstep(0.4, 0.56, UV2.y * 0.8 + (noise(p * 0.35 + 3.0) - 0.5) * 0.75 + (noise(p * 1.3 + 3.0) - 0.5) * 0.4);
	turf *= smoothstep(0.02, 0.2, UV2.y); // none beyond the skerry
	vec3 grass = mix(vec3(0.075, 0.095, 0.04), vec3(0.21, 0.175, 0.085), smoothstep(0.25, 0.75, noise(p * 0.45 + 9.0) * 0.6 + noise(p * 1.7) * 0.4)) * (0.5 + 1.0 * fine);
	col = mix(col, grass, turf);
	tilt *= 1.0 - turf * 0.7;

	// Weed grows where the tide reaches, out of the joints first, and stains what it covers.
	float weedy = smoothstep(0.5, 0.72, noise(p * 0.42 + 27.0) + 0.16 * (1.0 - smoothstep(0.2, 1.1, v_world.y)));
	float film = noise(p * 1.7 + 6.0) * 0.6 + fine * 0.4;
	weedy *= smoothstep(0.62, 0.3, film + 0.5 * smoothstep(0.0, 0.3, rim) * bare);
	weedy *= 1.0 - 0.8 * shell; // she has trodden it out
	weedy *= (1.0 - turf) * (1.0 - smoothstep(1.2, 1.9, v_world.y));
	col = mix(col, weed_color * (0.9 + 0.8 * fine), weedy * 0.6);

	// A dished column top holds a pool of rain its own shape.
	float fill = step(0.95, dish) * smoothstep(0.1, 0.14, rim + (fine - 0.5) * 0.04);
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
	// A lamp's light_specular counts; as dressed (0.35) it comes out at a third of full.
	float own = LIGHT_IS_DIRECTIONAL ? 1.0 : SPECULAR_AMOUNT * 0.5;
	SPECULAR_LIGHT += lobe * v_gloss * own * ATTENUATION * LIGHT_COLOR;
}
