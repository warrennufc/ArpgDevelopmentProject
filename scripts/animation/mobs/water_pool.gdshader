shader_type spatial;
// The pool a body of seawater leaves: a shade darker than the puddles on the sand, glossy, with a wandering edge and a rim of foam
// that thins out as it grows calm.
render_mode cull_back, shadows_disabled;

uniform vec3 deep : source_color = vec3(0.15, 0.255, 0.285);
uniform vec3 shallow : source_color = vec3(0.28, 0.39, 0.4);
uniform vec3 foam : source_color = vec3(0.62, 0.71, 0.69);
instance uniform float spread = 1.0;
instance uniform float calm = 1.0;

float hash(vec2 p) {
	p = fract(p * 0.3183099 + 0.1) * 17.0;
	return fract(p.x * p.y * (p.x + p.y));
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// A little toward the eye, so that ripples of the sand do not comb through. The camera sees
	// in parallel, so this moves nothing on the picture.
	VERTEX += normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 1.0, 0.0)).xyz) * 0.05;
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.5;
	float wander = noise(at * 2.6 + 7.0) * 0.34 + noise(at * 7.0 + 3.0) * 0.12 - 0.23;
	float inside = (0.35 + 0.65 * spread) - length(at) + wander; // 0 on the edge
	float froth = noise(at * 16.0 + 5.0) * 0.6 + noise(at * 37.0) * 0.4;
	float rim = smoothstep(0.02, 0.045, inside) * (1.0 - smoothstep(0.06, 0.15, inside));
	float drift = smoothstep(0.62, 0.75, noise(at * 4.0 + 11.0)) * step(0.1, inside);
	float white = max(rim, drift * 0.7) * smoothstep(0.35, 0.65, froth);
	white *= mix(1.0, 0.75, calm);
	ALBEDO = mix(mix(shallow, deep, smoothstep(0.0, 0.3, inside)), foam, white);
	ALPHA = smoothstep(0.0, 0.04, inside) * mix(0.74, 0.95, white);
	ROUGHNESS = mix(0.12, 0.8, white);
	SPECULAR = 0.4;
}
