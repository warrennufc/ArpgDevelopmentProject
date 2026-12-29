// Emberfall town stone (World & Levels, Act 3): the walls, roofs and timber of
// Kilfarrow. The level generator bakes each face's colour into the vertex colour;
// vertex alpha picks the pattern: 1 coursed limestone rubble, 0.6 limewash flaking
// off that rubble, 0.4 stone slates, 0.25 one dressed block, 0.14 thatch, 0 plain
// (timber, cloth, iron). Laid in metres on the face's own plane.
//
// CUT_OPEN (town_stone_open.gdshader): a wall the hero can stand behind, or a gate
// the road runs through, opens like a drawn section while it stands between the
// camera and the hero (section.gdshaderinc). A gate shows a level bed of core stone, a
// wall breaks stone by stone; neither shows its hollow inside. Vertex alpha 0.05 is that
// core. Shadows keep the whole building.
// Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"
#include "res://assets/shaders/world/cutaway.gdshaderinc"

uniform float course_height = 0.29;
uniform float stone_width = 0.55;
uniform vec3 joint_color : source_color = vec3(0.13, 0.12, 0.12);
uniform vec3 moss_color : source_color = vec3(0.16, 0.18, 0.09);
#ifdef CUT_OPEN
#include "res://assets/shaders/world/section.gdshaderinc"
#endif

varying vec3 v_world;
varying vec3 v_normal_w;
varying vec3 v_obj;
varying vec3 v_obj_n;

