// Emberfall masonry section (World & Levels): how high a wall that opens before the
// hero still stands, metres above its own foot. Included by the stone and by the lit
// panes set in it, so both go together. Include cutaway.gdshaderinc first. Original
// work.
//
// A wall opens along a line (section_line): level at cut_above in front of the hero,
// and past the opening it climbs back, uneven, as a ruin does. The town stone breaks
// it stone by stone along that line: its faces keep or drop whole stones, and its core
// is stepped blocks with real tops and sides (broken_core). section_height is the older
// cut in whole columns, still used by the mine's rock and iron.
//
// A gate the road runs through (gate_half.x > 0) is one thing, so it opens as one:
// a level cut sinks through the whole tower as the hero comes near. On the far side
// of the passage it stops at gate_far, which keeps the wall behind the hero.

uniform float cut_above = 1.15;
uniform vec2 open_radius = vec2(10.0, 7.5);
uniform float stone_column = 0.58;
uniform float stone_course = 0.29;

// Half width and half depth of the gate, on its own axes. 0: an ordinary wall.
instance uniform vec2 gate_half = vec2(0.0);
instance uniform float gate_height = 0.0;
// Half the width of the way through, and where the cut stops on its far side (-x).
instance uniform float gate_way = 0.0;
instance uniform float gate_far = 0.0;

float section_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// How far the gate has opened for the hero: 0 whole, 1 down to its lowest.
float gate_open(vec3 hero, vec3 to_cam) {
	// The tower hides whatever stands within its shadow line, away from the camera.
	vec2 dir = normalize(to_cam.xz);
	float reach = gate_height * 1.42;
	float along = clamp(dot(-hero.xz, dir), 0.0, reach);
	float off = length(hero.xz + dir * along);
	float wide = length(gate_half);
	return 1.0 - smoothstep(wide, wide + 3.0, off);
}

float gate_section(vec3 at, vec3 hero, vec3 to_cam) {
	float open = gate_open(hero, to_cam);
	float low = cut_above;
	if (at.x < 0.35 - gate_way) {
		low = mix(gate_far, cut_above, smoothstep(-0.25, 1.25, -gate_way - hero.x));
	}
	return mix(gate_height, low, open);
}

// True in the thickness of an open gate's walls, where the backs of its dressed
// stones would show through the cut.
bool section_core(vec3 at, float stands) {
	vec2 a = abs(at.xz);
	return gate_half.x > 0.0 && stands < gate_height - 0.1 && a.x > gate_way + 0.03
			&& a.x < gate_half.x - 0.03 && a.y < gate_half.y - 0.03;
}

// The far walls and corner stones of an open gate stand behind the bed of its cut. The
// line of sight from such a stone up to the cut comes out through the bed, so the eye
// meets the bed there and the stone is painted as bed. Drawn as stones they made pale
// lines on the cut; left out altogether they tore a hole in it.
bool section_under_bed(vec3 at, float stands, vec3 cam_pos, mat4 inv_view, mat4 model) {
	if (gate_half.x <= 0.0 || stands > gate_height - 0.1) {
		return false;
	}
	mat3 to_gate = transpose(mat3(model));
	vec3 to_cam = to_gate * normalize(inv_view[2].xyz);
	vec3 hero = to_gate * (cam_pos - model[3].xyz) - to_cam * focus_distance;
	// The near side sinks faster than the far one. Until it drops past the vault's crown
	// the way is still roofed over, and the bed runs right across it.
	bool roofed = mix(gate_height, cut_above, gate_open(hero, to_cam)) > gate_far;
	if (!roofed && abs(at.x) < gate_way + 0.03) {
		return false;  // the passage's own walls
	}
	vec2 out_at = at.xz + to_cam.xz * (stands - at.y) / to_cam.y;
	// Once the way is open, the far bed ends 0.35 out from the passage wall (gate_section)
	// and the eye meets the back of the vault's haunch, 0.72 below gate_far, beyond that.
	bool on_bed = roofed || at.x > 0.0 || out_at.x < 0.35 - gate_way + max(stands - gate_far + 0.72, 0.0);
	return on_bed && all(lessThan(abs(out_at), gate_half + 0.02));
}

float section_height(vec3 at, vec3 cam_pos, mat4 inv_view, mat4 model) {
	vec3 cam_dir = -normalize(inv_view[2].xyz);
	vec3 hero = cam_pos + cam_dir * focus_distance;
	mat3 turn = mat3(model);
	if (gate_half.x > 0.0) {
		// Pieces are only turned and moved, never scaled: the transpose undoes the turn.
		return gate_section(at, transpose(turn) * (hero - model[3].xyz), transpose(turn) * -cam_dir);
	}
	vec2 column = floor(at.xz / stone_column);
	vec2 middle = (column + 0.5) * stone_column;
	vec3 d = (model * vec4(middle.x, cut_above, middle.y, 1.0)).xyz - hero;
	vec2 s = vec2(dot(d, inv_view[0].xyz), dot(d, inv_view[1].xyz));
	float aside = (length(s / open_radius) - 1.0) * open_radius.y;
	float behind = dot(d, cam_dir) + 1.0;
	float clear = max(aside, behind);
	if (clear <= 0.0) {
		return cut_above;
	}
	return cut_above + floor(clear * 1.3 / stone_course + section_hash(column) * 1.6) * stone_course;
}

// --- a wall broken stone by stone -----------------------------------------------------

