shader_type spatial;
// Emberfall clachan (World & Levels, Act 1): the stone, thatch and timber of
// Ballywrack. The level generator bakes each face's colour into the vertex
// colour; vertex alpha picks the pattern: 1 drystone and coursed rubble, 0.6
// limewash worn off the rubble, 0.4 stone slates, 0.25 one bare block, 0.12
// thatch, 0.035 a boulder or cobble worn round, 0 plain (timber, cloth, iron). Everything is laid in metres on the
// face's own plane, so a wall at any angle keeps the same size of stone. All of
// it is wet: the rain never stops here. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform float course_height = 0.27;
uniform float stone_width = 0.5;
uniform vec3 joint_color : source_color = vec3(0.07, 0.07, 0.065);
uniform vec3 moss_color : source_color = vec3(0.2, 0.24, 0.1);

varying vec3 v_world;
varying vec3 v_normal_w;
varying vec3 v_obj;
varying vec3 v_obj_n;

float box_edge(vec2 p, vec2 h, float r) {
	vec2 q = abs(p) - h + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Gathered stone laid in wandering courses, stones of uneven length, some split
// in two. x: metres to the joint, y: stone id, zw: place on the stone's face.
vec4 rubble(vec2 p) {
	p.y += (noise(p * vec2(0.6, 0.35)) - 0.5) * 0.24;
	p += (vec2(noise(p * 6.0), noise(p * 6.0 + 31.0)) - 0.5) * 0.09;
	float row = floor(p.y / course_height);
	float w = stone_width * (0.7 + 0.7 * hash(vec2(row, 4.1)));
	float x = p.x / w + hash(vec2(row, 1.7)) * 9.0;
	float col = floor(x);
	float j0 = col + (hash(vec2(col, row)) - 0.5) * 0.5;
	float j1 = col + 1.0 + (hash(vec2(col + 1.0, row)) - 0.5) * 0.5;
	if (x < j0) {
		j1 = j0;
		col -= 1.0;
		j0 = col + (hash(vec2(col, row)) - 0.5) * 0.5;
	} else if (x > j1) {
		j0 = j1;
		col += 1.0;
		j1 = col + 1.0 + (hash(vec2(col + 1.0, row)) - 0.5) * 0.5;
	}
	vec2 lo = vec2(j0 * w, row * course_height);
	vec2 hi = vec2(j1 * w, (row + 1.0) * course_height);
	vec2 at = vec2(x * w, p.y);
	float id = hash(vec2(col * 1.7, row + 5.0));
	if (id > 0.68) {
		float y = mix(lo.y, hi.y, 0.38 + 0.24 * hash(vec2(col + 3.0, row * 2.3)));
		if (at.y < y) {
			hi.y = y;
		} else {
			lo.y = y;
			id = fract(id * 7.3);
		}
	}
	vec2 half_size = (hi - lo) * 0.5;
	vec2 c = at - (lo + hi) * 0.5;
	return vec4(-box_edge(c, half_size, 0.09), id, c / max(half_size, vec2(0.01)));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj = VERTEX;
	v_obj_n = NORMAL;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_normal_w);
	bool flat_top = abs(n.y) > 0.93;
	vec3 along = flat_top ? vec3(1, 0, 0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 up = flat_top ? vec3(0, 0, -1) : normalize(cross(n, along));
	vec2 p = vec2(dot(v_world, along), dot(v_world, up));
	float pattern = COLOR.a;
	if (pattern > 0.05 && pattern < 0.18) {
		// A thatched roof curves, so straw is laid along the building's own axes:
		// across the slope one way, down it the other, never swirling.
		p = abs(v_obj_n.x) > abs(v_obj_n.z) ? vec2(v_obj.z, v_obj.y * 1.35) : vec2(v_obj.x, v_obj.y * 1.35);
	}
	if (pattern > 0.02 && pattern < 0.05) {
		// A worn stone's normals bend over its face, and axes taken from them would swing
		// p by metres this far from the world's middle: the crust broke into loose dots.
		// So it is laid along the fixed camera's right and up, which no face smears.
		p = vec2((v_world.x - v_world.z) * 0.7071, v_world.y * 0.8165 - (v_world.x + v_world.z) * 0.40825);
	}
	vec3 base = COLOR.rgb;
	float grain = noise(p * 7.0) * 0.55 + noise(p * 21.0) * 0.45;
	float broad = noise(p * 0.35 + 7.0) * 0.65 + noise(p * 1.0 + 3.0) * 0.35;
	vec3 col = base * (0.86 + 0.28 * grain);
	float rough = 0.85;
	vec2 slope = vec2(grain - 0.5) * 0.22;
	if (pattern > 0.5) {
		vec4 s = rubble(p);
		float joint = 1.0 - smoothstep(0.006, 0.045, s.x + (grain - 0.5) * 0.02);
		vec3 stone = base * (0.6 + 0.62 * s.y) * (0.82 + 0.36 * grain);
		stone *= mix(vec3(1.0), vec3(1.14, 0.98, 0.8), step(0.78, fract(s.y * 5.3)) * 0.8);
		stone *= mix(vec3(1.0), vec3(0.66, 0.7, 0.78), step(0.82, fract(s.y * 9.1)) * 0.8);
		// Pale crusts of lichen on the weather side.
		stone = mix(stone, vec3(0.45, 0.46, 0.4), smoothstep(0.72, 0.84, noise(p * 4.3 + s.y * 9.0)) * 0.55);
		col = mix(stone, mix(joint_color, base, 0.25), joint * 0.9);
		rough = mix(0.72, 0.95, joint);
		float skin = 0.0;
		if (pattern < 0.8) {
			skin = smoothstep(0.42, 0.5, broad + (grain - 0.5) * 0.16);
			vec3 lime = vec3(0.5, 0.49, 0.44) * (0.82 + 0.22 * grain) * (0.8 + 0.3 * broad);
			lime *= 1.0 - 0.18 * joint;
			col = mix(col, lime, skin * 0.88);
			rough = mix(rough, 0.92, skin);
		}
		float bevel = 1.0 - smoothstep(0.02, 0.11, s.x);
		slope += s.zw * bevel * mix(0.42, 0.14, skin);
		slope += (vec2(hash(vec2(s.y, 1.0)), hash(vec2(s.y, 2.0))) - 0.5) * 0.3 * (1.0 - skin);
		float runs = noise(vec2(p.x * 2.6, p.y * 0.2));
		col *= 0.76 + 0.34 * runs;
		col = mix(col, moss_color * (0.6 + 0.6 * grain), smoothstep(0.6, 0.78, noise(p * 0.8 + 40.0)) * 0.45);
	} else if (pattern > 0.32) {
		// Stone slates in heavy lapped courses.
		float row = floor(p.y / 0.4);
		float x = p.x / 0.46 + hash(vec2(row, 2.0)) * 5.0;
		vec2 f = vec2(fract(x), fract(p.y / 0.4));
		float id = hash(vec2(floor(x), row));
		float gap = 1.0 - smoothstep(0.0, 0.09, min(f.x, 1.0 - f.x));
		float lap = 1.0 - smoothstep(0.0, 0.22, f.y);
		col = base * (0.65 + 0.7 * id) * (0.82 + 0.36 * grain);
		col = mix(col, moss_color, smoothstep(0.58, 0.75, broad) * 0.5);
		col *= 1.0 - 0.6 * max(gap * 0.8, lap);
		rough = 0.5 + 0.25 * id;
		slope += vec2((id - 0.5) * 0.2, -0.16);
	} else if (pattern > 0.18) {
		// One bare block or basalt column: beds, cracks, lichen, wrack-dark foot.
		float beds = noise(vec2(p.x * 1.5, p.y * 6.0));
		col = base * (0.62 + 0.45 * grain) * (0.82 + 0.32 * beds) * (0.72 + 0.55 * broad);
		col = mix(col, vec3(0.42, 0.43, 0.36), smoothstep(0.62, 0.9, noise(p * 5.3 + 12.0) * 0.6 + noise(p * 17.0) * 0.4) * 0.5 * smoothstep(1.0, 4.0, v_world.y));
		float tide = 1.0 - smoothstep(0.5, 2.6, v_world.y + (broad - 0.5) * 1.5);
		col = mix(col, vec3(0.05, 0.045, 0.025), tide * 0.7);
		// Cross joints: a column breaks into drums as it weathers.
		float drum = abs(fract(p.y * 0.8 + hash(floor(v_obj.xz * 1.1)) * 3.0 + (grain - 0.5) * 0.08) - 0.5);
		col *= 1.0 - 0.45 * smoothstep(0.035, 0.0, drum);
		rough = mix(0.7, 0.45, tide);
		slope += vec2(noise(p * 3.7) - 0.5, beds - 0.5) * 0.4;
	} else if (pattern > 0.05) {
		// Oat-straw thatch: one thick coat combed down the slope. Rain runs down it in dark
		// streaks, moss sits where it never dries, and the coats under it show only as
		// broken, uneven lines: straw is laid by the armful, not in rows like slates.
		vec2 q = vec2(p.x + (noise(p * vec2(1.7, 0.8)) - 0.5) * 0.3, p.y);
		float strands = noise(vec2(q.x * 26.0, q.y * 3.4)) * 0.45 + noise(vec2(q.x * 62.0, q.y * 7.0)) * 0.55;
		float locks = noise(vec2(q.x * 6.5, q.y * 2.3 + 17.0));
		float coat_y = p.y + (noise(vec2(p.x * 0.55, 3.0)) - 0.5) * 0.7 + (locks - 0.5) * 0.34 + (strands - 0.5) * 0.1;
		float coat = fract(coat_y / 0.74);
		float broken = smoothstep(0.42, 0.66, noise(vec2(p.x * 0.9, floor(coat_y / 0.74) * 3.7)));
		float lap = smoothstep(0.13, 0.0, coat) * broken;
		col = base * vec3(1.12, 1.03, 0.86) * (0.52 + 0.8 * strands + 0.34 * locks) * (0.8 + 0.44 * broad);
		col *= 1.0 - 0.24 * lap;
		float run = smoothstep(0.55, 0.82, noise(vec2(p.x * 2.1 + 4.0, p.y * 0.22)));
		col *= 1.0 - 0.2 * run;
		float wear = smoothstep(0.5, 0.74, noise(p * vec2(0.62, 0.8) + 14.0) * 0.75 + noise(p * 4.0) * 0.25);
		col = mix(col, moss_color * (0.42 + 0.75 * strands), wear * 0.55);
		// Newer straw drawn into old holes.
		col = mix(col, col * vec3(1.42, 1.34, 1.15), smoothstep(0.68, 0.84, noise(p * vec2(0.9, 0.6) + 60.0)) * 0.5);
		rough = 0.92;
		slope += vec2((strands - 0.5) * 0.6 + (locks - 0.5) * 0.4, -lap * 0.18);
	} else if (pattern > 0.02) {
		// Sea-worn stone: speckled, with no grain, beds or joints to give it a side.
		float speck = noise(p * 38.0);
		float crust = smoothstep(0.6, 0.78, noise(p * 6.1 + 12.0) * 0.7 + noise(p * 15.0) * 0.3);
		col = base * (0.84 + 0.28 * noise(p * 9.0) + 0.05 * speck) * (0.86 + 0.28 * broad);
		col = mix(col, vec3(0.42, 0.42, 0.34), crust * 0.4 * smoothstep(0.1, 0.7, n.y));
		rough = 0.68;
		slope = vec2(noise(p * 11.0) - 0.5, noise(p * 11.0 + 5.0) - 0.5) * 0.25;
	} else {
		// Timber, cloth, iron: a little grain along the piece, nothing more.
		float fibre = noise(vec2(p.x * 3.0, p.y * 24.0)) * 0.5 + noise(vec2(p.x * 24.0, p.y * 3.0)) * 0.5;
		float split = 0.0;
		if (dot(UV, UV) > 0.004) {
			// A timber that says which way it runs (UV: world x and z of a unit
			// direction, y the rest of it): long fibres, and drying checks along them.
			vec3 run = vec3(UV.x, sqrt(max(1.0 - dot(UV, UV), 0.0)), UV.y);
			vec3 across = normalize(cross(run, abs(run.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0)));
			vec3 through = cross(run, across);
			// Fixed axes, so a round spar's grain does not spin with its normal.
			across = abs(dot(n, across)) > abs(dot(n, through)) ? through : across;
			vec2 q = vec2(dot(v_world, run), dot(v_world, across));
			fibre = noise(vec2(q.x * 1.1, q.y * 20.0)) * 0.6 + noise(vec2(q.x * 2.4, q.y * 55.0)) * 0.4;
			split = smoothstep(0.84, 0.92, noise(vec2(q.x * 0.9 + 5.0, q.y * 15.0)));
			fibre = mix(fibre * 0.8 + 0.1, 0.0, split);
		}
		col = base * (0.8 + 0.4 * fibre) * (0.88 + 0.24 * broad) * (1.0 - 0.35 * split);
		rough = 0.78;
	}
	// Rain on every upward face: darker, a little gloss.
	float soak = smoothstep(0.3, 0.9, n.y) * (0.5 + 0.5 * broad);
	col *= 1.0 - 0.18 * soak;
	rough = mix(rough, rough * 0.72, soak * (1.0 - smoothstep(0.05, 0.18, pattern) * (1.0 - smoothstep(0.18, 0.3, pattern))));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + along * slope.x + up * slope.y, 0.0)).xyz);
}
