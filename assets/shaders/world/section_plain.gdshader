shader_type spatial;
render_mode cull_disabled;
// Iron and cloth hung on a gate that opens before the hero (World & Levels): plain
// vertex colour, cut at the same height as the stone it hangs on, or it would float in
// the air (section.gdshaderinc). Original work.

#include "res://assets/shaders/world/cutaway.gdshaderinc"
#include "res://assets/shaders/world/section.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	if (!IN_SHADOW_PASS) {
		float stands = section_height(v_obj, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, MODEL_MATRIX);
		if (v_obj.y > stands) {
			discard;
		}
	}
	ALBEDO = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));  // see cave_rock (#376)
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = 0.3;
}
