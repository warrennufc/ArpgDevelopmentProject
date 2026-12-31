// Emberfall coast helpers (World & Levels, Act 1). Shared by the sea, the wet
// sand and the mist so waves, swash and rain agree with each other. Original work.

const float WAVE_LEN = 7.5; // metres between breakers
const float WAVE_TIME = 7.2; // seconds between breakers; divides TIME's 3600 s wrap evenly

// Toward the eye. Godot's VIEW fans out from the camera's centre even when the
// camera is orthographic, which would skew reflections toward the screen edges.
vec3 eye_dir(vec3 view, mat4 proj) {
	return proj[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : view;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

// Bends the wave fronts so no breaker runs dead parallel to the shore.
float wave_warp(vec2 p) {
	return (noise(p * 0.085) - 0.5) * 7.0 + (noise(p * 0.27 + 5.0) - 0.5) * 1.8;
}

// How far up the sand (metres past the shoreline) the swash stands right now:
// a quick run up, a slow drain back, larger where a larger breaker came in.
float swash_reach(vec2 p, float t, float warp) {
	float ph = fract(t / WAVE_TIME - warp / WAVE_LEN);
	float up = 1.0 - pow(1.0 - clamp(ph / 0.32, 0.0, 1.0), 2.0);
	float down = 1.0 - smoothstep(0.32, 1.0, ph);
	float lobes = (noise(p * 0.55) - 0.5) * 1.1 + (noise(p * 1.9) - 0.5) * 0.3;
	return 0.35 + up * down * (2.0 + 1.6 * noise(p * 0.11 + 20.0)) + lobes;
}

// One raindrop ring per cell, each on its own clock. xy: slope, z: bright rim.
vec3 rain_ring(vec2 p, float cell_size, float t) {
	vec2 q = p / cell_size;
	vec2 cell = floor(q);
	float h = hash(cell);
	float clock = t * 1.15 + h * 7.0;
	float h2 = hash(cell + floor(clock) * 17.0 + 3.1);
	vec2 c = vec2(h2, hash(cell + floor(clock) * 5.0 + 7.7)) * 0.4 + 0.3;
	vec2 d = (fract(q) - c) * cell_size;
	float r = length(d);
	float age = fract(clock);
	float rad = 0.03 + age * 0.26 * cell_size;
	float w = 0.022 + age * 0.012;
	float rim = smoothstep(w, 0.0, abs(r - rad)) * (1.0 - age) * step(0.35, h2);
	return vec3((r > 0.001 ? d / r : vec2(0.0)) * rim, rim);
}

// One layer of rain on water: a drop here and there, never one to every square. Drops
// come in all sizes, each on its own clock, and spread as wide as the drop was heavy.
vec3 rain_layer(vec2 p, float cell_size, float share, float t) {
	vec2 q = p / cell_size;
	vec2 cell = floor(q);
	float clock = t * (0.9 + 0.7 * hash(cell + 1.9)) + hash(cell) * 7.0;
	float turn = floor(clock);
	float falls = hash(cell + turn * 17.0 + 3.1);
	if (falls > share) {
		return vec3(0.0);
	}
	vec3 dice = vec3(hash(cell + turn * 5.0 + 7.7), hash(cell + turn * 11.0 + 1.3), hash(cell + turn * 3.0 + 9.4));
	float widest = cell_size * (0.1 + 0.3 * dice.z * dice.z);
	// The drop may land anywhere its ring still fits in the square.
	vec2 room = vec2(widest / cell_size + 0.06);
	vec2 d = (fract(q) - mix(room, 1.0 - room, dice.xy)) * cell_size;
	float r = length(d);
	float age = fract(clock);
	float spread = sqrt(age);
	float rim = smoothstep(0.024, 0.0, abs(r - widest * spread)) * (1.0 - age);
	// Waves break the ring: one side of it always shows more than the other.
	vec2 way = d / max(r, 0.001);
	rim *= 0.45 + 0.55 * dot(way, normalize(dice.zx - 0.5 + 0.001));
	float strike = smoothstep(0.028, 0.0, r) * smoothstep(0.12, 0.0, age);
	return vec3(way * max(rim, 0.0), max(rim, 0.0) + strike);
}

// Rain on open water or a puddle. xy: slope, z: brightness. It falls in gusts: here the
// water boils with it, a few metres on it lies nearly still.
vec3 rain_on_water(vec2 p, float t) {
	float gust = smoothstep(0.3, 0.72, noise(p * 0.23 + vec2(t * 0.11, -t * 0.07)));
	vec3 a = rain_layer(p, 0.37, 0.2 + 0.55 * gust, t);
	// The other two lie turned on the water, or the squares would show; their slopes
	// are turned back (v * m is the inverse of m * v).
	mat2 m = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	mat2 k = mat2(vec2(0.42, 0.9075), vec2(-0.9075, 0.42));
	vec3 b = rain_layer(m * p + 11.3, 0.27, 0.2 + 0.55 * gust, t * 1.13 + 0.4);
	vec3 c = rain_layer(k * p + 5.7, 0.61, 0.1 + 0.3 * gust, t * 0.8 + 2.0);
	return vec3(a.xy + b.xy * m + c.xy * k, a.z + b.z + c.z);
}
