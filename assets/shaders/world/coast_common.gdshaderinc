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
