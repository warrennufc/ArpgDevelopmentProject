// Emberfall masonry section (World & Levels): how high a wall that opens before the
// hero still stands, metres above its own foot. Included by the stone and by the lit
// panes set in it, so both go together. Include cutaway.gdshaderinc first. Original
// work.
//
// A wall opens in whole columns of stone. Each column asks where its foot stands
// from the hero: in front of the hero it drops to cut_above, and past the opening it
// climbs back course by course, like masonry left toothed for the next season.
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

float gate_section(vec3 at, vec3 hero, vec3 to_cam) {
	// The tower hides whatever stands within its shadow line, away from the camera.
	vec2 dir = normalize(to_cam.xz);
	float reach = gate_height * 1.42;
	float along = clamp(dot(-hero.xz, dir), 0.0, reach);
	float off = length(hero.xz + dir * along);
	float wide = length(gate_half);
	float open = 1.0 - smoothstep(wide, wide + 3.0, off);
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

// Corner stones stand a finger proud of an open gate's walls. Those on its far sides
// drew pale lines on the core, so follow the line of sight from the stone up to the
// cut: where it comes out through the bed, the stone is behind the gate, not on it.
bool section_seen_through(vec3 at, float stands, mat4 inv_view, mat4 model) {
	// The passage's own walls stay: the cut is lower on their near side than this counts.
	if (gate_half.x <= 0.0 || stands > gate_height - 0.1 || abs(at.x) < gate_way + 0.03) {
		return false;
	}
	vec3 to_cam = transpose(mat3(model)) * normalize(inv_view[2].xyz);
	vec2 out_at = at.xz + to_cam.xz * (stands - at.y) / to_cam.y;
	// Counted toward the camera, so the far sides are the negative ones.
	vec2 near = out_at * sign(to_cam.xz);
	return abs(out_at.x) > gate_way + 0.03 && all(lessThan(near, gate_half))
			&& all(greaterThan(near, -gate_half - 0.5));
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
