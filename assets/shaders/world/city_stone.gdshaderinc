// Emberfall city masonry (World & Levels, Act 4): walls, towers and house shells.
// The level generator bakes each face's colour into the vertex colour; vertex
// alpha picks the pattern: 1 rubble stone brought to courses, 0.5 lime render
// over the stone (fallen off in patches), 0.25 the bare broken face of a
// single block (rubble), 0.21 a block a mason dressed (copings), 0.12 roof slates, 0 plain (timber,
// iron, cloth). Everything is laid in metres on the face's own plane, so a wall
// at any angle keeps the same size of stone.
//
// GATE_OPEN (city_stone_gate.gdshader): a gate the road runs through sinks away on the
// camera's side while the hero stands behind it, so he is never lost under the arch.
// What is left shows a level bed of rubble and lime; its shadow keeps the whole gate.
//
// FIRELIT (city_stone_lit.gdshader): the front of a burning house. UV.x says how strongly
// the fire in its rooms lights that spot of the wall, UV.y how thick its soot lies there;
// city_facade.gd bakes both. The stone itself glows warm, so its joints and colours show.
// Original work.

uniform float course_height = 0.44;
uniform float stone_width = 0.74;
uniform vec3 mortar_color : source_color = vec3(0.46, 0.43, 0.37);

#ifdef GATE_OPEN
uniform float focus_distance = 40.0;
// How high the opened part still stands, and the whole gate, metres over its foot.
uniform float cut_above = 0.95;
uniform float gate_height = 14.0;
// Everything beyond this, on the gate's own x, is behind the hero and stays.
uniform float open_from = -1.69;
// Middle of the part that opens (x, z) and how near the hero's line of sight must pass.
uniform vec2 gate_middle = vec2(3.8, 1.0);
uniform float gate_reach = 5.6;

varying vec3 v_obj;

float gate_stands(vec3 at, vec3 cam_pos, mat4 inv_view, mat4 model) {
	if (at.x < open_from) {
		return gate_height;
	}
	// The gate is moved, never turned: its axes are the world's.
	vec3 to_cam = normalize(inv_view[2].xyz);
	vec3 hero = cam_pos - to_cam * focus_distance - model[3].xyz;
	vec2 from = hero.xz - gate_middle;
	vec2 dir = normalize(to_cam.xz);
	float along = clamp(-dot(from, dir), 0.0, gate_height * 1.42);
	float off = length(from + dir * along);
	// The walls break off unevenly, a stone higher here and there, never level like a table.
	vec2 stone = floor(vec2(at.x + at.z, at.x - at.z) / 0.62);
	float broken = cut_above + 0.32 * fract(sin(dot(stone, vec2(12.9, 78.2))) * 4375.5);
	return mix(broken, gate_height, smoothstep(gate_reach, gate_reach + 2.6, off));
}
#endif

#ifdef FIRELIT
uniform vec3 fire_color : source_color = vec3(1.0, 0.5, 0.16);
uniform float fire_energy = 4.2;
#endif

