shader_type spatial;
render_mode cull_disabled;
// Emberfall zone foliage (World & Levels). The level generator builds crowns and
// bushes as lumpy blobs with baked vertex colour; this shader breaks them into
// leaf masses: clustered leaf dapple, ragged holes at the silhouette, translucent
// back light and a slow wind sway that grows with height. Original work.

uniform float leaf_scale = 2.2;
uniform float hole_edge = 0.55;
uniform float sway_strength = 0.06;
uniform float sway_speed = 0.7;
uniform float base_height = 1.6;
#include "res://assets/shaders/world/cutaway.gdshaderinc"

varying vec3 v_world;
varying vec3 v_obj;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Distance to the nearest of a jittered lattice of points: leaf clusters.
// Searches the 2x2x2 nearest cells only (8 taps, not 27) to stay cheap on the
// minimum-spec GPU; the small seams this leaves are hidden by the dapple.
float cells(vec3 p) {
	vec3 i = floor(p - 0.5);
	vec3 f = p - i;
	float d = 4.0;
	for (int z = 0; z <= 1; z++) {
		for (int y = 0; y <= 1; y++) {
			for (int x = 0; x <= 1; x++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 r = o + hash3(i + o) - f;
				d = min(d, dot(r, r));
			}
		}
	}
	return min(sqrt(d), 1.0);
}

void vertex() {
	v_obj = VERTEX;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float above = max(VERTEX.y - base_height, 0.0);
	float phase = world.x * 0.21 + world.z * 0.17;
	vec3 sway = vec3(sin(TIME * sway_speed + phase), 0.0, cos(TIME * sway_speed * 0.8 + phase)) * sway_strength * above;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway, 0.0)).xyz;
	v_world = world;
}

void fragment() {
	if (!IN_SHADOW_PASS) {
		float cut = cutaway_amount(v_world, CAMERA_POSITION_WORLD, CAMERA_DIRECTION_WORLD, INV_VIEW_MATRIX);
		if (cut > cutaway_bayer4(FRAGCOORD.xy)) {
			discard;
		}
	}
	float c = cells(v_world * leaf_scale);
	// Facing the camera = middle of the mass, grazing = silhouette.
	float facing = abs(dot(NORMAL, VIEW));
	float edge = 1.0 - facing;
	// Ragged holes only at the silhouette, so masses read as leaves, not stone.
	if (c > mix(0.95, hole_edge, smoothstep(0.35, 0.8, edge))) {
		discard;
	}
	float dapple = 0.62 + 0.55 * (1.0 - c);
	ALBEDO = COLOR.rgb * dapple;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = COLOR.rgb * 0.35;
}
