shader_type spatial;
// Emberfall zone bark (World & Levels): vertex-coloured trunks and limbs for
// the level generator's oaks and drowned snags, with the camera-side cutaway
// (cutaway.gdshaderinc). The foot of each trunk, below keep_height in the
// mesh's own space, stays solid so the wood still reads as standing trees
// while the limbs over the fight view dither away. Original work.

#include "res://assets/shaders/world/cutaway.gdshaderinc"

uniform float roughness = 0.9;
uniform float keep_height = 1.4;

varying vec3 v_world;
varying float v_height;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_height = VERTEX.y;
}

void fragment() {
	if (!IN_SHADOW_PASS) {
		float keep = smoothstep(keep_height, keep_height + 0.8, v_height);
		float cut = keep * cutaway_amount(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX);
		if (cut > cutaway_bayer4(FRAGCOORD.xy)) {
			discard;
		}
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
}
