shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The red ground warning of a blow (AttackRing): a growing fill, two thin dark
// edges and the red line, drawn on one mesh that lies over the ground. UV.x is the
// distance from the circle's middle in metres, seen from above, so the circle
// stays exact however the ground under it runs.

// What this pass paints: 0 the fill, 1 the dark edges, 2 the line.
uniform int part = 0;
uniform vec3 line_colour : source_color = vec3(0.878, 0.208, 0.169);
uniform vec3 fill_colour : source_color = vec3(0.45, 0.03, 0.03);
uniform vec3 edge_colour : source_color = vec3(0.02, 0.015, 0.015);
uniform float radius = 1.0;
uniform float line_width = 0.04;
uniform float edge_width = 0.04;
uniform float line_strength = 0.75;
uniform float edge_strength = 0.95;
uniform float fill_strength = 0.45;
// How far the fill has grown, 0 to 1.
uniform float share = 0.0;

// 1 between the two distances, with an edge one pixel soft.
float band(float at, float inner, float outer, float pixel) {
	return clamp((at - inner) / pixel + 0.5, 0.0, 1.0) * clamp((outer - at) / pixel + 0.5, 0.0, 1.0);
}

void fragment() {
	float at = UV.x;
	float pixel = max(fwidth(at), 0.0001);
	float inside = radius - line_width;
	if (part == 0) {
		ALBEDO = fill_colour;
		ALPHA = fill_strength * clamp((radius * share - at) / pixel + 0.5, 0.0, 1.0);
	} else if (part == 1) {
		ALBEDO = edge_colour;
		ALPHA = edge_strength * (band(at, inside - edge_width, inside, pixel)
				+ band(at, radius, radius + edge_width, pixel));
	} else {
		ALBEDO = line_colour;
		ALPHA = line_strength * band(at, inside, radius, pixel);
	}
}
