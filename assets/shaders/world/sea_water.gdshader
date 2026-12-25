shader_type spatial;
render_mode cull_disabled;
// Emberfall living sea (World & Levels, Act 1 coast). Cold grey-green Atlantic
// water for the open sea and the tidal channels between the dunes: a slow swell,
// surf bands that run in toward the shore and break into foam lace, rain rings
// on the surface, and a glassy finish so the overcast sky and the fires reflect
// through screen-space reflections. Original work.
//
// COLOR.r is the shore mask from the generator: 1 at the water's edge, 0 out in
// open water. Everything that moves toward the shore keys off it.

uniform vec3 deep_color : source_color = vec3(0.035, 0.06, 0.07);
uniform vec3 shallow_color : source_color = vec3(0.13, 0.15, 0.13);
uniform vec3 foam_color : source_color = vec3(0.62, 0.66, 0.67);
uniform float swell_height = 0.1;
uniform float swell_speed = 0.6;
uniform float surf_bands = 7.0;
uniform float surf_speed = 0.35;
uniform float rain_rings = 1.0;
// The game camera looks down at 35 degrees, so little sky is on screen for real
// reflections: an overcast sheen stands in where screen-space reflection has nothing.
uniform vec3 sky_sheen : source_color = vec3(0.32, 0.35, 0.38);
uniform float sheen_strength = 0.16;

varying vec3 v_world;
varying float v_shore;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// One rain ring per 0.7 m cell, each on its own clock; returns the ring's slope.
vec2 rain(vec2 p, float t) {
	vec2 cell = floor(p / 0.7);
	vec2 f = fract(p / 0.7) - 0.5;
	float h = hash(cell);
	vec2 c = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.5 - 0.25;
	float age = fract(t * 1.4 + h);
	vec2 d = f - c;
	float r = length(d);
	float ring = sin((r - age * 0.45) * 40.0) * smoothstep(0.08, 0.0, abs(r - age * 0.45)) * (1.0 - age);
	return (r > 0.001 ? d / r : vec2(0.0)) * ring;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_shore = COLOR.r;
	float t = TIME * swell_speed;
	float sw = sin(v_world.x * 0.21 + v_world.z * 0.13 + t) * 0.6 + sin(v_world.x * 0.07 - v_world.z * 0.31 + t * 0.7) * 0.4;
	// The swell flattens where the water shoals at the shore.
	VERTEX.y += sw * swell_height * (1.0 - v_shore * 0.85);
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME;
	float n1 = noise(p * 0.8 + vec2(t * 0.05, t * 0.03));
	float n2 = noise(p * 1.7 - vec2(t * 0.06, t * 0.09));
	float big = noise(p * 0.09 + vec2(t * 0.01, 0.0));
	vec2 slope = vec2(n1 - 0.5, n2 - 0.5) * 0.22;
	slope += rain(p, t) * 0.25 * rain_rings;
	slope += rain(p * 1.37 + 11.0, t + 0.5) * 0.18 * rain_rings;
	float s = v_shore;
	// Surf: bands that travel shoreward and break up into lace near the edge.
	float band = sin(s * surf_bands * 6.2831 - t * surf_speed * 6.2831 + big * 3.0);
	float broken = noise(p * 1.3 + vec2(0.0, t * 0.2));
	float surf = smoothstep(0.55, 0.95, band) * smoothstep(0.25, 0.7, s) * smoothstep(0.35, 0.7, broken);
	float lace = smoothstep(0.78, 0.97, s) * smoothstep(0.3, 0.6, noise(p * 2.6 + t * 0.15));
	float foam = clamp(surf * 0.8 + lace, 0.0, 1.0);
	vec3 water = mix(deep_color, shallow_color, clamp(s * 0.85 + (big - 0.5) * 0.25, 0.0, 1.0));
	ALBEDO = mix(water, foam_color, foam);
	float glint = smoothstep(0.6, 0.9, noise(p * 0.3 + vec2(t * 0.08, 0.0)));
	EMISSION = sky_sheen * sheen_strength * (0.4 + 0.6 * glint) * (1.0 - foam);
	ROUGHNESS = mix(0.05, 0.7, foam);
	SPECULAR = mix(0.6, 0.3, foam);
	NORMAL_MAP = normalize(vec3(0.5 + slope.x, 0.5 + slope.y, 1.0));
}
