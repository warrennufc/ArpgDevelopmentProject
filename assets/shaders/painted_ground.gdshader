shader_type spatial;
// Emberfall painted ground (art direction v1.1). Large soft colour patches (moss, dry grass,
// peat, wet earth) with brush-dab breakup and a soft cel light, so the floor reads as painted
// terrain, not a flat grey plane. Original work.

uniform vec3 moss : source_color = vec3(0.17, 0.21, 0.15);
uniform vec3 dry : source_color = vec3(0.3, 0.27, 0.2);
uniform vec3 peat : source_color = vec3(0.12, 0.1, 0.09);
uniform vec3 stone : source_color = vec3(0.36, 0.37, 0.4);
uniform float patch_scale = 0.45;
uniform vec3 shadow_tint : source_color = vec3(0.36, 0.38, 0.72);
uniform vec3 sky_fill : source_color = vec3(0.42, 0.5, 0.72);
uniform float fill_strength = 0.35;

varying vec3 v_world;
varying float v_brush;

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
	return noise(p) * 0.55 + noise(p * 2.1) * 0.28 + noise(p * 4.3) * 0.17;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz * patch_scale;
	float a = fbm(p);
	float b = fbm(p * 1.7 + 13.0);
	float dab = noise(v_world.xz * vec2(7.0, 2.5)) * 0.6 + noise(v_world.xz * 15.0) * 0.4;
	vec3 c = mix(peat, moss, smoothstep(0.2, 0.75, a + dab * 0.1) * 0.8 + 0.2);
	c = mix(c, dry, smoothstep(0.45, 0.8, b + dab * 0.1) * 0.55);
	c = mix(c, stone, smoothstep(0.78, 0.86, fbm(p * 3.0 + 41.0)) * 0.9);
	c *= 0.85 + dab * 0.3;
	v_brush = dab - 0.5;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * sky_fill * fill_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) + v_brush * 0.15;
	float lit = (smoothstep(-0.1, 0.05, ndl) * 0.7 + smoothstep(0.4, 0.55, ndl) * 0.3) * ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * mix(shadow_tint * 0.3, vec3(1.0), lit) / PI * 1.6;
}
