shader_type spatial;
// Emberfall oakwood floor (World & Levels): leaf litter, moss and trodden mud,
// blended by height so leaves lie on the mud and moss creeps between them. The
// level generator bakes the weights: COLOR = litter, moss, mud, wetness;
// UV2 = sphagnum (bog red and ochre; below 0, how deep in the misty wood this is),
// shade (darker deep under the trees).
// Textures are drawn by tools/world/levels/oakwood_textures.py. Original work.

uniform sampler2D litter_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_metres = 7.0;
uniform float relief = 1.0;
uniform vec3 sphagnum_red : source_color = vec3(0.2, 0.1, 0.085);
uniform vec3 sphagnum_ochre : source_color = vec3(0.26, 0.225, 0.13);
// Trodden ground: feet have worn the leaves off the way on, down to damp, packed clay.
// It is plainer than the wood beside it and a little darker than linen, so a small pale
// figure shows on it and a dark mob still does.
uniform vec3 clay_color : source_color = vec3(0.34, 0.319, 0.316);
uniform vec3 clay_bog : source_color = vec3(0.325, 0.308, 0.23);
// The open bog: lawns of bog moss, and the bare black peat between them.
uniform vec3 lawn_green : source_color = vec3(0.315, 0.3, 0.205);
uniform vec3 lawn_red : source_color = vec3(0.325, 0.26, 0.21);
uniform vec3 peat_color : source_color = vec3(0.235, 0.205, 0.18);
uniform float worn = 0.9;
// Damper, darker stretches of the way, where open ground came out as pale as the hero:
// x, z, reach in metres, share of the light left in the middle. The darkest one counts.
uniform vec4 dim_ground[40];
uniform int dim_count = 0;
// What the steep faces are: grey crag as they are, or warmer for a cut bank of earth.
uniform vec3 crag_tint : source_color = vec3(1.0);
// Rain standing in the ruts holds the last of the sky.
uniform vec3 puddle_sky : source_color = vec3(0.4, 0.36, 0.45);
uniform float puddle_shine = 0.2;

#include "res://assets/shaders/world/wood_haze.gdshaderinc"

varying vec3 v_world;
varying vec3 v_face;
varying float v_dim;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_face = NORMAL;
	v_dim = 1.0;
	for (int i = 0; i < dim_count; i++) {
		float far = distance(v_world.xz, dim_ground[i].xy);
		v_dim = min(v_dim, mix(dim_ground[i].w, 1.0, smoothstep(0.45, 1.0, far / dim_ground[i].z)));
	}
}

