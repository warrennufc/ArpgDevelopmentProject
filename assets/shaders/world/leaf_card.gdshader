shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, diffuse_burley;
// Emberfall oakwood leaves (World & Levels): sprigs, fronds and grasses drawn on
// cards from one code-drawn atlas. The mesh carries the look: COLOR.rgb tints a
// card, COLOR.a is the card's own random number, and the normals point out from
// the crown's heart so a tree shades as one soft mass.
//
// Cutaway: a leaf is only ever hidden when it is high enough to cover walkable
// ground. INSTANCE_CUSTOM.x is that height for this plant, worked out by the
// level generator from the camera angle. Above it, whole cards drop out one by
// one inside the camera-side ellipse (cutaway.gdshaderinc), so nothing stipples.
// INSTANCE_CUSTOM.y is how deep in the wood the plant stands (wood_haze.gdshaderinc).
// Original work.

#include "res://assets/shaders/world/cutaway.gdshaderinc"
#include "res://assets/shaders/world/wood_haze.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway_strength = 0.02;
uniform float sway_speed = 0.8;
uniform float roughness = 0.8;
uniform float gloss = 0.2;
uniform float back_light = 0.35;
uniform bool cut_leaves = false;
uniform vec2 fight_radius = vec2(9.5, 6.2);

varying vec3 v_world;
varying float v_over;
varying float v_tall;
varying float v_hue;
varying float v_deep;
varying float v_rise;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float tall = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	float phase = world.x * 0.23 + world.z * 0.19;
	float flutter = sin(TIME * sway_speed * 3.1 + COLOR.a * 40.0) * 0.35;
	vec3 sway = vec3(sin(TIME * sway_speed + phase) + flutter, 0.0, cos(TIME * sway_speed * 0.77 + phase));
	world += sway * sway_strength * tall;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	v_world = world;
	v_deep = INSTANCE_CUSTOM.y;
	v_rise = tall;
	float reach = UV2.x > 0.0 ? UV2.x * length(MODEL_MATRIX[1].xyz) : tall;
	v_over = cut_leaves && INSTANCE_CUSTOM.x > 0.0 ? smoothstep(-0.4, 0.4, reach - INSTANCE_CUSTOM.x) : 0.0;
	v_tall = cut_leaves && INSTANCE_CUSTOM.x > 0.0 ? smoothstep(0.8, 1.5, reach) : 0.0;
	v_hue = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.99, 78.23))) * 43758.5);
}

void fragment() {
	if (!IN_SHADOW_PASS && max(v_over, v_tall) > 0.0) {
		float cut = v_over * cutaway_amount(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX);
		// Right round the hero everything tall on the camera side goes, even what
		// only covers bank, so the fight itself is always seen clean.
		cut = max(cut, v_tall * cutaway_shaped(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX, fight_radius));
		if (cut > COLOR.a * 0.98 + 0.01) {
			discard;
		}
	}
	vec4 t = texture(atlas, UV);
	ALPHA = clamp(t.a * 1.25, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(atlas, 0));
	// Each plant leans a little warmer or cooler than its neighbour.
	vec3 lean = mix(vec3(1.12, 0.97, 0.86), vec3(0.88, 1.03, 1.0), v_hue);
	ALBEDO = t.rgb * COLOR.rgb * 1.7 * lean;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = roughness;
	SPECULAR = gloss;
	if (v_deep > 0.0) {
		float haze = wood_haze(v_world, v_rise, v_deep, TIME);
		ALBEDO *= (1.0 - haze);
		EMISSION = haze_color * haze;
	}
	BACKLIGHT = ALBEDO * back_light;
}
