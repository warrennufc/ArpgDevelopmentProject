// Hero light: what lets the player find himself on any ground (issue #214). Shared by the painted,
// hair and eye shaders, so head and body stand out together. It falls on this character alone and
// leaves the ground as it is. Off (0) unless a caller asks; HeroLight sets it from the ground around him.
//  - a soft key from the upper left of the picture, which keeps the body's form,
//  - the cold rim of the art direction along the outline, strongest on the upper side.
uniform float hero_light = 0.0;
uniform vec3 hero_key_color : source_color = vec3(0.95, 0.9, 0.84);
uniform float hero_key = 1.0;
uniform vec3 hero_edge_color : source_color = vec3(0.62, 0.74, 0.92);
uniform float hero_edge = 0.16;
const vec3 HERO_KEY_FROM = vec3(-0.451, 0.701, 0.552); // view space, unit length
const float HERO_SHOULDER = 1.6;

// n and v in view space; up is the normal's height in the world; brush breaks up the shading edge.
vec3 hero_glow(vec3 albedo, vec3 n, vec3 v, float up, float brush) {
	float key = smoothstep(-0.05, 1.0, dot(n, HERO_KEY_FROM) + brush);
	float edge = smoothstep(0.42, 0.75, 1.0 - clamp(dot(n, v), 0.0, 1.0));
	edge *= mix(0.35, 1.0, smoothstep(-0.6, 0.4, up));
	vec3 glow = (albedo * hero_key_color * key * hero_key + hero_edge_color * edge * hero_edge)
			* hero_light;
	// a shoulder: pale cloth and skin stop short of white, dark cloth keeps nearly all of its lift
	return glow / (1.0 + HERO_SHOULDER * dot(glow, vec3(0.299, 0.587, 0.114)));
}
