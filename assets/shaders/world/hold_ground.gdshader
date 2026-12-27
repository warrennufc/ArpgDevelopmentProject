shader_type spatial;
// Emberfall hold ground (World & Levels, Act 2): the ledge Dunkeel stands on.
// The level generator bakes how much of each thing lies at a point: vertex
// colour r snow, g trodden slush, b ore dust and soot, a wet; UV2.x paving, UV2.y
// the way people walk, spread with crushed white spar from the mine's tips so a
// dark figure shows on it.
// This shader gives each its own edge and grain. Original work.

#include "res://assets/shaders/world/hold_common.gdshaderinc"

uniform vec3 snow_color : source_color = vec3(0.7, 0.75, 0.84);
uniform vec3 slush_color : source_color = vec3(0.55, 0.555, 0.58);
uniform vec3 mud_color : source_color = vec3(0.25, 0.205, 0.175);
uniform vec3 stone_color : source_color = vec3(0.42, 0.395, 0.385);
uniform vec3 dust_color : source_color = vec3(0.27, 0.25, 0.265);
uniform vec3 spar_color : source_color = vec3(0.65, 0.605, 0.575);

varying vec3 v_world;
varying vec3 v_nrm;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 q = vec2(p.x - p.y, p.x + p.y) * 0.7071;
	float big = fbm(p * 0.35);
	float mid = fbm(p * 1.3 + 5.0);
	float fine = fbm(p * 4.5 + 11.0);
	float grit = noise(p * 17.0);
	// Trodden ground: frozen mud with stones showing through.
	vec3 col = mix(mud_color, mud_color * 1.7, mid) * (0.75 + 0.5 * fine);
	float rough = 0.9;
	vec2 slope = vec2(fine - 0.5, grit - 0.5) * 0.35;
	float pebble = smoothstep(0.76, 0.84, noise(p * 6.3 + 40.0));
	col = mix(col, stone_color * (0.6 + 0.7 * grit), pebble * 0.7);
	// Crushed spar trodden into the mud: thin where few boots go, thick underfoot,
	// with whiter chips and darker hollows.
	float way = smoothstep(0.25, 0.7, UV2.y + (mid - 0.5) * 0.55 + (fine - 0.5) * 0.2);
	vec3 spar = spar_color * (0.72 + 0.34 * mid) * (0.8 + 0.36 * grit);
	spar = mix(spar, spar_color * 1.22, smoothstep(0.8, 0.88, noise(p * 11.0 + 70.0)) * 0.6);
	spar = mix(spar, mud_color * 1.5, smoothstep(0.6, 0.78, fbm(p * 2.2 + 50.0)) * 0.45);
	col = mix(col, spar, way);
	// Paving: big worn flags, some missing.
	vec4 s = masonry(q + 3.0, 0.62, 0.95);
	float laid = smoothstep(0.42, 0.52, UV2.x + (mid - 0.5) * 0.7) * step(0.12, s.y);
	float joint = 1.0 - smoothstep(0.015, 0.06, s.x + (grit - 0.5) * 0.03);
	vec3 flag = stone_color * mix(1.0, 1.95, way) * mix(0.62 + 0.6 * s.y, 0.8 + 0.32 * s.y, way) * (0.78 + 0.44 * fine);
	flag *= mix(vec3(1.0), vec3(1.14, 0.98, 0.9), step(0.6, fract(s.y * 5.3)));
	flag = mix(flag, mix(mud_color * 0.6, mud_color * 1.5, way), joint);
	col = mix(col, flag, laid);
	rough = mix(rough, mix(0.62, 0.92, joint), laid);
	slope = mix(slope, s.zw * (1.0 - smoothstep(0.02, 0.14, s.x)) * 0.3 + (vec2(hash(vec2(s.y, 1.0)), hash(vec2(s.y, 2.0))) - 0.5) * 0.12, laid);
	// Ore dust and soot trodden in.
	float dust = smoothstep(0.3, 0.7, COLOR.b + (mid - 0.5) * 0.6);
	// Where people walk it shows only in streaks, dropped along the haul.
	float streak = smoothstep(0.5, 0.72, fbm(vec2(q.x * 0.45, q.y * 1.7) + 21.0));
	col = mix(col, dust_color * (0.7 + 0.8 * grit), dust * mix(0.7, streak * 0.42, way));
	// Wet and thin ice in the ruts, where lamplight can catch.
	float wet = smoothstep(0.45, 0.75, COLOR.a + (big - 0.5) * 0.8) * (1.0 - laid * 0.35) * (1.0 - way * 0.6);
	col = mix(col, col * 0.62, wet);
	rough = mix(rough, 0.34, wet * 0.85);
	slope *= 1.0 - wet * 0.6;
	// Slush pushed to the sides, then clean snow.
	float slush = smoothstep(0.38, 0.62, COLOR.g + (mid - 0.5) * 0.9 + joint * laid * 0.12);
	col = mix(col, slush_color * (0.75 + 0.5 * fine), slush * 0.8);
	rough = mix(rough, 0.75, slush);
	float cover = smoothstep(0.44, 0.58, COLOR.r + (mid - 0.5) * 0.6 + (fine - 0.5) * 0.25 + joint * laid * 0.1);
	vec3 sn = snow_color * (0.84 + 0.2 * big) * (0.95 + 0.08 * grit);
	col = mix(col, sn, cover);
	rough = mix(rough, 0.92, cover);
	slope = mix(slope, (vec2(mid, fbm(p * 1.3 + 25.0)) - 0.5) * 0.6, cover);
	// The brink breaks to bare rock.
	float steep = 1.0 - normalize(v_nrm).y;
	float face = smoothstep(0.18, 0.34, steep + (mid - 0.5) * 0.16);
	col = mix(col, stone_color * (0.35 + 0.6 * fine), face * (1.0 - way));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.45, wet * (1.0 - cover));
	vec3 n = normalize(v_nrm + vec3(slope.x, 0.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
