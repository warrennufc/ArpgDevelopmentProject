// Emberfall wet streets, shared pieces (World & Levels, Act 4): where rain stands on
// the paving, the true eye of the fixed camera, and the walk of a mirrored ray up the
// screen. The ground, its mirror pass and the flames' mirror images all use these, so
// a puddle has one shape in all three. Original work.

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

// Toward the eye. Godot's VIEW fans out from the camera's centre even when the
// camera is orthographic, which throws highlights far from the fire that made them.
vec3 eye_dir(vec3 view, mat4 proj) {
	return proj[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : view;
}

// How paved the ground is for the rain: ash (UV2.y below 0, city_ground.gdshader) soaks
// it up, so no dark water lies under a fight that needs pale ground.
// Over 1, x says how trodden the paving is; a fight's ground (over 0.75) sheds the rain
// too. city_wet.gd has the same sum for the images of the flames.
float rained_on(vec2 paved_ash) {
	float shed = 0.6 * smoothstep(0.75, 1.0, paved_ash.x - 1.0);
	return min(paved_ash.x, 1.0) * (1.0 - 0.8 * clamp(-paved_ash.y, 0.0, 1.0)) * (1.0 - shed);
}

// x: standing water, y: the film of rain on the stones, both 0 to 1. `level` is how
// much of the street stays dry and `paved` how paved the ground is. `rain` is the
// ground's baked wetness: over a half it gathers water, so puddles lie where they
// have something to mirror (city_wet.gd picks the spots). `fine` breaks the edge.
vec2 standing_water(vec2 p, float level, float paved, float rain, float fine) {
	float hollow = fbm(p * 0.16 + 51.0) * 0.72 + fbm(p * 0.52 + 7.0) * 0.28 + (fine - 0.5) * 0.06;
	hollow += smoothstep(0.45, 1.0, rain) * 0.17;
	float street = smoothstep(0.5, 0.9, paved);
	float film = 0.3 + 0.7 * smoothstep(level - 0.2, level + 0.01, hollow);
	return vec2(smoothstep(level, level + 0.022, hollow) * street, film * paved);
}
