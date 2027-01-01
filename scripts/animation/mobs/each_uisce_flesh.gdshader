shader_type spatial;
// PLACEHOLDER skin for the each-uisce: vertex colours, wet sheen, and a break
// into seawater. Vertex alpha 0 marks iron, which never dissolves.
render_mode cull_disabled;
// The mark that keeps the red attack circle off bodies (BodyMark).
stencil_mode write, 1;

uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform vec3 water : source_color = vec3(0.16, 0.36, 0.38);
uniform vec3 foam : source_color = vec3(0.75, 0.86, 0.84);

varying vec3 rest_place;
varying float flesh;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(
		hash(i), hash(i + vec3(1, 0, 0)), hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)));
	vec4 b = vec4(
		hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)),
		hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)));
	vec4 c = mix(a, b, f.z);
	vec2 d = mix(c.xz, c.yw, f.x);
	return mix(d.x, d.y, f.y);
}

void vertex() {
	rest_place = VERTEX;
	flesh = COLOR.a;
	// Melting flesh sags before it goes.
	VERTEX.y -= flesh * fade * fade * 0.25 * noise(VERTEX * 5.0);
}

void fragment() {
	float grain = noise(rest_place * 9.0) * 0.65 + noise(rest_place * 23.0) * 0.35;
	float left = grain - fade * 1.15 * flesh + 0.06;
	if (flesh > 0.5 && left < 0.06 * step(0.001, fade)) {
		discard;
	}
	float wet = flesh * smoothstep(0.0, 0.45, fade);
	float edge = flesh * step(0.001, fade) * (1.0 - smoothstep(0.06, 0.14, left));
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(mix(base, water, wet), foam, edge);
	ROUGHNESS = mix(0.75, mix(0.5, 0.2, wet), flesh);
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
