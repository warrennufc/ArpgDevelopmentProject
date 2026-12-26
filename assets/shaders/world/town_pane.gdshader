shader_type spatial;
render_mode unshaded, cull_disabled;
// Emberfall lit panes (World & Levels, Act 3): horn lanterns and candlelit glass in
// Kilfarrow. Vertex colour is the light. With cut_open it opens together with the
// wall it is set in (see town_stone.gdshader). Original work.

#include "res://assets/shaders/world/cutaway.gdshaderinc"

uniform float energy = 1.2;
uniform bool cut_open = false;
uniform float cut_above = 1.15;
uniform vec2 open_radius = vec2(10.0, 7.5);

varying vec3 v_world;
varying float v_y;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_y = VERTEX.y;
}

void fragment() {
	if (cut_open && v_y > cut_above) {
		if (cutaway_shaped(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX, open_radius) > 0.4) {
			discard;
		}
	}
	ALBEDO = clamp(COLOR.rgb, 0.0, 1.0) * energy;
}
