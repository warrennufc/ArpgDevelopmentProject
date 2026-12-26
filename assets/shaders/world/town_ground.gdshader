shader_type spatial;
// Emberfall town ground (World & Levels, Act 3): pasture, trodden mud, leaf fall
// and cobbles under Kilfarrow. The level generator bakes the weights: COLOR =
// grass, mud, leaf litter, wetness; UV2 = paving (0 none, 1 whole), soot and ash.
// Rain stands in the hollows and mirrors the lamps. Textures are drawn by
// tools/world/levels/oakwood_textures.py. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform sampler2D litter_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_metres = 7.0;
uniform vec3 grass_tint : source_color = vec3(0.95, 0.92, 0.78);
uniform vec3 stone_color : source_color = vec3(0.38, 0.355, 0.35);
uniform vec3 joint_color : source_color = vec3(0.1, 0.085, 0.075);
uniform float puddle_level = 0.575;
// How much paler than the town's this ground is, so dark things stand out on it.
uniform float lift = 1.0;

varying vec3 v_world;
varying vec3 v_nrm;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Rounded cobbles in rough rows that follow the street. x: distance out from the
// stone's middle (1 at its edge), y: stone id, zw: place on the stone.
vec4 cobble(vec2 p) {
	p += (vec2(noise(p * 0.7), noise(p * 0.7 + 23.0)) - 0.5) * 0.7;
	vec2 size = vec2(0.3, 0.24);
	float row = floor(p.y / size.y);
	float x = p.x / size.x + hash(vec2(row, 3.1));
	vec2 cell = vec2(floor(x), row);
	vec2 f = vec2(fract(x), fract(p.y / size.y)) - 0.5;
	f += (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.16;
	float big = 0.86 + 0.24 * hash(cell + 3.0);
	vec2 e = abs(f) * 2.0 / big;
	float d = pow(pow(e.x, 2.8) + pow(e.y, 2.8), 1.0 / 2.8);
	return vec4(d, hash(cell + 11.0), f * 2.0);
}

void fragment() {
	vec2 p = v_world.xz;
	vec2 uv = mat2(vec2(0.921, 0.391), vec2(-0.391, 0.921)) * p / tile_metres;
	vec4 litter = texture(litter_tex, uv);
	vec4 moss = texture(moss_tex, uv * 1.13 + 0.37);
	vec4 mud = texture(mud_tex, uv * 0.91 + 0.71);
	float big = noise(p * 0.31) * 0.6 + noise(p * 0.83 + 5.0) * 0.4;
	float small = noise(p * 2.7 + 11.0);
	float fine = noise(p * 9.0);
	vec3 w = COLOR.rgb + vec3(big - 0.5, 0.0, 0.5 - big) * 0.5 * step(0.02, COLOR.rgb);
	w += vec3(moss.a, mud.a, litter.a) * 0.55 + (small - 0.5) * vec3(0.3, 0.0, 0.3);
	float top = max(w.r, max(w.g, w.b)) - 0.22;
	w = max(w - top, 0.0);
	w /= w.r + w.g + w.b;
	vec3 col = moss.rgb * grass_tint * w.r + mud.rgb * 1.25 * w.g + litter.rgb * w.b;
	float h = moss.a * w.r + mud.a * w.g + litter.a * w.b;
	vec2 slope = clamp(vec2(dFdx(h), -dFdy(h)) * 1.4, vec2(-0.5), vec2(0.5));
	// Cobbles, worn through to mud in places.
	vec4 c = cobble(p);
	float laid = smoothstep(0.4, 0.56, UV2.x + (big - 0.5) * 0.55 + (small - 0.5) * 0.35);
	laid *= step(0.07, hash(floor(p * 2.2) + 41.0) + UV2.x * 0.04);
	float joint = smoothstep(0.7, 0.98, c.x + (fine - 0.5) * 0.2);
	vec3 stone = stone_color * (0.55 + 0.75 * c.y) * (0.82 + 0.36 * fine);
	stone *= mix(vec3(1.0), vec3(1.14, 0.98, 0.84), step(0.72, fract(c.y * 5.3)));
	stone *= mix(vec3(1.0), vec3(0.78, 0.84, 0.98), step(0.76, fract(c.y * 9.1)));
	vec3 paved = mix(stone, joint_color * (0.7 + 0.6 * small), joint);
	col = mix(col, paved, laid);
	vec2 dome = c.zw * c.x * 0.5 * (1.0 - joint) + (vec2(hash(vec2(c.y, 1.0)), hash(vec2(c.y, 2.0))) - 0.5) * 0.16;
	slope = mix(slope, dome, laid);
	// Leaves and straw blown into drifts over the cobbles.
	float drifts = smoothstep(0.5, 0.75, litter.a * 0.5 + noise(p * 0.55 + 77.0) * 0.6 + COLOR.b * 0.35 - 0.2);
	drifts *= laid * step(0.35, noise(p * 6.0 + 9.0) + COLOR.b);
	col = mix(col, litter.rgb, drifts * 0.85);
	// Soot and wet ash.
	float soot = smoothstep(0.25, 0.75, UV2.y + (small - 0.5) * 0.5);
	col = mix(col, vec3(0.05, 0.047, 0.05) * (0.7 + fine), soot * 0.8);
	// Rain: dark in the low places first, then standing water.
	float hollow = fbm(p * 0.17 + 51.0) + (small - 0.5) * 0.08 + joint * laid * 0.05;
	float wet = smoothstep(0.35, 0.85, COLOR.a + (0.5 - big) * 0.5 + joint * laid * 0.25);
	float puddle = smoothstep(puddle_level, puddle_level + 0.03, hollow) * smoothstep(0.35, 0.6, COLOR.a);
	// Water lies level: none on the ditch's banks.
	puddle *= (1.0 - smoothstep(0.7, 0.85, COLOR.a)) * smoothstep(0.93, 0.97, normalize(v_nrm).y);
	col *= mix(1.0, 0.6, wet);
	col = mix(col, vec3(0.022, 0.023, 0.03), puddle * 0.85);
	slope *= 1.0 - puddle * 0.95;
	col *= 0.8 + 0.4 * big;
	// A cut bank (the ditch) shows its earth.
	float steep = smoothstep(0.2, 0.42, 1.0 - normalize(v_nrm).y + (small - 0.5) * 0.15);
	col = mix(col, mud.rgb * 0.6, steep * 0.8);
	ALBEDO = col * mix(lift, 1.0, puddle);
	ROUGHNESS = mix(mix(0.95, mix(0.7, 0.9, joint), laid), mix(0.42, 0.3, puddle), max(wet * 0.8, puddle));
	SPECULAR = mix(0.2, 0.42, max(wet, puddle));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_nrm) + vec3(slope.x, 0.0, slope.y), 0.0)).xyz);
}
