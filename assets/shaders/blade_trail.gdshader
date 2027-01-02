shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
// The streak behind a fast blade: a crescent with a white-hot edge that cools through ember orange
// to dark red as it ages and towards the haft. UV.x runs from the haft (0) to the edge (1), UV.y from
// gone (0) to new (1), COLOR.a is how hard the blade cut there.
// Premultiplied: partly added, partly covering, so it stays orange on pale sand and glows on dark stone.

uniform vec3 hot : source_color = vec3(1.0, 0.93, 0.74);
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.08);
uniform vec3 cooling : source_color = vec3(0.55, 0.06, 0.03);
uniform float bright = 1.6;
uniform float covering : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	float edge = UV.x;
	float fresh = UV.y;
	// thin and sharp at the new end, and the old end draws out into a point at the edge
	float body = smoothstep(1.0 - fresh, 1.0 - fresh * 0.25, edge) * smoothstep(1.0, 0.94, edge);
	float heat = edge * edge * fresh;
	vec3 glow = mix(cooling, ember, smoothstep(0.05, 0.4, heat));
	glow = mix(glow, hot, smoothstep(0.55, 0.95, heat));
	float a = body * smoothstep(0.0, 0.35, fresh) * COLOR.a;
	ALBEDO = glow * a * bright;
	ALPHA = a * covering;
}