float box_edge(vec2 p, vec2 h, float r) {
	vec2 q = abs(p) - h + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Stones laid in wandering courses, uneven in length, some split in two.
// x: metres to the joint, y: stone id, zw: place on the stone's face. middle: the
// stone's middle, the same all over it.
vec4 rubble_at(vec2 p, out vec2 middle) {
	p.y += (noise(p * vec2(0.6, 0.35)) - 0.5) * 0.24;
	p += (vec2(noise(p * 6.0), noise(p * 6.0 + 31.0)) - 0.5) * 0.08;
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
	middle = (lo + hi) * 0.5;
	vec2 c = at - middle;
	middle.x -= hash(vec2(row, 1.7)) * 9.0 * w;  // back from the row's own shift
	return vec4(-box_edge(c, half_size, 0.08), id, c / max(half_size, vec2(0.01)));
}

vec4 rubble(vec2 p) {
	vec2 middle;
	return rubble_at(p, middle);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj = VERTEX;
	v_obj_n = NORMAL;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef CUT_OPEN
	float stands = 0.0;
	bool under_bed = false;
	bool gate = gate_half.x > 0.0;
	mat3 to_obj = transpose(mat3(MODEL_MATRIX));
	vec3 hero = CAMERA_POSITION_WORLD - normalize(INV_VIEW_MATRIX[2].xyz) * focus_distance;
	if (!IN_SHADOW_PASS && gate) {
		stands = section_height(v_obj, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, MODEL_MATRIX);
		if (v_obj.y > stands || (section_core(v_obj, stands) && COLOR.a > 0.08)) {
			discard;
		}
		under_bed = section_under_bed(v_obj, stands, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, MODEL_MATRIX);
	}
#endif
	// A face seen almost edge-on can be sampled far outside itself, where every
	// number is wild; one such pixel blooms into a white disc.
	vec3 off = abs(v_world - (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	if (!(max(off.x, max(off.y, off.z)) < 0.5) || !(dot(v_normal_w, v_normal_w) > 0.25) || !(abs(v_obj.y) < 200.0)) {
		discard;
	}
	vec3 n = normalize(v_normal_w);
	bool flat_top = abs(n.y) > 0.93;
	vec3 along = flat_top ? vec3(1, 0, 0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 up = flat_top ? vec3(0, 0, -1) : normalize(cross(n, along));
	vec2 p = vec2(dot(v_world, along), dot(v_world, up));
	// Clamped: at a sliver's edge multisampling reads the colour outside the face, and
	// one wild pixel blooms into a white disc.
	vec4 paint = clamp(COLOR, 0.0, 1.0);
	float pattern = paint.a;
	bool thatch = pattern > 0.11 && pattern < 0.18;
	if (thatch) {
		// Straw runs down the slope on the building's own axes, never swirling.
		p = abs(v_obj_n.x) > abs(v_obj_n.z) ? vec2(v_obj.z, v_obj.y * 1.35) : vec2(v_obj.x, v_obj.y * 1.35);
	}
#ifdef CUT_OPEN
	if (!IN_SHADOW_PASS && !gate) {
		// A face of laid stone keeps or drops each of its stones whole; the rest is sawn.
		vec3 middle = v_obj;
		if (pattern > 0.5 && !flat_top) {
			vec2 m;
			rubble_at(p, m);
			middle += to_obj * (along * (m.x - p.x) + up * (m.y - p.y));
		}
		stands = section_line(middle.xz, hero, INV_VIEW_MATRIX, MODEL_MATRIX).x;
		if (pattern > 0.18 && pattern < 0.32) {
			// Dressed jambs and quoins stand no higher than the core they are bonded into.
			stands = core_top(core_stone(v_obj.xz), hero, INV_VIEW_MATRIX, MODEL_MATRIX);
		}
		if (middle.y > stands) {
			discard;
		}
	}
#endif
	vec3 base = paint.rgb;
	float grain = noise(p * 7.0) * 0.55 + noise(p * 21.0) * 0.45;
	float broad = noise(p * 0.35 + 7.0) * 0.65 + noise(p * 1.0 + 3.0) * 0.35;
	vec3 col = base * (0.86 + 0.28 * grain);
	float rough = 0.85;
	vec2 slope = vec2(grain - 0.5) * 0.22;
	if (pattern > 0.5) {
		vec4 s = rubble(p);
		float joint = 1.0 - smoothstep(0.004, 0.04, s.x + (grain - 0.5) * 0.02);
		bool washed = pattern < 0.8;
		vec3 bare = washed ? vec3(0.3, 0.285, 0.275) : base;
		// Limestone: pale grey, some stones warm, some blue, none far from the next.
		vec3 stone = bare * (0.74 + 0.42 * s.y) * (0.82 + 0.36 * grain);
		stone *= mix(vec3(1.0), vec3(1.12, 0.99, 0.86), step(0.74, fract(s.y * 5.3)) * 0.8);
		stone *= mix(vec3(1.0), vec3(0.74, 0.78, 0.88), step(0.8, fract(s.y * 9.1)) * 0.8);
		stone = mix(stone, vec3(0.4, 0.4, 0.36), smoothstep(0.72, 0.84, noise(p * 4.3 + s.y * 9.0)) * 0.4);
		vec3 wall = mix(stone, mix(joint_color, bare, 0.35), joint * 0.8);
		float skin = 0.0;
		if (washed) {
			// Limewash, coat on coat: gone at the foot, under the eaves' drip and in
			// patches; the stones only swell through it.
			float foot = smoothstep(0.1, 1.1, v_obj.y + (broad - 0.5) * 1.3);
			skin = smoothstep(0.3, 0.38, broad + (grain - 0.5) * 0.2 + (foot - 1.0) * 0.4);
			vec3 lime = base * (0.88 + 0.16 * grain) * (0.8 + 0.34 * broad);
			// Brushed on by the armful, coat over coat: the strokes cross, thin coats let
			// the bed joints ghost through, and old hairlines run down from the eaves.
			float brush = noise(vec2(p.x * 2.2 + p.y * 1.4, p.y * 13.0)) * 0.5 + noise(vec2(p.x * 14.0 - p.y * 3.0, p.y * 2.6)) * 0.5;
			float coats = smoothstep(0.4, 0.62, noise(p * vec2(0.8, 1.1) + 55.0));
			lime *= (0.84 + 0.32 * brush) * mix(0.8, 1.04, coats);
			lime = mix(lime, lime * vec3(0.8, 0.82, 0.8), smoothstep(0.5, 0.75, noise(p * vec2(1.6, 0.5) + 23.0)) * 0.7);
			float hair = abs(noise(vec2(p.x * 1.15 + (grain - 0.5) * 0.22, p.y * 0.55 + 81.0)) - 0.5);
			lime *= 1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.012, hair)) * step(0.55, noise(p * 0.7 + 90.0));
			lime *= 1.0 - mix(0.26, 0.08, coats) * joint;
			// The torn edge of the wash stands proud and casts a thin line.
			float lip = smoothstep(0.22, 0.32, broad + (grain - 0.5) * 0.2 + (foot - 1.0) * 0.4) - skin;
			wall *= 1.0 - 0.35 * clamp(lip, 0.0, 1.0);
			wall = mix(wall, lime, skin);
		}
		col = wall;
		rough = mix(mix(0.74, 0.95, joint), 0.92, skin);
		float bevel = 1.0 - smoothstep(0.02, 0.1, s.x);
		slope += s.zw * bevel * mix(0.36, 0.17, skin);
		slope += (vec2(hash(vec2(s.y, 1.0)), hash(vec2(s.y, 2.0))) - 0.5) * 0.22 * (1.0 - skin);
		// Rain runs dark down every wall from the eaves.
		float runs = noise(vec2(p.x * 2.9, p.y * 0.18)) * 0.6 + noise(vec2(p.x * 8.0, p.y * 0.4)) * 0.4;
		col *= 0.7 + 0.46 * runs;
		float damp = (1.0 - smoothstep(0.0, 1.0, v_obj.y + (grain - 0.5) * 0.5)) * step(-0.2, v_obj.y);
		col = mix(col, col * vec3(0.55, 0.58, 0.5), damp * 0.8);
		col = mix(col, moss_color * (0.6 + 0.6 * grain), smoothstep(0.62, 0.8, noise(p * 0.8 + 40.0)) * 0.4 * (1.0 - skin * 0.6));
	} else if (pattern > 0.32) {
		float row = floor(p.y / 0.34);
		float x = p.x / 0.4 + hash(vec2(row, 2.0)) * 5.0;
		vec2 f = vec2(fract(x), fract(p.y / 0.34));
		float id = hash(vec2(floor(x), row));
		float gap = 1.0 - smoothstep(0.0, 0.08, min(f.x, 1.0 - f.x));
		float lap = 1.0 - smoothstep(0.0, 0.2, f.y);
		col = base * (0.66 + 0.68 * id) * (0.82 + 0.36 * grain);
		col = mix(col, moss_color * (0.7 + 0.6 * grain), smoothstep(0.56, 0.74, broad) * 0.55);
		col *= 1.0 - 0.6 * max(gap * 0.8, lap);
		rough = 0.5 + 0.25 * id;
		slope += vec2((id - 0.5) * 0.2, -0.16);
	} else if (pattern > 0.18) {
		col = base * (0.78 + 0.4 * grain) * (0.82 + 0.34 * broad);
		col = mix(col, vec3(0.42, 0.42, 0.37), smoothstep(0.66, 0.9, noise(p * 5.3 + 12.0) * 0.6 + noise(p * 17.0) * 0.4) * 0.45);
		rough = 0.8;
		slope += vec2(noise(p * 3.7) - 0.5, grain - 0.5) * 0.3;
	} else if (thatch) {
		// One thick coat combed down the slope. Rain runs down it in dark streaks, moss
		// sits where it never dries, and the coats beneath show only as broken lines.
		// The strands are finer than a pixel from the game camera; what reads is the
		// locks they lie in, a hand wide and an arm long.
		vec2 q = vec2(p.x + (noise(p * vec2(1.1, 0.5)) - 0.5) * 0.12, p.y);
		float strands = noise(vec2(q.x * 26.0, q.y * 3.4)) * 0.4 + noise(vec2(q.x * 58.0, q.y * 6.0)) * 0.6;
		float locks = noise(vec2(q.x * 9.0, q.y * 1.7 + 17.0));
		float coat_y = p.y + (noise(vec2(p.x * 0.55, 3.0)) - 0.5) * 0.5 + (locks - 0.5) * 0.24 + (strands - 0.5) * 0.12;
		float row = floor(coat_y / 0.92);
		float broken = smoothstep(0.3, 0.62, noise(vec2(p.x * 0.8, row * 3.7)));
		float lap = smoothstep(0.3, 0.0, fract(coat_y / 0.92)) * broken;
		col = base * vec3(1.02, 0.98, 0.9) * (0.4 + 0.66 * strands + 0.5 * locks) * (0.74 + 0.5 * broad);
		col *= 1.0 - 0.2 * lap;
		float run = smoothstep(0.5, 0.8, noise(vec2(p.x * 1.7 + 4.0, p.y * 0.16)));
		col *= 1.0 - 0.34 * run;
		// Old straw goes grey and brown; moss thickens toward the eaves and in the shade.
		float grey = smoothstep(0.35, 0.7, noise(p * vec2(0.9, 0.26) + 31.0) * 0.75 + locks * 0.25);
		col = mix(col, vec3(dot(col, vec3(0.35, 0.45, 0.2))) * vec3(0.86, 0.84, 0.82), grey * 0.45);
		float cushion = noise(p * vec2(1.5, 0.3) + 14.0) * 0.5 + noise(p * vec2(5.0, 0.9)) * 0.3 + noise(p * 9.0) * 0.2;
		float moss = smoothstep(0.5, 0.78, cushion + (locks - 0.5) * 0.12);
		col = mix(col, moss_color * vec3(1.25, 1.2, 1.0) * (0.6 + 0.6 * strands + 0.4 * locks), moss * 0.6);
		// Newer straw drawn into old holes.
		float patch_up = smoothstep(0.72, 0.82, noise(p * vec2(1.3, 0.24) + 60.0) + (locks - 0.5) * 0.1);
		col = mix(col, col * vec3(1.45, 1.36, 1.16), patch_up * 0.32 * (1.0 - moss));
		rough = 0.94;
		slope += vec2((strands - 0.5) * 0.45 + (locks - 0.5) * 0.75, -lap * 0.16);
		slope += (vec2(noise(p * 4.0), noise(p * 4.0 + 8.0)) - 0.5) * 0.5 * moss;
	} else {
		float fibre = noise(vec2(p.x * 3.0, p.y * 24.0)) * 0.5 + noise(vec2(p.x * 24.0, p.y * 3.0)) * 0.5;
		col = base * (0.8 + 0.4 * fibre) * (0.88 + 0.24 * broad);
		rough = 0.8;
	}
	float soak = smoothstep(0.3, 0.9, n.y) * (0.5 + 0.5 * broad) * (thatch ? 0.4 : 1.0);
	col *= 1.0 - 0.16 * soak;
	rough = mix(rough, rough * 0.74, soak);
#ifdef CUT_OPEN
	bool core = paint.a > 0.03 && paint.a < 0.08;
	if (!gate && (!FRONT_FACING || core)) {
		// The eye looks into a broken wall: paint the core stone it meets, and light it there.
		vec3 eye = normalize(INV_VIEW_MATRIX[2].xyz);
		vec4 stone;
		vec2 side;
		float back = broken_core(v_obj, to_obj * eye, hero, INV_VIEW_MATRIX, MODEL_MATRIX, stone, side);
		vec3 there = v_obj + to_obj * eye * max(back, 0.0);
		vec2 q = side.x != 0.0 ? there.zy : there.xy;
		vec2 off_middle = abs(there.xz - stone.xy);
		vec2 rim = vec2(stone.w, CORE_ROW) * 0.5 - off_middle;
		float seam = min(rim.x, rim.y);
		n = side == vec2(0.0) ? vec3(0.0, 1.0, 0.0) : normalize(mat3(MODEL_MATRIX) * vec3(side.x, 0.15, side.y));
		if (back < 0.0 && !core) {
			// Above the core: the back of a facing stone that still stands.
			n = -normalize(v_normal_w);
			q = abs(v_obj_n.x) > abs(v_obj_n.z) ? there.zy : there.xy;
			seam = 0.2;
		} else if (side != vec2(0.0)) {
			// Struck sides show the beds they were laid on.
			float bed = there.y / stone_course + stone.z * 0.4;
			seam = min(fract(bed), 1.0 - fract(bed)) * stone_course;
		} else {
			q = there.xz;
		}
		float dust = noise(q * 9.0 + stone.z * 31.0);
		float lump = noise(q * 3.6 + stone.z * 17.0);
		float chips = noise(q * 26.0) * 0.6 + noise(q * 54.0) * 0.4;
		vec3 broken = vec3(0.24, 0.23, 0.226) * (0.66 + 0.56 * stone.z) * (0.62 + 0.36 * dust + 0.38 * chips);
		broken *= mix(vec3(1.0), vec3(1.14, 1.0, 0.84), step(0.7, fract(stone.z * 7.1)) * 0.8);
		// No two lie level, and little light gets down between them.
		slope = vec2(fract(stone.z * 13.7) - 0.5, fract(stone.z * 29.3) - 0.5) * 0.45;
		broken *= side == vec2(0.0) ? 1.0 : 0.62;
		// Lime and dirt in the joints, moss where the rain has sat.
		float joint = 1.0 - smoothstep(0.01, 0.075, seam + (dust - 0.5) * 0.07 + (chips - 0.5) * 0.04);
		col = mix(broken, vec3(0.12, 0.115, 0.11), joint * 0.75);
		col = mix(col, moss_color * (0.5 + 0.6 * dust), smoothstep(0.6, 0.85, lump) * 0.45 * step(0.5, n.y));
		rough = 1.0;
		slope += (vec2(noise(q * 5.0 + 3.0), lump) - 0.5) * 0.7 + (chips - 0.5) * 0.3;
		along = normalize(abs(n.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : vec3(n.z, 0.0, -n.x));
		up = normalize(cross(n, along));
		// A struck side is lit from a little in front of itself: just behind the wall's face
		// it would lie half in and half out of the face's own shadow, and speckle.
		float lit_from = max(back, 0.0) + (side == vec2(0.0) ? 0.0 : 0.2);
		LIGHT_VERTEX = (VIEW_MATRIX * vec4(v_world + eye * lit_from, 1.0)).xyz;
	} else if (gate && (!FRONT_FACING || core || under_bed)) {
		// Looking into a cut wall: paint what the eye meets at the cut itself, a level
		// bed of lime and rubble, and light it there.
		vec3 eye = -normalize(INV_VIEW_MATRIX[2].xyz);
		vec3 bed = v_world + eye * ((stands - v_obj.y) / eye.y);
		vec4 s = rubble(bed.xz * vec2(1.0, 0.8));
		float lime = 1.0 - smoothstep(0.01, 0.07, s.x);
		float dust = noise(bed.xz * 9.0);
		col = mix(vec3(0.15, 0.145, 0.145) * (0.6 + 0.7 * s.y), vec3(0.2, 0.19, 0.175), lime * 0.6);
		{
			// A tower's wall is two skins of laid stone with rubble and lime thrown between.
			vec3 there = v_obj + (transpose(mat3(MODEL_MATRIX)) * eye) * ((stands - v_obj.y) / eye.y);
			vec2 in_from = gate_half - abs(there.xz);
			float skin = min(in_from.x, in_from.y);
			float laid = 1.0 - smoothstep(0.5, 0.56, skin + (noise(bed.xz * 5.0) - 0.5) * 0.12);
			vec2 q = in_from.x < in_from.y ? there.zx : there.xz;
			q = vec2(q.x / 0.62 + hash(vec2(sign(q.y), 3.0)), skin);
			float block = hash(vec2(floor(q.x), sign(there.x) + sign(there.z) * 2.0));
			float seam = 1.0 - smoothstep(0.02, 0.07, min(fract(q.x), 1.0 - fract(q.x)));
			vec3 dressed = vec3(0.27, 0.255, 0.24) * (0.75 + 0.5 * block) * (1.0 - 0.45 * seam);
			float gap = smoothstep(0.42, 0.5, skin) * laid;
			col = mix(col, dressed * (1.0 - 0.5 * gap), laid);
		}
		col *= 0.75 + 0.5 * dust;
		rough = 1.0;
		n = vec3(0.0, 1.0, 0.0);
		slope = vec2(0.0);
		LIGHT_VERTEX = (VIEW_MATRIX * vec4(bed, 1.0)).xyz;
	}
#endif
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.1, 1.0);
	SPECULAR = 0.28;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + along * slope.x + up * slope.y, 0.0)).xyz);
}
