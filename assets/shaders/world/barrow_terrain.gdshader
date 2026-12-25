shader_type spatial;
// Emberfall Barrowdeep ground (World & Levels, Act 2). The baked vertex colour
// painted with brush breakup; COLOR.a is wetness. UV2.x is how far a spot lies
// under the roof: there the floor is trodden clay over limestone with standing
// water in the dips, drip-worn calcite and grit. Original work.

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.3;
uniform vec3 wet_tint : source_color = vec3(0.55, 0.6, 0.72);
uniform vec3 rock_light : source_color = vec3(0.4, 0.4, 0.39);
uniform vec3 rock_dark : source_color = vec3(0.18, 0.18, 0.185);
uniform vec3 calcite : source_color = vec3(0.42, 0.39, 0.33);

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

void fragment() {
	vec2 p = v_world.xz;
	float under = UV2.x;
	float big = fbm(p * breakup_scale);
	float fine = fbm(p * detail_scale);
	float grit = fbm(p * 7.0);
	vec3 col = COLOR.rgb * (1.0 - breakup_strength + 2.0 * breakup_strength * big);
	col *= 0.86 + 0.28 * fine;
	float lit = clamp(dot(COLOR.rgb, vec3(0.333)) * 7.0, 0.0, 1.0);

	// Cave floor: bare rock coming through the clay, grit, and calcite crusts.
	float bare = smoothstep(0.5, 0.62, fbm(p * 0.55 + 12.0)) * under;
	col = mix(col, mix(rock_dark, rock_light, fine) * (0.7 + 0.5 * grit) * lit, bare * 0.6);
	col = mix(col, calcite * (0.7 + 0.5 * fine) * lit, smoothstep(0.62, 0.72, fbm(p * 0.8 + 40.0)) * under * 0.45);
	col *= 1.0 - 0.35 * smoothstep(0.55, 0.75, grit) * under;

	float wet = clamp(COLOR.a + (big - 0.5) * 0.25, 0.0, 1.0);
	// Standing water in the dips under the roof.
	float dip = smoothstep(0.6, 0.7, fbm(p * 0.42 + 77.0)) * under * lit;
	wet = max(wet, dip);
	col = mix(col, col * wet_tint * 0.7, wet * 0.6);
	col = mix(col, col * 0.6, dip);

	float steep = 1.0 - normalize(v_nrm).y;
	float face = smoothstep(0.2, 0.4, steep + (big - 0.5) * 0.16) * lit * (1.0 - under * 0.5);
	col = mix(col, mix(rock_dark, rock_light, fine), face * 0.6);

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.32, wet), 0.16, dip);
	SPECULAR = mix(0.25, 0.5, wet);
	NORMAL_MAP = normalize(vec3(0.5 + (fine - 0.5) * 0.35, 0.5 + (big - 0.5) * 0.35, 1.0));
	NORMAL_MAP_DEPTH = 0.7 - 0.4 * dip;
}
