shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Never on a body: everything that draws the hero or an enemy carries this mark (BodyMark).
stencil_mode read, compare_not_equal, 1;

// The red ground warning of a blow (AttackRing): a growing fill, two thin dark
// edges and the red line, drawn on one mesh that lies over the ground.
//
// Where the player sees something a little higher than that ground, such as
// flagstones, a boardwalk or a kerb, the paint lies on it instead (#444). It asks the
// picture's depth what is there. Higher up than that nothing is painted, so a wall, a
// trunk or a post covers the circle and has red on its foot at most.
// The distance to the middle is measured on whatever is painted, seen from above, so
// the red still ends where the blow does.

// What this pass paints: 0 the fill, 1 the dark edges, 2 the line.
uniform int part = 0;
uniform vec3 line_colour : source_color = vec3(0.878, 0.208, 0.169);
uniform vec3 fill_colour : source_color = vec3(0.45, 0.03, 0.03);
uniform vec3 edge_colour : source_color = vec3(0.02, 0.015, 0.015);
uniform float radius = 1.0;
uniform float line_width = 0.05;
uniform float edge_width = 0.04;
uniform float line_strength = 0.9;
uniform float edge_strength = 0.95;
uniform float fill_strength = 0.45;
// How far the fill has grown, 0 to 1.
uniform float share = 0.0;
// Metres above this mesh up to which a thing still counts as ground.
uniform float tallest = 0.22;

uniform sampler2D seen_depth : hint_depth_texture, filter_nearest, repeat_disable;

varying vec3 cloth;
varying flat vec2 middle;

void vertex() {
	cloth = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	middle = MODEL_MATRIX[3].xz;
}

// 1 between the two distances, with an edge one pixel soft.
float band(float at, float inner, float outer, float pixel) {
	return clamp((at - inner) / pixel + 0.5, 0.0, 1.0) * clamp((outer - at) / pixel + 0.5, 0.0, 1.0);
}

void fragment() {
	// The soft edge comes from the smooth mesh, not from the stones and their steps.
	float pixel = max(fwidth(distance(cloth.xz, middle)), 0.0001);
	vec3 up = normalize(cross(dFdx(cloth), dFdy(cloth)));
	vec4 seen = INV_PROJECTION_MATRIX
			* vec4(SCREEN_UV * 2.0 - 1.0, texture(seen_depth, SCREEN_UV).r, 1.0);
	seen.xyz /= seen.w;
	float at = distance(cloth.xz, middle);
	// A slope so steep that the camera sees only its back hides itself.
	float shown = step(0.0, dot(up * sign(up.y), INV_VIEW_MATRIX[2].xyz));
	if (seen.z > VERTEX.z) {
		vec3 top = (INV_VIEW_MATRIX * vec4(seen.xyz, 1.0)).xyz;
		// Straight up from the slope the mesh has here.
		float height = dot(top - cloth, up) / up.y;
		shown *= clamp((tallest - height) / 0.01 + 1.0, 0.0, 1.0);
		at = distance(top.xz, middle);
	}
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
	ALPHA *= shown;
}
