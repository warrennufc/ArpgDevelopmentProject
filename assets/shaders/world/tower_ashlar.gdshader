shader_type spatial;
// Emberfall tower ashlar (World & Levels, the Wrack Mother's lair): the dead lighthouse.
// Squared limestone laid in level courses round a drum, so the courses are measured along
// the curve of the wall itself and never slide where the wall turns away. Vertex colour is
// the tone the level generator baked in (the tide marks), vertex alpha 1 the dressed face
// and less the torn core behind it. Expects the tower's axis at the mesh's own origin.
// Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform float drum = 10.0; // metres from the axis to the face, for the length of a stone
uniform float course = 0.43;
uniform vec3 lime_color : source_color = vec3(0.5, 0.49, 0.44);
uniform vec3 algae_color : source_color = vec3(0.13, 0.15, 0.08);

varying vec3 v_obj;
varying vec3 v_up_w;

void vertex() {
	v_obj = VERTEX;
	v_up_w = NORMAL;
}

void fragment() {
	vec3 round_way = normalize(vec3(-v_obj.z, 0.0, v_obj.x));
	vec2 p = vec2(atan(v_obj.z, v_obj.x) * drum, v_obj.y);
	float fine = noise(p * 9.0) * 0.6 + noise(p * 24.0) * 0.4;
	float broad = noise(p * vec2(0.22, 0.3) + 4.0) * 0.65 + noise(p * 0.8 + 9.0) * 0.35;
	// How many stones one pixel spans: where the wall turns edge-on the joints melt away.
	float melt = smoothstep(0.55, 0.15, length(fwidth(v_obj.xz)) * 6.0 * (1.0 - abs(NORMAL.z)));
	vec3 col = COLOR.rgb * (0.84 + 0.3 * fine) * (0.78 + 0.42 * broad);
	vec3 n = NORMAL;
	float rough = 0.78;
	if (COLOR.a > 0.6) {
		float y = p.y + (noise(p * vec2(0.5, 0.2)) - 0.5) * 0.05;
		float row = floor(y / course);
		float wide = 0.7 + 0.55 * hash(vec2(row, 3.0));
		// Masons never keep one length: every joint is off the even step.
		float x = p.x / wide + 0.3 * sin(p.x * 1.1 + row * 2.3) + hash(vec2(row, 7.0)) * 5.0;
		float stone = floor(x);
		vec2 in_stone = vec2(fract(x) * wide, y - row * course);
		vec2 half_size = vec2(wide, course) * 0.5;
		vec2 away = half_size - abs(in_stone - half_size) + (fine - 0.5) * 0.03;
		float rim = min(away.x, away.y);
		float id = hash(vec2(stone, row + 11.0));
		float joint = smoothstep(0.034, 0.012, rim) * melt;
		float arris = smoothstep(0.1, 0.02, rim) * melt;
		col *= mix(1.0, 0.74 + 0.5 * id, melt * 0.85);
		col *= mix(vec3(1.0), vec3(1.12, 1.0, 0.84), step(0.76, fract(id * 7.7)) * 0.6 * melt);
		// Harling left from when the monks kept the tower white, seen from ships.
		float harl = smoothstep(0.56, 0.68, broad + (fine - 0.5) * 0.16) * smoothstep(2.0, 4.5, p.y);
		// A stone lost here and there, its socket black.
		float lost = step(0.994, id) * (1.0 - harl);
		col *= 1.0 - 0.8 * lost;
		col = mix(col, vec3(0.045), joint * 0.6);
		col = mix(col, lime_color * (0.6 + 0.3 * fine) * (1.0 - 0.25 * joint), harl * 0.7);
		// Rain runs: long streaks under every ledge.
		float runs = noise(vec2(p.x * 2.3, p.y * 0.16)) * 0.7 + noise(vec2(p.x * 7.0, p.y * 0.3)) * 0.3;
		col *= 0.74 + 0.44 * runs;
		col = mix(col, algae_color * (0.6 + 0.7 * fine), smoothstep(0.55, 0.75, noise(p * vec2(1.3, 0.13) + 30.0) * 0.75 + fine * 0.25) * 0.55);
		vec2 fall = (in_stone - half_size) / half_size * arris * 0.3 * (1.0 - harl * 0.7);
		vec3 lean = round_way * (fall.x + (id - 0.5) * 0.12 * melt) + vec3(0.0, fall.y, 0.0);
		n = normalize(n + (VIEW_MATRIX * MODEL_MATRIX * vec4(lean, 0.0)).xyz);
		rough = mix(0.7, 0.92, harl);
	} else {
		// The torn core: rubble and lime thrown in between two dressed skins.
		vec2 q = abs(v_up_w.y) > 0.7 ? v_obj.xz : vec2(length(v_obj.xz), v_obj.y);
		q += (vec2(noise(q * 2.0), noise(q * 2.0 + 7.0)) - 0.5) * 0.4;
		vec2 cell = floor(q * 2.6);
		float best = 9.0;
		float next = 9.0;
		vec2 own = vec2(0.0);
		vec2 to_own = vec2(0.0);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 id = cell + vec2(float(i), float(j));
				vec2 way = id + 0.2 + 0.6 * vec2(hash(id + 2.0), hash(id + 6.0)) - q * 2.6;
				float d = length(way);
				if (d < best) {
					next = best;
					best = d;
					own = id;
					to_own = way;
				} else {
					next = min(next, d);
				}
			}
		}
		float mortar = smoothstep(0.22, 0.05, next - best);
		col *= 0.6 + 0.75 * hash(own + 4.0);
		col = mix(col, lime_color * (0.35 + 0.3 * fine), mortar * 0.7);
		vec3 lean = vec3(-to_own.x, 0.4 - best, -to_own.y) * 0.8 * (1.0 - mortar);
		n = normalize(n + (VIEW_MATRIX * vec4(lean, 0.0)).xyz * 0.6);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	NORMAL = n;
}