void fragment() {
	vec2 p = v_world.xz;
	// Turned off the plan grid, so the 7 m repeat never lines up with the camera.
	vec2 uv = mat2(vec2(0.921, 0.391), vec2(-0.391, 0.921)) * p / tile_metres;
	// Half of it from a far coarser copy: a leaf bed, not a leaf by leaf pattern.
	vec4 litter = mix(texture(litter_tex, uv), textureLod(litter_tex, uv, 5.0), vec4(vec3(0.5), 0.0));
	vec4 moss = texture(moss_tex, uv * 1.13 + 0.37);
	vec4 mud = texture(mud_tex, uv * 0.91 + 0.71);
	float big = noise(p * 0.31) * 0.6 + noise(p * 0.83 + 5.0) * 0.4;
	float small = noise(p * 2.7 + 11.0);
	vec3 w = COLOR.rgb + vec3(big - 0.5, 0.5 - big, 0.0) * 0.55 * step(0.02, COLOR.rgb);
	w += vec3(litter.a, moss.a, mud.a) * 0.55 + (small - 0.5) * vec3(0.3, 0.2, 0.0);
	// Keep only the layers close to the highest: crisp, natural edges.
	float top = max(w.r, max(w.g, w.b)) - 0.22;
	w = max(w - top, 0.0);
	w /= w.r + w.g + w.b;
	vec3 col = litter.rgb * w.r + moss.rgb * w.g + mud.rgb * w.b;
	float h = litter.a * w.r + moss.a * w.g + mud.a * w.b;
	float bog = clamp(UV2.x + (small - 0.5) * 0.5 * step(0.02, UV2.x), 0.0, 1.0);
	float grey = dot(col, vec3(0.35, 0.5, 0.15));
	col = mix(col, mix(sphagnum_red, sphagnum_ochre, big) * (0.35 + grey * 4.0), bog * 0.6);
	// Too steep for leaves to lie: bare rock, bedded across, moss in the cracks.
	float crag = smoothstep(0.62, 0.42, v_face.y + (small - 0.5) * 0.2);
	if (crag > 0.0) {
		vec2 side = abs(v_face.xz) / max(abs(v_face.x) + abs(v_face.z), 0.001);
		vec4 face = texture(mud_tex, v_world.zy / 4.0) * side.x + texture(mud_tex, v_world.xy / 4.0) * side.y;
		// Bedding: ledges about half a metre deep, broken along their length.
		float ledge = fract(v_world.y * 1.7 + noise(p * 0.8) * 0.9);
		float bed = face.a * 0.5 + smoothstep(0.0, 0.25, ledge) * 0.5;
		vec3 rock = vec3(dot(face.rgb, vec3(0.33))) * vec3(0.92, 0.95, 1.0) * (0.3 + 0.75 * bed) * crag_tint;
		float creep = noise(v_world.xy * 0.9) * side.y + noise(v_world.zy * 0.9) * side.x;
		rock = mix(rock, moss.rgb * 0.8, smoothstep(0.5, 0.72, creep + (1.0 - ledge) * 0.15));
		col = mix(col, rock, crag);
		h = mix(h, bed, crag);
	}
	// Water lies in the low places of the mud first: puddles, not a glossy sheet.
	float wet = smoothstep(0.35, 0.85, COLOR.a + (0.5 - h) * 0.7 + (0.5 - big) * 0.5);
	// It runs off a slope: only level ground shines.
	wet *= smoothstep(0.72, 0.93, v_face.y);
	col *= mix(1.0, 0.55, wet);
	col *= (0.72 + 0.56 * big) * UV2.y;
	// The shade weight is over 2 on open ground and under 1 beneath the trees.
	float trod = smoothstep(1.1, 2.3, UV2.y) * mix(0.88, 1.0, smoothstep(0.2, 0.8, COLOR.b));
	// The highest leaves still lie on top, one here and there.
	float loose = smoothstep(0.62, 0.8, litter.a) * smoothstep(0.45, 0.7, noise(p * 1.3 + 31.0));
	trod *= worn * (1.0 - crag) * (1.0 - 0.5 * loose);
	vec3 clay = mix(clay_color, clay_bog, smoothstep(0.1, 0.6, UV2.x));
	clay *= (0.84 + 0.2 * big + 0.12 * small) * (0.8 + 0.4 * mud.a) * mix(1.0, 0.62, wet);
	float open_bog = smoothstep(0.1, 0.45, UV2.x);
	float seep = 0.0;
	if (open_bog > 0.0) {
		// Humps of moss a stride or two across, knobbed like coral up close; the low
		// ground between them is trodden down to peat, and water stands in the lowest.
		float hump = noise(p * 0.62 + 3.0) * 0.6 + noise(p * 1.55 + 21.0) * 0.4;
		float knob = noise(p * 8.0) * 0.5 + noise(p * 17.0 + 5.0) * 0.5;
		float lawn = smoothstep(0.4, 0.5, hump + (knob - 0.5) * 0.22);
		vec3 moss_bed = mix(lawn_green, lawn_red, smoothstep(0.42, 0.62, noise(p * 0.37 + 50.0) + (small - 0.5) * 0.3));
		moss_bed *= (0.72 + 0.56 * knob) * (0.85 + 0.35 * smoothstep(0.45, 0.75, hump));
		vec3 bare = peat_color * (0.75 + 0.5 * mud.a) * (0.85 + 0.3 * small);
		clay = mix(clay, mix(bare, moss_bed, lawn), open_bog);
		h = mix(h, lawn * 0.45 + knob * 0.4 * lawn + mud.a * 0.25 * (1.0 - lawn), open_bog * trod);
		seep = smoothstep(0.33, 0.25, hump) * open_bog;
		clay *= 1.0 - 0.55 * seep;
	}
	col = mix(col, clay, trod) * v_dim;
	// A true puddle only where the rut is deepest: flat, dark, with the sky in it.
	float puddle = smoothstep(0.9, 1.0, COLOR.a + (0.5 - big) * 0.5 + (0.5 - h) * 0.12) * smoothstep(0.75, 1.0, COLOR.b) * (1.0 - crag);
	// Not at the pools: their rims are the wettest ground of all, and have their own water.
	puddle *= (1.0 - smoothstep(0.02, 0.2, UV2.x)) * (1.0 - smoothstep(0.88, 0.94, COLOR.a));
	col = mix(col, vec3(0.02, 0.02, 0.024), puddle);
	vec3 shine = puddle_sky * puddle_shine * puddle * (0.55 + 0.9 * noise(p * vec2(0.5, 1.1) + 3.0));
	shine += puddle_sky * seep * 0.1 * (0.5 + noise(p * 1.9 + 8.0));
	float haze = wood_haze(v_world, 0.0, max(-UV2.x, 0.0), TIME);
	ALBEDO = col * (1.0 - haze);
	EMISSION = shine + haze_color * haze;
	ROUGHNESS = mix(0.95, 0.3, wet);
	SPECULAR = mix(0.2, 0.5, wet);
	vec2 slope = vec2(dFdx(h), dFdy(h)) * relief * (1.0 - wet);
	NORMAL = normalize(NORMAL + vec3(-slope.x, slope.y, 0.0) * 1.6);
	AO = UV2.y;
	AO_LIGHT_AFFECT = 0.35;
}
