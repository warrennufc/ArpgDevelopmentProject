// Hero light: what lets the player find himself on any ground (issue #214). Shared by the painted,
// hair and eye shaders, so head and body stand out together. It falls on this character alone and
// leaves the ground as it is. Off (0) unless a caller asks; HeroLight sets it from the ground around him.
//  - a soft key from the upper left of the picture, which keeps the body's form,
//  - the cold rim of the art direction along the outline, strongest on the upper side.
uniform float hero_light = 0.0;
uniform vec3 hero_key_color : source_color = vec3(0.95, 0.9, 0.84);
uniform float hero_key = 1.4;
uniform vec3 hero_edge_color : source_color = vec3(0.62, 0.74, 0.92);
uniform float hero_edge = 0.14;
// He keeps his own colours in it. One flat pale line round everything and a key that lifted dark hair as
// far as skin turned him into a white statue in the warm towns.
//  - how much of the surface's own colour the edge takes,
uniform float hero_edge_tint = 0.8;
//  - colour the key gives back, which a neutral light on top of the zone's would wash out,
uniform float hero_color = 1.4;
//  - how much less of the key dark surfaces take: shorts stay darker than the shirt, hair than skin.
uniform float hero_depth = 0.4;
const float HERO_PALE = 0.3; // lightness (linear) from which a surface takes the whole key
const vec3 HERO_KEY_FROM = vec3(-0.451, 0.701, 0.552); // view space, unit length
const float HERO_SHOULDER = 1.6;

// n and v in view space; up is the normal's height in the world; brush breaks up the shading edge.
vec3 hero_glow(vec3 albedo, vec3 n, vec3 v, float up, float brush) {
	float key = smoothstep(-0.05, 1.0, dot(n, HERO_KEY_FROM) + brush);
	float edge = smoothstep(0.42, 0.75, 1.0 - clamp(dot(n, v), 0.0, 1.0));
	edge *= mix(0.35, 1.0, smoothstep(-0.6, 0.4, up));
	float luma = dot(albedo, vec3(0.299, 0.587, 0.114));
	vec3 own = max(mix(vec3(luma), albedo, hero_color), vec3(0.0));
	key *= mix(1.0, min(luma / HERO_PALE, 1.0), hero_depth);
	vec3 edge_color = hero_edge_color * mix(vec3(1.0), min(own * 2.0, vec3(1.0)), hero_edge_tint);
	vec3 glow = (own * hero_key_color * key * hero_key + edge_color * edge * hero_edge) * hero_light;
	// a shoulder: pale cloth and skin stop short of white, dark cloth keeps nearly all of its lift
	return glow / (1.0 + HERO_SHOULDER * dot(glow, vec3(0.299, 0.587, 0.114)));
}
