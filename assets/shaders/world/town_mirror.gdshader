shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall wet mirror for Kilfarrow (World & Levels, Act 3). A second, additive pass
// over the street, like Act 4's city_mirror.gdshader: rain standing on the cobbles shows
// the lamps, lit windows, the abbess's gate and the hero, and between them the dusk.
// Dry ground leaves at the first test. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"
#include "res://assets/shaders/world/town_rain.gdshaderinc"
// People stand about in this water: taken for thick, each trailed a long ghost of himself.
#define MIRROR_THICK 0.08
#define MIRROR_PEAK 1.3
#include "res://assets/shaders/world/wet_mirror.gdshaderinc"

uniform float puddle_level = 0.575;
uniform float way_dry : hint_range(0.0, 1.0) = 1.0;
// What standing water keeps of the picture, and of the bare sky.
uniform float mirror_strength = 0.52;
uniform vec3 sky_color : source_color = vec3(0.24, 0.23, 0.3);
uniform float sky_strength = 0.1;
// What the film of rain on paved stones keeps of the picture.
uniform float damp_strength = 0.2;

varying vec3 v_world;
varying float v_up;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	// Taken before any discard or branch: past those a graphics card may give any number.
	vec3 dx = dFdx(VERTEX) * 0.5;
	vec3 dy = dFdy(VERTEX) * 0.5;
	if (COLOR.a < 0.35 || COLOR.a > 0.85) {
		discard;
	}
	vec2 p = v_world.xz;
	float t = TIME;
	float big = noise(p * 0.31) * 0.6 + noise(p * 0.83 + 5.0) * 0.4;
	float small = noise(p * 2.7 + 11.0);
	float worn = way_worn(UV2.y, p, big, noise(p * 1.35 + 31.0), small, way_dry);
	float hollow = hollow_at(p, small, worn * way_dry, way_limed(UV2.y)) + gathered(COLOR.a, p);
	float water = standing(hollow, puddle_level, COLOR.a, v_up);
	float damp = smoothstep(puddle_level - 0.16, puddle_level, hollow) * smoothstep(0.5, 0.9, UV2.x);
	float keep = max(water, damp * damp_strength * smoothstep(0.35, 0.6, COLOR.a));
	if (keep < 0.01) {
		discard;
	}
	// A breath of wind and the drizzle's rings on the water; on the damp cobbles their
	// round tops, which smear the picture down the street.
	vec2 slope = (vec2(noise(p * 1.3 + t * 0.22), noise(p * 1.3 + 17.0 - t * 0.19)) - 0.5) * 0.02;
	slope += (vec2(noise(p * 4.7 - t * 0.5), noise(p * 4.7 + 40.0 + t * 0.4)) - 0.5) * 0.012;
	vec3 rings = rain_ring(p, 0.9, t) * water;
	slope += rings.xy * 0.05;
	slope += (vec2(noise(p * 9.0), noise(p * 9.0 + 31.0)) - 0.5) * 0.34 * (1.0 - water);
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 eye = eye_dir(VIEW, PROJECTION_MATRIX);
	vec3 dir = reflect(-eye, normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz));
	float calm = smoothstep(0.2, 0.8, water);
	vec4 hit = mirror(VERTEX, dir, calm, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	if (calm > 0.5) {
		// Three more rays inside the pixel, so thin things in the water have clean edges.
		hit.rgb *= hit.a;
		for (int i = 0; i < 3; i++) {
			vec3 at = VERTEX + (i == 1 ? vec3(0.0) : dx) + (i == 0 ? vec3(0.0) : dy);
			vec4 more = mirror(at, dir, calm, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
			hit += vec4(more.rgb * more.a, more.a);
		}
		hit = vec4(hit.rgb / max(hit.a, 0.001), hit.a * 0.25);
	}
	// Slow bands of cloud, and a bright skin along the water's rim.
	vec2 c = vec2(p.x - p.y, (p.x + p.y) * 0.4);
	vec3 sky = sky_color * sky_strength * (0.35 + smoothstep(0.25, 0.75, fbm(c * 0.3 + t * 0.012))) * water;
	sky *= 1.0 + 6.0 * water * (1.0 - water) + rings.z * 1.6;
	ALBEDO = mix(sky, hit.rgb * mirror_strength, hit.a) * keep;
}
