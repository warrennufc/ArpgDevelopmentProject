shader_type spatial;
render_mode unshaded, cull_disabled;
// Emberfall lit panes (World & Levels, Act 3): horn lanterns and candlelit glass in
// Kilfarrow. Vertex colour is the light. With cut_open it opens together with the
// wall it is set in (see town_stone.gdshader). Original work.

#include "res://assets/shaders/world/cutaway.gdshaderinc"
#include "res://assets/shaders/world/section.gdshaderinc"

uniform float energy = 1.2;
uniform bool cut_open = false;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	if (cut_open) {
		float stands;
		if (gate_half.x > 0.0) {
			stands = section_height(v_obj, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, MODEL_MATRIX);
		} else {
			// As the dressed frame round it.
			vec3 hero = CAMERA_POSITION_WORLD - normalize(INV_VIEW_MATRIX[2].xyz) * focus_distance;
			stands = core_top(core_stone(v_obj.xz), hero, INV_VIEW_MATRIX, MODEL_MATRIX);
		}
		if (v_obj.y > stands || section_under_bed(v_obj, stands, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, MODEL_MATRIX)) {
			discard;
		}
	}
	ALBEDO = clamp(COLOR.rgb, 0.0, 1.0) * energy;
}
