shader_type spatial;
// Emberfall zone terrain (World & Levels). The level generator bakes the ground's
// base colour into the vertex colour (moss, peat, trodden road, sphagnum, leaf
// litter) and its wetness into the vertex alpha. This shader adds painterly
// brush breakup, small-scale detail and wet sheen, so the ground reads as painted
// terrain at the isometric camera. Original work.

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.3;
uniform vec3 wet_tint : source_color = vec3(0.55, 0.6, 0.72);

varying vec3 v_world;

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
}

void fragment() {
	vec2 p = v_world.xz;
	float big = fbm(p * breakup_scale);
	float fine = fbm(p * detail_scale);
	// Brush-dab breakup: big soft patches lighten and darken the baked colour.
	vec3 col = COLOR.rgb * (1.0 - breakup_strength + 2.0 * breakup_strength * big);
	col *= 0.86 + 0.28 * fine;
	float wet = clamp(COLOR.a + (big - 0.5) * 0.25, 0.0, 1.0);
	// Wet peat darkens and cools; it also turns glossy so the sky and fire reflect.
	col = mix(col, col * wet_tint * 0.7, wet * 0.6);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.32, wet);
	SPECULAR = mix(0.25, 0.5, wet);
	NORMAL_MAP = normalize(vec3(0.5 + (fine - 0.5) * 0.35, 0.5 + (big - 0.5) * 0.35, 1.0));
	NORMAL_MAP_DEPTH = 0.6;
}
