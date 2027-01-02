shader_type spatial;
render_mode cull_disabled;
// Emberfall (World & Levels, Act 3): the plaited trunks that arch over the Abbess's
// briar way, and the thorn gate. Near-black wood with a cold violet light painted along
// every upper side, so that an arch shows against a thicket as dark as itself.
// It opens before the hero (cutaway.gdshaderinc), but only close round him: the arches
// ahead stay whole and the one he has passed under never lies over him. COLOR.g =
// shade, UV in metres round and along. Original work.

#include "res://assets/shaders/world/cutaway.gdshaderinc"
#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform vec3 dark_color : source_color = vec3(0.045, 0.033, 0.05);
uniform vec3 light_color : source_color = vec3(0.2, 0.15, 0.2);
uniform vec3 edge_color : source_color = vec3(0.42, 0.37, 0.49);
uniform vec2 open_radius = vec2(5.0, 3.0);

varying vec3 v_world;
varying vec3 v_up;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	if (!IN_SHADOW_PASS) {
		float cut = cutaway_shaped(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX, open_radius);
		if (cut > 0.2 + 0.75 * noise(UV * vec2(9.0, 5.0))) {
			discard;
		}
	}
	float furrow = noise(UV * vec2(17.0, 3.0) + noise(UV * 3.0) * 1.6) * 0.65 + noise(UV * vec2(38.0, 8.0)) * 0.35;
	vec3 col = mix(dark_color, light_color, smoothstep(0.25, 0.8, furrow));
	// One broad stroke of light on top, broken where the bark is.
	float top = smoothstep(0.3, 0.85, dot(v_up, vec3(0.1, 0.9, 0.3)) + (furrow - 0.5) * 0.7);
	col = mix(col, edge_color, top * 0.75);
	// And a cold edge down both sides of an upright limb. The camera is orthographic: its
	// view never fans out, so the normal's own z will do.
	float edge = smoothstep(0.55, 0.15, abs(NORMAL.z)) * smoothstep(0.3, 0.55, furrow);
	col = mix(col, edge_color, edge * 0.5);
	col *= mix(0.6, 1.0, smoothstep(-0.8, 0.2, v_up.y));
	ALBEDO = col * COLOR.g;
	if (!FRONT_FACING) {
		ALBEDO = mix(vec3(0.03, 0.024, 0.03), vec3(0.09, 0.07, 0.075), furrow);
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
	NORMAL_MAP = vec3(0.5 + (furrow - 0.5) * 0.5, 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
}
