shader_type spatial;
// The sheet of water that leaps up round a bursting body, tears and falls back.
// Made of a unit ring: u runs round it, v from the ground to the lip. age goes from 0 to 1.
render_mode cull_disabled, shadows_disabled;

uniform vec3 water : source_color = vec3(0.10, 0.20, 0.21);
uniform vec3 foam : source_color = vec3(0.62, 0.71, 0.69);
instance uniform float age = 0.0;

varying float lip;

float hash(vec2 p) {
	p = fract(p * 0.3183099 + 0.1) * 17.0;
	return fract(p.x * p.y * (p.x + p.y));
}

// Repeats after wide cells, so that the ring has no seam.
float noise(vec2 x, float wide) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.x, wide);
	float b = mod(i.x + 1.0, wide);
	return mix(mix(hash(vec2(a, i.y)), hash(vec2(b, i.y)), f.x),
		mix(hash(vec2(a, i.y + 1.0)), hash(vec2(b, i.y + 1.0)), f.x), f.y);
}

void vertex() {
	lip = UV.y;
	// Uneven jets, thrown from under the body and leaning outward.
	float jet = noise(vec2(UV.x * 29.0, 2.0), 29.0) * 0.7 + noise(vec2(UV.x * 61.0, 5.0), 61.0) * 0.3;
	float tall = (0.45 + 0.7 * jet) * 4.0 * age * (1.0 - age);
	float out_at = 0.10 + 0.55 * sqrt(age) + 0.45 * lip * lip * age * (0.5 + jet);
	VERTEX = vec3(VERTEX.x * (out_at + 0.5), tall * lip, VERTEX.z * out_at);
}

void fragment() {
	// Drawn out into strings as it climbs.
	float torn = noise(vec2(UV.x * 47.0, UV.y * 2.6 - age * 3.0), 47.0) * 0.6
		+ noise(vec2(UV.x * 90.0, UV.y * 4.0 - age * 6.0), 90.0) * 0.4;
	float left = torn + 0.38 - lip * 0.25 - lip * lip * 0.65 - age * 0.55;
	if (left < 0.15) {
		discard;
	}
	float strings = noise(vec2(UV.x * 90.0, UV.y * 2.5 - age * 5.0), 90.0);
	float white = max(1.0 - smoothstep(0.15, 0.25, left), smoothstep(0.5, 0.8, strings) * 0.6);
	ALBEDO = mix(water, foam, white);
	ALPHA = mix(0.6, 0.9, white) * (1.0 - smoothstep(0.75, 1.0, age));
	ROUGHNESS = mix(0.15, 0.7, white);
	SPECULAR = 0.4;
}