varying vec3 v_world;
varying vec3 v_normal_w;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Metres from p to the edge of a rounded box of half size h (negative inside).
float box_edge(vec2 p, vec2 h, float r) {
	vec2 q = abs(p) - h + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Rubble brought to courses: a course holds stones of uneven length, and some
// are two thin stones or two short ones, so no brick grid ever shows. Returns
// the edge distance in metres (x), a stone id (y) and the slope of its face (zw).
vec4 rubble(vec2 p) {
	p.y += (noise(p * vec2(0.55, 0.3)) - 0.5) * 0.26;
	p += (vec2(noise(p * 5.0), noise(p * 5.0 + 31.0)) - 0.5) * 0.07;
	float row = floor(p.y / course_height);
	float w = stone_width * (0.75 + 0.55 * hash(vec2(row, 4.1)));
	float x = p.x / w + hash(vec2(row, 1.7)) * 9.0;
	float col = floor(x);
	// Uneven joints: each upright joint slides by up to a quarter of a stone.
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
	float cut = hash(vec2(col + 3.0, row * 2.3));
	if (id > 0.58) {
		float y = mix(lo.y, hi.y, 0.36 + 0.28 * cut);
		if (at.y < y) { hi.y = y; } else { lo.y = y; id = fract(id * 7.3); }
	} else if (id < 0.16) {
		float xm = mix(lo.x, hi.x, 0.35 + 0.3 * cut);
		if (at.x < xm) { hi.x = xm; } else { lo.x = xm; id = fract(id * 11.7); }
	}
	vec2 half_size = (hi - lo) * 0.5;
	vec2 c = at - (lo + hi) * 0.5;
	float e = -box_edge(c, half_size, 0.07);
	return vec4(e, id, c / max(half_size, vec2(0.01)));
}

void vertex() {
#ifdef GATE_OPEN
	v_obj = VERTEX;
#endif
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef GATE_OPEN
	float stands = gate_height;
	if (!IN_SHADOW_PASS) {
		stands = gate_stands(v_obj, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, MODEL_MATRIX);
		if (v_obj.y > stands) {
			discard;
		}
	}
#endif
	vec3 n = normalize(v_normal_w);
	// Axes of the face: along it, level, and up it (or the ground axes on tops).
	bool flat_top = abs(n.y) > 0.9;
	vec3 along = flat_top ? vec3(1, 0, 0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 up = flat_top ? vec3(0, 0, -1) : normalize(cross(n, along));
	vec2 p = vec2(dot(v_world, along), dot(v_world, up));
	float pattern = COLOR.a;
	vec3 base = COLOR.rgb;
	float grain = noise(p * 6.0) * 0.55 + noise(p * 19.0) * 0.45;
	float broad = noise(p * 0.32 + 7.0) * 0.65 + noise(p * 0.9 + 3.0) * 0.35;
	vec3 col = base * (0.88 + 0.24 * grain);
	float rough = 0.92;
	vec2 slope = vec2(grain - 0.5) * 0.25;
	if (pattern > 0.3) {
		vec4 s = rubble(p);
		float joint = 1.0 - smoothstep(0.008, 0.04, s.x + (grain - 0.5) * 0.02);
		// Limestone greys, a few brown sandstones and near-black calp among them.
		vec3 stone = base * (0.66 + 0.52 * s.y) * (0.84 + 0.32 * grain);
		stone *= mix(vec3(1.0), vec3(1.16, 0.95, 0.74), step(0.82, fract(s.y * 5.3)) * 0.8);
		stone *= mix(vec3(1.0), vec3(0.62, 0.65, 0.72), step(0.85, fract(s.y * 9.1)) * 0.8);
		vec3 masonry = mix(stone, mix(mortar_color, base, 0.4) * 0.66 * (0.8 + 0.4 * grain), joint);
		// Lime render, whole on some walls and fallen away to the stone on others.
		float skin = 0.0;
		if (pattern < 0.75) {
			skin = smoothstep(0.38, 0.44, broad + (grain - 0.5) * 0.12);
		}
		vec3 render = base * (0.86 + 0.2 * grain) * (0.86 + 0.24 * broad);
		float lip = skin * (1.0 - smoothstep(0.44, 0.52, broad));
		render *= 1.0 - 0.3 * lip;
		col = mix(masonry, render, skin);
		rough = mix(mix(0.8, 0.96, joint), 0.94, skin);
		float bevel = (1.0 - smoothstep(0.02, 0.12, s.x)) * (1.0 - skin);
		slope += s.zw * bevel * 0.34 + (vec2(hash(vec2(s.y, 1.0)), hash(vec2(s.y, 2.0))) - 0.5) * 0.28 * (1.0 - skin);
		// Soot and damp: broad dark patches and thin runs down the face.
		float runs = noise(vec2(p.x * 2.3, p.y * 0.18));
		col *= mix(1.0, 0.5, smoothstep(0.56, 0.86, noise(p * 0.21 + 40.0)) * 0.8);
		col *= 0.8 + 0.28 * runs;
	} else if (pattern > 0.18) {
		// One broken block: its bed lines, a paler weathered side, lichen.
		float beds = mix(noise(p * 4.1 + 3.0), noise(vec2(p.x * 1.3, p.y * 11.0)), step(0.23, pattern));
		col = base * (0.66 + 0.42 * grain) * (0.82 + 0.3 * beds) * (0.75 + 0.5 * broad);
		col = mix(col, col * vec3(1.2, 1.1, 0.8), smoothstep(0.62, 0.74, noise(p * 3.1 + 12.0)) * (pattern < 0.23 ? 0.25 : 0.6));
		rough = 0.9;
		slope += vec2(noise(p * 3.7) - 0.5, beds - 0.5) * 0.45;
	} else if (pattern > 0.05) {
		// Slates in lapped courses, some slipped or gone, lichen on a few.
		float row = floor(p.y / 0.27);
		float x = p.x / 0.31 + hash(vec2(row, 2.0)) * 5.0;
		vec2 f = vec2(fract(x), fract(p.y / 0.27));
		vec2 cell = vec2(floor(x), row);
		float id = hash(cell);
		float gone = step(0.955, hash(cell + 8.0)) + step(0.8, broad) * step(0.5, hash(cell + 3.0));
		float gap = 1.0 - smoothstep(0.0, 0.1, min(f.x, 1.0 - f.x));
		float lap = 1.0 - smoothstep(0.0, 0.2, f.y);
		col = base * (0.7 + 0.75 * id) * (0.85 + 0.3 * grain);
		col = mix(col, col * vec3(1.5, 1.3, 0.85), step(0.86, fract(id * 7.0)) * 0.7);
		col *= 1.0 - 0.55 * max(gap * 0.7, lap);
		col = mix(col, vec3(0.012, 0.01, 0.01), clamp(gone, 0.0, 1.0));
		rough = 0.62 + 0.25 * id;
		slope += vec2((id - 0.5) * 0.16, -0.12);
	}
	// A wall seen almost edge-on squeezes its stones under a pixel, where they turned to
	// flickering stripes: it keeps its colour and lets the pattern go.
	float squeezed = smoothstep(0.045, 0.13, max(length(dFdx(p)), length(dFdy(p))));
	// Dark: such a face rakes the light, so a sunlit strip of it stood on the wall like a sheet.
	col = mix(col, base * (pattern > 0.3 ? 0.2 : 0.74), squeezed);
	slope *= 1.0 - squeezed;
#ifdef GATE_OPEN
	if (!FRONT_FACING) {
		// Looking into the cut: paint what the eye meets at the cut itself, and light it there.
		vec3 eye = normalize(INV_VIEW_MATRIX[2].xyz);
		vec3 bed = v_world + eye * ((stands - v_obj.y) / eye.y);
		vec4 s = rubble(bed.xz);
		col = vec3(0.27, 0.26, 0.25) * (0.6 + 0.6 * s.y);
		col = mix(col, mortar_color * 0.5, 1.0 - smoothstep(0.01, 0.08, s.x));
		col *= 0.75 + 0.5 * noise(bed.xz * 9.0);
		rough = 1.0;
		n = vec3(0.0, 1.0, 0.0);
		slope = vec2(0.0);
		LIGHT_VERTEX = (VIEW_MATRIX * vec4(bed, 1.0)).xyz;
	}
#endif
#ifdef FIRELIT
	// Soot climbs in tongues from the head of an opening; the light breathes with the fire
	// (city_fire.gdshader keeps the same time).
	float tongue = noise(vec2(p.x * 4.6, p.y * 1.3 + 11.0)) * 0.7 + grain * 0.3;
	float soot = smoothstep(0.1, 1.0, UV.y * 1.1 + (tongue - 0.5) * 1.1 * smoothstep(0.0, 0.3, UV.y));
	col *= 1.0 - 0.78 * soot;
	float across = v_world.x + v_world.z * 0.83;
	float breath = 0.88 + 0.12 * sin(TIME * 5.1 + across * 2.0) * sin(TIME * 2.3 + across);
	float reach = UV.x * UV.x * (0.75 + 0.5 * grain);
	EMISSION = (col + 0.012) * fire_color * reach * fire_energy * breath;
#endif
	ALBEDO = col;
	ROUGHNESS = rough;
	// Edge-on, even rough stone mirrors the sky: with no pattern left, that read as a pale
	// flat sheet standing on the wall.
	SPECULAR = 0.35 * (1.0 - squeezed);
	NORMAL = normalize((VIEW_MATRIX * vec4(n + along * slope.x + up * slope.y, 0.0)).xyz);
}
