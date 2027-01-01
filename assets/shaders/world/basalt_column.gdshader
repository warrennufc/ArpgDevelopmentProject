shader_type spatial;
// Emberfall basalt columns (World & Levels, Act 1): standing
// uneven columns, many merged into one mesh (`merged`), and loose drums. Every column takes its own
// tone, drum joints and stains from where it stands, so a cliff of them never
// repeats: weed and barnacles where the tide reaches, seep lines and pale
// lichen above it, bird lime and thrift on the tops. The tops are kept calm and
// a step darker than the walkable floor, their growth in patches many columns
// across, so a bank reads as one mass and never as camouflage. COLOR.r is 1 on the top
// face; UV.x runs from a cap's middle to its rim, or across a side from arris to
// arris, so edges wear pale. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform vec3 rock_color : source_color = vec3(0.31, 0.315, 0.32);
uniform vec3 warm_color : source_color = vec3(0.4, 0.355, 0.295);
uniform float tide = 1.1;
uniform float moss_share = 0.42; // how much of the high tops carries thrift and moss
uniform bool merged = false; // many columns in one mesh: COLOR.g is each one's id, UV.y its top
uniform float hoar_share = 0.4; // how grey the lichen turns the faces
uniform float cap_value = 0.68; // brightness of the tops beside the sides

varying vec3 v_world;
varying vec3 v_normal_w;
varying float v_id;
varying float v_top;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_id = hash(floor(MODEL_MATRIX[3].xz * 7.0));
	v_top = MODEL_MATRIX[3].y;
	if (merged) {
		v_id = COLOR.g;
		v_top = UV.y;
	}
}

void fragment() {
	vec3 n = normalize(v_normal_w);
	float cap = COLOR.r;
	vec3 along = normalize(vec3(n.z, 0.0, -n.x) + vec3(1e-4, 0.0, 0.0));
	vec2 p = cap > 0.5 ? v_world.xz : vec2(dot(v_world, along) + v_id * 40.0, v_world.y);
	float grain = noise(p * 7.0) * 0.55 + noise(p * 21.0) * 0.45;
	float broad = fbm(v_world.xz * 0.12 + 3.0);
	float up = v_world.y;
	vec3 base = mix(rock_color, warm_color, smoothstep(0.55, 0.95, fract(v_id * 7.7)) * 0.8);
	float own = mix(0.72 + 0.5 * v_id, 0.88 + 0.22 * v_id, cap);
	vec3 col = base * own * mix(0.76 + 0.48 * grain, 0.86 + 0.28 * grain, cap) * (0.7 + 0.6 * broad);
	vec2 slope = vec2(noise(p * 3.7) - 0.5, noise(p * 3.7 + 9.0) - 0.5) * 0.35;
	float rough = 0.78;
	if (cap < 0.5) {
		// The column broke into drums as it cooled, each at its own heights.
		float y = up * (0.55 + 0.35 * fract(v_id * 3.3)) + v_id * 9.0 + (grain - 0.5) * 0.07;
		float drum = abs(fract(y) - 0.5);
		float knock = hash(vec2(floor(y + 0.5), v_id * 50.0));
		col *= 1.0 - 0.6 * smoothstep(0.045, 0.0, drum) * step(0.35, hash(vec2(floor(y), v_id * 31.0)));
		col *= 0.84 + 0.3 * knock;
		slope.y += (fract(y) - 0.5) * 0.3;
		// Seep lines, dark and glossy, and pale runs of bird lime under the ledges.
		float seep = smoothstep(0.62, 0.8, noise(vec2(p.x * 2.1, up * 0.07 + v_id * 5.0)));
		col *= 1.0 - 0.45 * seep;
		rough -= 0.25 * seep;
		float lime = smoothstep(0.55, 0.95, noise(vec2(p.x * 5.0, up * 0.35)) + (grain - 0.5) * 0.5) * smoothstep(1.7, 0.1, v_top - up) * step(0.62, fract(v_id * 5.1));
		col = mix(col, vec3(0.5, 0.5, 0.46), lime * 0.34 * smoothstep(2.0, 5.0, v_top));
		// Darker into the crack between columns and toward the foot.
		col *= 0.82 + 0.18 * smoothstep(-0.4, 3.2, up);
		// The arrises have weathered pale; hoary lichen greys the face above the spray.
		float arris = min(UV.x, 1.0 - UV.x);
		col *= 1.0 + 0.45 * smoothstep(0.1, 0.02, arris + (grain - 0.5) * 0.06) - 0.12 * smoothstep(0.5, 0.2, arris);
		float hoar = smoothstep(0.4, 0.8, noise(p * vec2(2.6, 0.45) + 21.0) * 0.55 + noise(p * vec2(9.0, 5.0)) * 0.45) * smoothstep(1.6, 3.4, up);
		col = mix(col, vec3(0.4, 0.41, 0.38) * (0.6 + 0.6 * grain), hoar * hoar_share);
		float gold = smoothstep(0.68, 0.76, noise(p * 2.2 + 47.0) * 0.6 + noise(p * 8.0) * 0.4) * smoothstep(1.6, 2.2, up) * smoothstep(7.0, 4.0, up);
		col = mix(col, vec3(0.4, 0.33, 0.13) * (0.6 + 0.6 * grain), gold * 0.35);
	} else {
		// Few, wide patches with crumbling edges, each over many columns.
		float crumble = (noise(p * 2.4 + 5.0) - 0.5) * 0.16 + (grain - 0.5) * 0.1;
		float lichen = smoothstep(0.6, 0.74, noise(p * 0.3 + 12.0) + crumble) * smoothstep(0.9, 2.2, v_top);
		col = mix(col, vec3(0.36, 0.365, 0.33) * (0.75 + 0.4 * grain), lichen * 0.4);
		col *= 1.0 + 0.14 * smoothstep(0.86, 0.96, UV.x + (grain - 0.5) * 0.12);
		float moss = smoothstep(1.06 - moss_share, 1.2 - moss_share, noise(p * 0.24 + 30.0) + crumble) * smoothstep(1.2, 2.6, v_top);
		col = mix(col, vec3(0.17, 0.155, 0.085) * (0.7 + 0.6 * grain), moss * 0.75);
		col *= cap_value;
		rough = mix(0.5, 0.85, max(lichen, moss));
	}
	// Barnacle band over the weed line.
	float line = up + (broad - 0.5) * 0.8 + (grain - 0.5) * 0.3;
	float barn = smoothstep(tide - 0.45, tide, line) * smoothstep(tide + 0.75, tide + 0.2, line);
	col = mix(col, vec3(0.44, 0.43, 0.38) * (0.6 + 0.7 * grain), barn * smoothstep(0.4, 0.62, noise(p * 11.0) * 0.6 + noise(p * 27.0) * 0.4) * mix(0.34, 0.12, cap));
	float weed = 1.0 - smoothstep(tide - 0.75, tide - 0.25, line);
	col = mix(col, vec3(0.055, 0.05, 0.02) * (0.6 + 1.2 * grain), weed * 0.8);
	rough = mix(rough, 0.42, weed);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.32;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + along * slope.x + (cap > 0.5 ? vec3(0, 0, 1) : vec3(0, 1, 0)) * slope.y, 0.0)).xyz);
}
