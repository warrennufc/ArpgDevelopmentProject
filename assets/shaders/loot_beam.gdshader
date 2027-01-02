shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The pillar of light over a rare or unique thing on the ground (GroundDrop). Turns round
// its own foot to face the camera, bright in the middle, and gone at the top.

uniform vec3 colour : source_color = vec3(0.94, 0.83, 0.35);
uniform float strength = 0.8;

void vertex() {
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(side, 0.0), vec4(up, 0.0), vec4(cross(side, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float aside = abs(UV.x - 0.5) * 2.0;
	float core = exp(-aside * aside * 40.0);
	float halo = (1.0 - aside) * (1.0 - aside) * 0.45;
	float fade = pow(UV.y, 0.8);
	ALBEDO = mix(colour, vec3(1.0), core * 0.45);
	ALPHA = strength * max(core, halo) * fade;
}
