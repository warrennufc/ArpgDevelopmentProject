shader_type spatial;
// Emberfall ember-mine ground (World & Levels, Act 2). The baked vertex colour
// under trodden spoil: skins of crushed spar over the older floor, broken granite in
// drifts, grit and small seeps. COLOR.a is wetness;
// UV2.x is how trodden the floor is (calm pale tailings), UV2.y is
// the mountain's heart, where combed ash lies over split black glass. Original work.

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.3;
uniform vec3 wet_tint : source_color = vec3(0.55, 0.6, 0.72);
uniform vec3 rock_light : source_color = vec3(0.4, 0.4, 0.39);
uniform vec3 rock_dark : source_color = vec3(0.18, 0.18, 0.185);

uniform vec3 glass_dark : source_color = vec3(0.17, 0.18, 0.23);
uniform vec3 glass_veil : source_color = vec3(0.42, 0.44, 0.54);
uniform vec3 ember_deep : source_color = vec3(0.09, 0.045, 0.016);

// Random numbers, 256 x 256 (tools/world/levels/grain_table.gd).
uniform sampler2D grain : filter_linear, repeat_enable, hint_default_white;

const float GRAIN_SIZE = 256.0;

varying vec3 v_world;
varying vec3 v_nrm;

// Read from the table, not worked out from hashes: this shader asks for noise over
// thirty times a pixel and lies under everything in the mines.
float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(grain, (i + f + 0.5) / GRAIN_SIZE, 0.0).r;
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Nearest and second nearest centre, the way to the nearest and its number.
vec4 cells(vec2 p, out float id) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 d = vec2(8.0);
	vec2 to = vec2(0.0);
	id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			// Where the centre of this square lies, and its number.
			vec4 dice = texelFetch(grain, ivec2(i + g) & ivec2(255), 0);
			vec2 r = g + dice.rb - f;
			float l = dot(r, r);
			if (l < d.x) {
				d = vec2(l, d.x);
				to = r;
				id = (dice.a * 255.0 + 0.5) / 256.0;  // never 0: step(id, 0.0) means none
			} else if (l < d.y) {
				d.y = l;
			}
		}
	}
	return vec4(sqrt(d), to);
}

