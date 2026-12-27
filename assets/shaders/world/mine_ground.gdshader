shader_type spatial;
// Emberfall ember-mine ground (World & Levels, Act 2). The baked vertex colour
// under trodden spoil: granite chips, grit and small seeps. COLOR.a is wetness;
// UV2.x is how trodden the floor is (calm pale tailings), UV2.y is the mountain's heart, where combed ash covers the glass. Original work.

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.3;
uniform vec3 wet_tint : source_color = vec3(0.55, 0.6, 0.72);
uniform vec3 rock_light : source_color = vec3(0.4, 0.4, 0.39);
uniform vec3 rock_dark : source_color = vec3(0.18, 0.18, 0.185);

varying vec3 v_world;
varying vec3 v_nrm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec2 cells(vec2 p) {
	// Nearest and second nearest chip centre.
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 d = vec2(8.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + vec2(hash(i + g), hash(i + g + 19.7)) - f;
			float l = dot(r, r);
			if (l < d.x) {
				d = vec2(l, d.x);
			} else if (l < d.y) {
				d.y = l;
			}
		}
	}
	return sqrt(d);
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

	// Trodden spoil: flat chips of granite pressed into dark grit, in drifts.
	vec2 c = cells(p * vec2(2.3, 3.1) + big * 2.0);
	float chip = smoothstep(0.05, 0.16, c.y - c.x);
	float drift = smoothstep(0.42, 0.62, fbm(p * 0.7 + 12.0)) * (1.0 - heart) * (1.0 - 0.45 * trod);
	drift *= 1.0 - smoothstep(0.5, 0.62, COLOR.b);  // snow covers the chips
	vec3 stone = mix(rock_dark, rock_light, hash(floor(p * 1.7)) * 0.6 + 0.3 * fine);
	col = mix(col, mix(col * 0.84, stone * mix(0.62, 1.75, trod) * lit, chip), drift * 0.6);
	col *= 1.0 - 0.3 * (1.0 - 0.6 * max(trod, heart)) * smoothstep(0.52, 0.75, grit);

	// The heart's ash lies in low combed drifts over the glass.
	float comb = fbm(vec2(dot(p, vec2(0.8, 0.6)) * 0.55, dot(p, vec2(-0.6, 0.8)) * 2.4) + 5.0);
	col *= mix(1.0, 0.74 + 0.5 * comb, heart);

	float wet = clamp(COLOR.a + (big - 0.5) * 0.25, 0.0, 1.0);
	// Small seeps standing between the chips.
	float dip = smoothstep(0.68, 0.74, fbm(p * 0.6 + 77.0)) * lit * (1.0 - heart) * (1.0 - smoothstep(0.35, 0.8, trod));
	wet = max(wet, dip * 0.8);
	col = mix(col, col * wet_tint * 0.75, wet * 0.5);

	float steep = 1.0 - normalize(v_nrm).y;
	float face = smoothstep(0.2, 0.4, steep + (big - 0.5) * 0.16) * lit;
	col = mix(col, mix(rock_dark, rock_light, fine), face * 0.4);

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.3, wet);
	SPECULAR = mix(0.25, 0.5, wet);
	float relief = mix(chip * drift, comb, heart);
	NORMAL_MAP = normalize(vec3(0.5 + (fine - 0.5) * 0.4, 0.5 + (relief - 0.5) * 0.3, 1.0));
	NORMAL_MAP_DEPTH = 0.7;
}