float section_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(section_hash(i), section_hash(i + vec2(1.0, 0.0)), f.x),
			mix(section_hash(i + vec2(0.0, 1.0)), section_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// x: how high the wall still stands at a spot of its plan, y: 0 on the level cut,
// 1 where it climbs back.
vec2 section_line(vec2 at, vec3 hero, mat4 inv_view, mat4 model) {
	vec3 d = (model * vec4(at.x, cut_above, at.y, 1.0)).xyz - hero;
	vec2 s = vec2(dot(d, inv_view[0].xyz), dot(d, inv_view[1].xyz));
	float aside = (length(s / open_radius) - 1.0) * open_radius.y;
	float clear = max(aside, 1.0 - dot(d, inv_view[2].xyz));
	float climbs = smoothstep(0.0, 0.8, clear);
	float torn = (section_noise(at * 0.62) - 0.5) * 1.2 + (section_noise(at * 1.9 + 7.0) - 0.5) * 0.5;
	return vec2(cut_above + max(clear * 1.3 + torn * climbs, 0.0), climbs);
}

// The core is what the masons threw in between the two faces: big blocks, and where a
// block was too short, two or four smaller ones packed in its place. Blocks lie in rows of
// uneven depth, each row pushed along.
struct CoreStone {
	vec2 middle;
	vec2 size;
	float id;
};

const float CORE_ROW = 0.5;
const float CORE_STEP = 0.06;
const float CORE_REACH = 1.9;

float core_row_edge(float row) {
	return (row + (section_hash(vec2(row, 5.9)) - 0.5) * 0.36) * CORE_ROW;
}

CoreStone core_stone(vec2 at) {
	float row = floor(at.y / CORE_ROW);
	if (at.y < core_row_edge(row)) {
		row -= 1.0;
	} else if (at.y >= core_row_edge(row + 1.0)) {
		row += 1.0;
	}
	vec2 rows = vec2(core_row_edge(row), core_row_edge(row + 1.0));
	float push = section_hash(vec2(row, 3.7));
	float wide = mix(0.5, 0.86, section_hash(vec2(row, 8.3)));
	float col = floor(at.x / wide + push);
	vec2 size = vec2(wide, rows.y - rows.x);
	vec2 low = vec2((col - push) * wide, rows.x);
	float id = section_hash(vec2(col, row + 11.0));
	float broken = section_hash(vec2(col + 4.0, row * 1.7 + 2.0));
	// Under a third stay whole, some split one way, the rest into four.
	vec2 split = low + size * (0.36 + 0.28 * vec2(section_hash(vec2(col, row + 23.0)), section_hash(vec2(col, row + 37.0))));
	if (broken > 0.3) {
		bool far = at.x > split.x;
		size.x = far ? low.x + size.x - split.x : split.x - low.x;
		low.x = far ? split.x : low.x;
		id = fract(id * 5.7 + (far ? 0.37 : 0.0));
	}
	if (broken > 0.62) {
		bool far = at.y > split.y;
		size.y = far ? low.y + size.y - split.y : split.y - low.y;
		low.y = far ? split.y : low.y;
		id = fract(id * 3.3 + (far ? 0.59 : 0.0));
	}
	return CoreStone(low + size * 0.5, size, id);
}

float core_top(CoreStone stone, vec3 hero, mat4 inv_view, mat4 model) {
	vec2 line = section_line(stone.middle, hero, inv_view, model);
	float level = cut_above - 0.1 * stone.id;
	float course = (floor(line.x / stone_course + stone.id * 0.9) - 0.35) * stone_course;
	return mix(level, max(course, level), step(0.35, line.y));
}

// What the eye meets on its way into a broken wall, to the back of it at `at`. Returns
// metres back toward the eye, or -1 if nothing stands there. stone: the one it meets.
// side: 0 on its top, else the way its struck side looks.
float broken_core(vec3 at, vec3 to_eye, vec3 hero, mat4 inv_view, mat4 model, out CoreStone stone, out vec2 side) {
	// Up the sight line until it is clear of the highest stone, without ever overshooting...
	// (Where the wall climbs as steeply as the sight line there is no such place: a wall
	// is not thicker than CORE_REACH, so it need look no further than that.)
	float most = max(cut_above + 0.3 - at.y, 0.0) / to_eye.y + CORE_REACH;
	float t = 0.0;
	for (int i = 0; i < 9; i++) {
		vec3 p = at + to_eye * t;
		float gap = section_line(p.xz, hero, inv_view, model).x + 0.3 - p.y;
		if (gap < 0.03) {
			break;
		}
		t = min(t + gap * 0.61, most);
	}
	// ...then down again to the first stone in its way, and back to where it meets it.
	float stride = max(min(t, CORE_REACH) / 17.0, CORE_STEP);
	side = vec2(0.0);
	stone = core_stone((at + to_eye * t).xz);
	for (int i = 0; i < 18; i++) {
		vec3 p = at + to_eye * t;
		CoreStone here = core_stone(p.xz);
		if (p.y <= core_top(here, hero, inv_view, model)) {
			float under = t;
			float over = t + (i > 0 ? stride : 0.0);
			for (int k = 0; k < 4; k++) {
				float mid = (under + over) * 0.5;
				vec3 q = at + to_eye * mid;
				CoreStone there = core_stone(q.xz);
				if (q.y <= core_top(there, hero, inv_view, model)) {
					under = mid;
					here = there;
				} else {
					over = mid;
					stone = there;
				}
			}
			// From over a lower neighbour it comes in through the side.
			if (i == 0 && t > 0.0) {
				side = vec2(0.0, sign(to_eye.z));  // still under a top: the wall's own face
			} else if (here.middle != stone.middle) {
				vec2 rim = here.size * 0.5 - abs((at + to_eye * under).xz - here.middle);
				side = rim.y < rim.x ? vec2(0.0, sign(to_eye.z)) : vec2(sign(to_eye.x), 0.0);
			}
			stone = here;
			return under;
		}
		stone = here;
		if (t <= 0.0) {
			break;
		}
		t = max(t - stride, 0.0);
	}
	return -1.0;
}
