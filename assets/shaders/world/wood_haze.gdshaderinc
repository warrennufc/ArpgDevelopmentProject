// Emberfall wood haze (World & Levels): the dusk mist that stands between the trees.
// The game camera is orthographic, so distance never fades anything and a dense wood
// turns into one busy pattern. Here depth is the way into the wood instead: the level
// generator says how deep each plant and each patch of ground stands (0 on the road's
// edge, 1 well inside), and the mist takes the foot of the wood and leaves the crowns
// and the road clear. It drifts, slowly. Original work.

uniform vec3 haze_color : source_color = vec3(0.145, 0.168, 0.23);
uniform float haze_strength : hint_range(0.0, 1.0) = 0.8;
// Metres above the ground where the mist has thinned to nothing.
uniform float haze_top = 5.0;

float haze_hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 23758.5453);
}

float haze_noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(haze_hash(i), haze_hash(i + vec2(1, 0)), f.x), mix(haze_hash(i + vec2(0, 1)), haze_hash(i + vec2(1, 1)), f.x), f.y);
}

// How much of a point the mist hides: deep 0..1, up = metres above the ground there.
float wood_haze(vec3 world, float up, float deep, float time) {
	vec2 p = world.xz + vec2(time * 0.22, time * -0.13);
	// Banks of it a few metres across, torn at their edges, with the floor between.
	float bank = haze_noise(p * 0.17) * 0.55 + haze_noise(p * 0.45 + 9.0) * 0.3 + haze_noise(p * 1.3 + 4.0) * 0.15;
	float low = 1.0 - smoothstep(0.0, haze_top * (0.55 + 0.9 * bank), up);
	return clamp(deep, 0.0, 1.0) * low * haze_strength * mix(0.3, 1.0, smoothstep(0.3, 0.68, bank));
}
