// Emberfall town ground (World & Levels, Act 3): pasture, trodden mud, leaf fall
// and cobbles under Kilfarrow. The level generator bakes the weights: COLOR =
// grass, mud, leaf litter, wetness; UV2 = paving (0 none, 1 whole), then soot and
// ash above zero and wear below it (-1 the pale crown of a worn way, past -1 paler
// still: limestone chippings trodden into earth, rubbed stone where it is paved).
// Rain stands in the hollows and mirrors the lamps. Textures are drawn by
// tools/world/levels/oakwood_textures.py. Original work.
//
// STREET (town_street.gdshader): Kilfarrow's wet street. Water also gathers where the
// level generator says so (wetness over 0.62 on a level floor), and highlights are
// taken from the fixed camera's true eye. town_mirror.gdshader is its second pass.

#include "res://assets/shaders/world/coast_common.gdshaderinc"
#include "res://assets/shaders/world/town_rain.gdshaderinc"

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
// Paving stones: metres along and across, and how square their corners are.
uniform vec2 sett_size = vec2(0.3, 0.24);
uniform float sett_square = 2.8;
// The worn ways. "lift" does not touch these two.
uniform vec3 worn_stone : source_color = vec3(0.5, 0.475, 0.44);
uniform vec3 chippings : source_color = vec3(0.42, 0.39, 0.34);
// How far feet have filled the way's hollows: 1 sheds the rain, 0 stays as wet as the rest.
uniform float way_dry : hint_range(0.0, 1.0) = 1.0;
// How far grass and grit reach into each other at a worn way's edge: 0 a wandering line,
// 0.5 tongues and crumbs a foot or two long.
uniform float frayed : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world;
varying vec3 v_nrm;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Rounded cobbles in rough rows that follow the street. x: distance out from the
// stone's middle (1 at its edge), y: stone id, zw: place on the stone.
vec4 cobble(vec2 p) {
	// Cobbles sit loose in their beds and wander; big square flags do neither.
	float loose = 2.8 / sett_square;
	p += (vec2(noise(p * 0.7), noise(p * 0.7 + 23.0)) - 0.5) * 0.7 * loose;
	vec2 size = sett_size;
	float row = floor(p.y / size.y);
	float x = p.x / size.x + hash(vec2(row, 3.1));
	vec2 cell = vec2(floor(x), row);
	vec2 f = vec2(fract(x), fract(p.y / size.y)) - 0.5;
	f += (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.16 * loose;
	float big = mix(0.98, 0.86 + 0.24 * hash(cell + 3.0), loose);
	vec2 e = abs(f) * 2.0 / big;
	float d = pow(pow(e.x, sett_square) + pow(e.y, sett_square), 1.0 / sett_square);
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
	// The worn way: pale grit pressed into the earth, a stone here and there, earth
	// showing through toward its edges. Kept calm: the hero is read against it.
	float bite = noise(p * 1.35 + 31.0);
	float tongues = (moss.a - 0.5) * 0.8 + (noise(p * 4.1 + 7.0) - 0.5) * 0.7 + (fine - 0.5) * 0.5;
	float worn = way_worn(UV2.y + tongues * frayed * step(UV2.y, 0.0), p, big, bite, small, way_dry);
	float limed = way_limed(UV2.y);
	vec3 grit = chippings * limed * (0.84 + 0.2 * big + 0.12 * small) * (0.9 + 0.2 * fine);
	// Chips of stone, a few centimetres each, in loose drifts.
	vec2 chip = p * 11.0 + vec2(noise(p * 6.0), noise(p * 6.0 + 9.0)) * 1.5;
	float is_chip = step(0.62, hash(floor(chip)) * 0.75 + 0.4 * small);
	is_chip *= 1.0 - smoothstep(0.36, 0.5, length(fract(chip) - 0.5));
	grit *= mix(1.0, 0.86 + 0.6 * hash(floor(chip) + 5.0), is_chip);
	// Earth trodden up through it in patches, and two cart ruts that follow its edges.
	float earth = smoothstep(0.52, 0.64, noise(p * 0.42 + 63.0) * 0.5 + bite * 0.3 + small * 0.2);
	float rut = 1.0 - smoothstep(0.05, 0.16, abs(-UV2.y - 0.78 + (big - 0.5) * 0.16));
	rut *= smoothstep(0.25, 0.5, noise(p * 0.5 + 17.0));
	grit = mix(grit, mud.rgb * 0.95 * lift, max(earth * 0.6, rut * 0.7));
	// Field stones pressed in flush, a hand to a foot across.
	vec2 bed = p * 2.1 + vec2(noise(p * 1.9 + 3.0), noise(p * 1.9 + 47.0)) * 1.1;
	vec2 bed_id = floor(bed);
	vec2 off = fract(bed) - 0.5 - (vec2(hash(bed_id), hash(bed_id + 7.0)) - 0.5) * 0.35;
	off = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * off * vec2(1.0, 1.0 + 0.7 * hash(bed_id + 3.0));
	float reach = 0.14 + 0.2 * hash(bed_id + 13.0);
	float out_of = length(off) + (fine - 0.5) * 0.09;
	float set_in = step(0.6, hash(bed_id + 29.0) * 0.8 + bite * 0.35);
	float rim = set_in * (1.0 - smoothstep(reach, reach + 0.1, out_of));
	float field_stone = set_in * (1.0 - smoothstep(reach - 0.05, reach, out_of));
	grit *= 1.0 - 0.45 * rim;
	grit = mix(grit, chippings * limed * (0.85 + 0.7 * hash(bed_id + 19.0)) * (0.85 + 0.3 * fine), field_stone);
	slope = mix(slope, off * 0.9, field_stone * worn);
	// Blown leaves catch at its edges.
	grit = mix(grit, litter.rgb * lift, step(0.62, litter.a * (0.6 + 0.6 * big)) * (1.0 - 0.6 * worn));
	col = mix(col, grit / lift, worn * (0.88 + 0.12 * small));
	slope *= 1.0 - 0.6 * worn * (1.0 - field_stone);
	// Cobbles, worn through to mud in places.
	vec4 c = cobble(p);
	float laid = smoothstep(0.4, 0.56, UV2.x + (big - 0.5) * 0.55 + (small - 0.5) * 0.35);
	laid *= step(0.07, hash(floor(p * 2.2) + 41.0) + UV2.x * 0.04);
	float loose = 2.8 / sett_square;
	float joint = smoothstep(mix(0.93, 0.7, loose), mix(0.99, 0.98, loose), c.x + (fine - 0.5) * 0.2 * loose);
	vec3 stone = stone_color * (0.55 + 0.75 * c.y) * (0.82 + 0.36 * fine);
	stone *= mix(vec3(1.0), vec3(1.14, 0.98, 0.84), step(0.72, fract(c.y * 5.3)));
	stone *= mix(vec3(1.0), vec3(0.78, 0.84, 0.98), step(0.76, fract(c.y * 9.1)));
	// Feet have rubbed the crown of the way pale and packed its joints with grit.
	vec3 rubbed = worn_stone * limed * (0.88 + 0.2 * c.y) * (0.92 + 0.16 * fine) / lift;
	// The edge goes stone by stone, not along a line.
	float trod = smoothstep(0.2, 0.9, -UV2.y + (c.y - 0.5) * 0.7 + (big - 0.5) * 0.4);
	stone = mix(stone, rubbed, trod);
	vec3 gap = mix(joint_color * (0.7 + 0.6 * small), rubbed * 0.62, worn * trod);
	vec3 paved = mix(stone, gap, joint);
	col = mix(col, paved, laid);
	vec2 dome = c.zw * c.x * 0.5 * loose * (1.0 - joint) + (vec2(hash(vec2(c.y, 1.0)), hash(vec2(c.y, 2.0))) - 0.5) * 0.16;
	slope = mix(slope, dome, laid);
	// Leaves and straw blown into drifts over the cobbles.
	float drifts = smoothstep(0.5, 0.75, litter.a * 0.5 + noise(p * 0.55 + 77.0) * 0.6 + COLOR.b * 0.35 - 0.2);
	drifts *= laid * step(0.35, noise(p * 6.0 + 9.0) + COLOR.b) * (1.0 - 0.75 * worn);
	col = mix(col, litter.rgb, drifts * 0.85);
	// Soot and wet ash.
	float soot = smoothstep(0.25, 0.75, UV2.y + (small - 0.5) * 0.5);
	col = mix(col, vec3(0.05, 0.047, 0.05) * (0.7 + fine), soot * 0.8);
	// Rain: dark in the low places first, then standing water.
	// Feet and lime have filled the hollows of a worn way: hardly any water stands there.
	float shed = worn * way_dry;
	float hollow = hollow_at(p, small, shed, limed);
	// Joints fill first, but not on the way: water in them alone drew black grids there.
	hollow += joint * laid * 0.05 * (1.0 - worn);
	float wet = smoothstep(0.35, 0.85, COLOR.a + (0.5 - big) * 0.5 + joint * laid * 0.25);
#ifdef STREET
	hollow += gathered(COLOR.a, p);
#endif
	float puddle = standing(hollow, puddle_level, COLOR.a, normalize(v_nrm).y);
	col *= mix(1.0, mix(0.6, 0.86, shed), wet);
	col = mix(col, vec3(0.022, 0.023, 0.03), puddle * 0.85);
#ifdef STREET
	col = mix(col, vec3(0.014, 0.015, 0.021), puddle * 0.7);  // no stones show through
#endif
	slope *= 1.0 - puddle * 0.95;
	col *= mix(0.8 + 0.4 * big, 0.92 + 0.16 * big, worn);
	// A cut bank (the ditch) shows its earth.
	float steep = smoothstep(0.2, 0.42, 1.0 - normalize(v_nrm).y + (small - 0.5) * 0.15);
	col = mix(col, mud.rgb * 0.6, steep * 0.8);
	ALBEDO = col * mix(lift, 1.0, puddle);
	ROUGHNESS = mix(mix(0.95, mix(0.7, 0.9, joint), laid), mix(0.42, 0.3, puddle), max(wet * 0.8, puddle));
	SPECULAR = mix(0.2, 0.42, max(wet, puddle));
#ifdef STREET
	// The mirror pass shows the lamps in standing water; a highlight too would double them.
	SPECULAR *= 1.0 - 0.65 * puddle;
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_nrm) + vec3(slope.x, 0.0, slope.y), 0.0)).xyz);
}

#ifdef STREET
// The stock highlight takes VIEW, which fans out under the orthographic camera and
// put orange spots on the street where no lamp was. The same highlight with the true
// eye, drawn out toward the viewer as light is on wet stone (as city_ground.gdshader).
void light() {
	vec3 lit = LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += lit / PI;
	vec3 eye = eye_dir(VIEW, PROJECTION_MATRIX);
	vec3 half_way = normalize(LIGHT + eye);
	vec3 along = normalize(eye - NORMAL * dot(eye, NORMAL) + 1e-4);
	float ndh = max(dot(NORMAL, half_way), 0.0);
	float t = dot(along, half_way) / 1.7;
	float b2 = max(1.0 - ndh * ndh - t * t * 2.89, 0.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.05);
	float lobe = (t * t + b2) / (a * a) + ndh * ndh;
	SPECULAR_LIGHT += lit * SPECULAR_AMOUNT * 0.045 * min(1.0 / (PI * a * a * 1.7 * lobe * lobe), 9.0);
}
#endif