void fragment() {
	vec2 p = v_world.xz;
	float heart = UV2.y;
	float trod = UV2.x * (1.0 - heart);
	float big = fbm(p * breakup_scale);
	float fine = fbm(p * detail_scale);
	float grit = fbm(p * 7.0);
	float broken = breakup_strength * (1.0 - 0.3 * trod);
	vec3 col = COLOR.rgb * (1.0 - broken + 2.0 * broken * big);
	col *= mix(0.8 + 0.4 * fine, 0.92 + 0.16 * fine, trod);
	float lit = clamp(dot(COLOR.rgb, vec3(0.333)) * 7.0, 0.0, 1.0);

	// The spar was spread in many loads and has worn thin in places: the older floor
	// grins through, darker, warmer and stonier.
	float skin = fbm(p * vec2(0.62, 0.38) + vec2(3.0, 50.0)) + 0.16 * (fine - 0.5) + 0.12 * (grit - 0.5);
	float laid = (1.0 - heart) * (1.0 - smoothstep(0.5, 0.62, COLOR.b)) * (1.0 - 0.8 * smoothstep(0.93, 1.0, UV2.x));
	float bare = (1.0 - smoothstep(0.36, 0.5, skin)) * laid;
	col *= mix(vec3(1.0), vec3(0.8, 0.745, 0.69), bare);

	// Spoil: broken stones of every size bedded in grit. Feet push them to the sides.
	float heap = smoothstep(0.35, 0.7, fbm(p * 0.7 + 12.0)) * (1.0 - heart);
	heap = max(heap, 0.9 * bare);
	heap *= 1.0 - smoothstep(0.5, 0.62, COLOR.b);  // snow covers them
	vec3 lump = vec3(0.0);  // stone cover, and its slope along x and z
	float big_id;
	vec4 c = cells(p * 2.1 + (fine - 0.5) * 0.35, big_id);
	float size = 0.2 + 0.24 * fract(big_id * 7.0);
	float on = (1.0 - smoothstep(size - 0.07, size, c.x)) * step(big_id, 0.34 * heap * (1.0 - 0.75 * trod));
	lump = vec3(on, -c.zw / size * on);
	float small_id;
	vec4 g = cells(p * 6.5, small_id);
	float gsize = 0.2 + 0.2 * fract(small_id * 5.0);
	float gon = (1.0 - smoothstep(gsize - 0.12, gsize, g.x)) * step(small_id, (0.004 + 0.42 * heap) * (1.0 - 0.72 * trod)) * (1.0 - on) * (1.0 - heart);
	gon *= 1.0 - smoothstep(0.5, 0.62, COLOR.b);
	lump += vec3(gon * 0.8, -g.zw / gsize * gon * 0.8);
	vec3 stone = mix(rock_dark, rock_light, fract((on > gon ? big_id : small_id) * 31.0) * 0.7 + 0.3 * fine);
	// Lit from above and behind, as every lamp here hangs: a stone, not a dark spot.
	stone *= mix(1.3, 2.7, trod) * lit * (1.0 + 0.42 * dot(lump.yz, vec2(-0.7, -0.7)));
	// Each sits in its own small shade.
	float under = max((1.0 - smoothstep(size, size + 0.16, c.x)) * step(big_id, 0.34 * heap * (1.0 - 0.75 * trod)), gon * 0.6);
	col *= 1.0 - 0.16 * under;
	col = mix(col, stone, clamp(lump.x, 0.0, 1.0) * 0.85);
	col *= 1.0 - 0.3 * (1.0 - 0.6 * max(trod, heart)) * smoothstep(0.52, 0.75, grit);

	// The heart's ash lies in low combed drifts over the glass.
	float comb = fbm(vec2(dot(p, vec2(0.8, 0.6)) * 0.55, dot(p, vec2(-0.6, 0.8)) * 2.4) + 5.0);
	col *= mix(1.0, 0.74 + 0.5 * comb, heart);
	// All the seams of the mountain run together under it. Where the ash has slipped
	// into a split the black glass shows: long broken lines, and sheets by the rim.
	vec2 bend = p + 2.4 * vec2(noise(p * 0.3 + 3.0), noise(p * 0.3 + 47.0)) + 0.35 * vec2(fine, noise(p * 2.9 + 8.0));
	float split_id;
	vec4 split = cells(bend / 7.5, split_id);
	float split_wide = 0.055 * (0.12 + 0.88 * smoothstep(0.34, 0.74, noise(p * 0.21 + 60.0))) * smoothstep(0.24, 0.32, noise(p * 0.21 + 60.0));
	float shown = 1.0 - smoothstep(0.35, 0.95, UV2.x);  // closed under his feet
	float glass = 1.0 - smoothstep(split_wide, split_wide + 0.012, split.y - split.x);
	glass *= step(0.004, split_wide);
	float rim = heart * (1.0 - heart) * 4.0;
	glass = max(glass, smoothstep(0.55, 0.62, fbm(p * 0.34 + 84.0) * 0.7 + 0.32 * rim + 0.05 * (fine - 0.5)) * rim);
	glass *= smoothstep(0.02, 0.2, heart) * shown;
	float veil = smoothstep(0.55, 0.85, fbm(p * vec2(2.3, 0.7) + 33.0));
	vec3 pane = mix(glass_dark, glass_veil, veil * 0.6) * (0.7 + 0.6 * big);
	// The near edge of a split stands in the light, the far one in its own shade.
	float into_split = dot(split.zw, vec2(-0.7, -0.7));
	pane *= 1.0 + 0.5 * clamp(into_split * 3.0, -1.0, 1.0) * (1.0 - rim);
	// A lip of ash stands round every split.
	float raised = (1.0 - smoothstep(split_wide + 0.02, split_wide + 0.05, split.y - split.x)) * step(0.004, split_wide) * heart * shown;
	col *= 1.0 + 0.24 * raised * (1.0 - glass);
	col = mix(col, pane, glass);

	float wet = clamp(COLOR.a + (big - 0.5) * 0.25, 0.0, 1.0);
	// Small seeps standing between the chips.
	float dip = smoothstep(0.68, 0.74, fbm(p * 0.6 + 77.0)) * lit * (1.0 - heart) * (1.0 - smoothstep(0.35, 0.8, trod));
	wet = max(wet, dip * 0.8);
	col = mix(col, col * wet_tint * 0.75, wet * 0.5);

	float steep = 1.0 - normalize(v_nrm).y;
	float face = smoothstep(0.2, 0.4, steep + (big - 0.5) * 0.16) * lit;
	col = mix(col, mix(rock_dark, rock_light, fine), face * 0.4);

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.3, wet), 0.16, glass);
	SPECULAR = mix(mix(0.25, 0.5, wet), 0.6, glass);
	// The last of the fire, sunk so deep that it only just shows.
	EMISSION = ember_deep * glass * smoothstep(0.62, 0.8, noise(p * 0.45 + 91.0)) * (0.4 + 0.6 * fine);
	vec2 slope = vec2(fine - 0.5, mix(grit - 0.5, comb - 0.5, heart)) * 0.45 * (1.0 - glass);
	slope += lump.yz * 0.75;
	vec3 bent = normalize(v_nrm) + vec3(slope.x, 0.0, slope.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bent), 0.0)).xyz);
}
