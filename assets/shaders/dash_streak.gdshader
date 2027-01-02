shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
// The short streak behind a Dash (DodgeFx), drawn by BladeTrail: torn air and dust along his
// way, soft where it leaves his back and drawn out to a point behind. UV.x runs across it, UV.y
// from gone (0) to new (1), COLOR.a is how strong it was made there.

uniform vec3 pale : source_color = vec3(0.93, 0.9, 0.82);
uniform vec3 shade : source_color = vec3(0.42, 0.4, 0.37);
uniform float covering : hint_range(0.0, 1.0) = 0.5;

float line(float across, float at, float thin) {
	return exp(-pow((across - at) / thin, 2.0));
}

void fragment() {
	float fresh = UV.y;
	// Narrower to the back, and every line stays in its place as it thins.
	float off = abs(UV.x * 2.0 - 1.0);
	float body = 1.0 - smoothstep(0.35 * fresh, 0.15 + 0.85 * fresh, off);
	float lines = line(UV.x, 0.24, 0.05) + line(UV.x, 0.47, 0.08) + line(UV.x, 0.63, 0.03) + line(UV.x, 0.82, 0.05);
	float a = body * (0.35 + 0.65 * min(lines, 1.0));
	a *= fresh * (1.0 - smoothstep(0.8, 1.0, fresh)) * 1.6 * COLOR.a;
	a = min(a, 1.0);
	ALBEDO = mix(shade, pale, fresh) * a * 0.8;
	ALPHA = a * covering;
}
