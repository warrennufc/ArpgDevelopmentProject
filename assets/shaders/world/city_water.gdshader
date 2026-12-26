shader_type spatial;
render_mode cull_disabled;
// Emberfall town ditch (World & Levels, Act 4): standing water in the fosse under
// the walls. Silty brown at the edge and slate-dark in the middle, with a film of
// fallen ash, a slow wind ripple and the smoky dusk lying on it, so it reads as
// water and never as a hole. Fires on the bank glint in it. Original work.

uniform vec3 deep_color : source_color = vec3(0.035, 0.045, 0.06);
uniform vec3 silt_color : source_color = vec3(0.17, 0.13, 0.085);
uniform vec3 scum_color : source_color = vec3(0.3, 0.28, 0.235);
uniform vec3 sky_low : source_color = vec3(0.42, 0.37, 0.38);
uniform vec3 sky_high : source_color = vec3(0.16, 0.18, 0.25);
uniform float sheen = 0.26;
// How much ash floats on it: 0 none, 1 rafts against both banks.
uniform float ash : hint_range(0.0, 1.0) = 1.0;
// A current (metres a second, world x and z) that draws the ripple out along it.
uniform vec2 flow = vec2(0.0, 0.0);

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

// Height of the wind ripple, drawn out across the wind.
float ripple(vec2 p, float t) {
	if (dot(flow, flow) > 0.0) {
		vec2 f = normalize(flow);
		vec2 r = vec2(dot(p, vec2(-f.y, f.x)) * 2.4, dot(p, f) * 0.55 - t * length(flow));
		r.x += (noise(r * 0.7) - 0.5) * 1.6;
		return noise(r) * 0.65 + noise(r * vec2(2.3, 2.9) + 9.0) * 0.35;
	}
	vec2 q = vec2(p.x * 0.8 + p.y * 0.6, (p.y * 0.8 - p.x * 0.6) * 2.6);
	return noise(q * 0.7 + vec2(t * 0.2, t * 0.5)) * 0.8 + noise(q * 2.1 - vec2(t * 0.5, 0.0)) * 0.2;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME;
	const float d = 0.06;
	float h = ripple(p, t);
	vec2 slope = vec2(ripple(p + vec2(d, 0.0), t) - h, ripple(p + vec2(0.0, d), t) - h) / d;
	// COLOR.r is 1 at the shore and 0 in the middle.
	float shore = COLOR.r;
	// Ash gathers in rafts that drift against the banks.
	float raft = fbm(p * 0.55 + vec2(t * 0.012, 0.0)) + shore * 0.2 + (fbm(p * 3.1) - 0.5) * 0.24;
	float scum = smoothstep(0.56, 0.66, raft) * ash;
	vec3 col = mix(deep_color, silt_color, smoothstep(0.1, 1.0, shore));
	col = mix(col, scum_color * (0.5 + 0.6 * noise(p * 9.0)), scum * 0.75);
	// The camera sees the sky mirrored at a fixed angle; ripples tip it between
	// the bright band over the horizon and the dark above.
	float tip = clamp(0.42 + (slope.x + slope.y) * 0.3, 0.0, 1.0);
	vec3 mirrored = mix(sky_high, sky_low, tip * tip);
	float clear_water = (1.0 - scum) * (1.0 - smoothstep(0.55, 1.0, shore) * 0.7);
	ALBEDO = col;
	EMISSION = mirrored * sheen * clear_water;
	ROUGHNESS = mix(0.08, 0.85, scum);
	SPECULAR = mix(0.7, 0.2, scum);
	NORMAL = normalize((VIEW_MATRIX * vec4(-slope.x * 0.1, 1.0, -slope.y * 0.1, 0.0)).xyz);
}
