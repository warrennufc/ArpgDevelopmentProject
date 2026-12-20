shader_type spatial;
// Emberfall breath puff (climate effects, 2026-12-20). Original work.
// A camera-facing soft cloud painted in three soft-edged tone bands, like the
// cel bands of painterly.gdshader, with brush-broken wispy edges that loosen
// as the puff ages. Cold grey-blue, never orange (art direction palette rule).
// Per instance (BreathEmitter): COLOR.a = opacity, INSTANCE_CUSTOM =
// (spin radians, random seed, age 0..1, unused).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 light_color : source_color = vec3(0.87, 0.9, 0.93);
uniform vec3 shade_color : source_color = vec3(0.55, 0.62, 0.74);
uniform float bands = 3.0;
uniform float band_softness = 0.12;
uniform float wisp_strength = 0.55;

varying float v_seed;
varying float v_age;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = p * 2.1 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	float spin = INSTANCE_CUSTOM.x;
	v_seed = INSTANCE_CUSTOM.y;
	v_age = INSTANCE_CUSTOM.z;
	float c = cos(spin);
	float s = sin(spin);
	VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy;
	// Billboard that keeps the instance scale.
	float scale = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * scale, INV_VIEW_MATRIX[1] * scale, INV_VIEW_MATRIX[2] * scale,
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 offset = vec2(v_seed * 31.0, v_seed * 17.0 + v_age * 1.5);
	float n = fbm(p * 2.6 + offset);
	float fine = noise(p * 7.0 + offset * 2.0);
	// Older puffs break up into looser wisps.
	float edge = r + (n - 0.5) * wisp_strength * (0.6 + v_age);
	float density = clamp(1.0 - edge, 0.0, 1.0);
	density = density * density * (3.0 - 2.0 * density);
	// Painted tone bands with soft edges: the bands shape the colour, not the
	// opacity, so overlapping puffs blend into one cloud instead of rings.
	float scaled = density * bands;
	float step_id = floor(scaled);
	float within = fract(scaled);
	float banded = (step_id + smoothstep(0.5 - band_softness, 0.5 + band_softness, within)) / bands;
	// Lighter on top, as if lit by the sky; the thick core is lightest.
	float tone = clamp(banded * 0.75 + (1.0 - UV.y) * 0.25, 0.0, 1.0);
	ALBEDO = mix(shade_color, light_color, tone);
	// Soft falloff with brush-like texture inside, thinning as the puff spreads.
	ALPHA = density * mix(0.55, 1.0, fine) * COLOR.a;
}
