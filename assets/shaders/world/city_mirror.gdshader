shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Emberfall wet mirror (World & Levels, Act 4). A second, additive pass over the city
// ground (and over open water, with `flood`): rain standing on the setts shows what
// stands behind it, burning windows, the Binding Lens, lamps, walls, the hero, and
// where nothing does, the smoky dusk.
//
// Godot's screen-space reflections give next to nothing under the orthographic game
// camera, so the shader walks a short mirrored ray itself, and only where there is
// water: dry ground leaves at the first test. Flames are see-through, so they are not
// in the picture it reads; city_flame_mirror.gdshader lays theirs down. Original work.

#include "res://assets/shaders/world/city_wet.gdshaderinc"

uniform float puddle_level = 0.6;
// 1: the whole surface is water (the fosse, the leat), with a wind ripple on it.
uniform float flood : hint_range(0.0, 1.0) = 0.0;
// What standing water keeps of the picture, and of the bare sky.
uniform float mirror_strength = 0.75;
uniform vec3 sky_color : source_color = vec3(0.2, 0.2, 0.25);
uniform float sky_strength = 0.13;
// What the film of rain on the stones keeps of it.
uniform float damp_strength = 0.24;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

const int STEPS = 20;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float view_z(vec2 uv, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	return v.z / v.w;
}

vec2 to_screen(vec3 q, mat4 proj) {
	vec4 c = proj * vec4(q, 1.0);
	return c.xy / c.w * 0.5 + 0.5;
}

// Walks the mirrored ray up the screen; a is 0 where it meets only sky.
vec4 mirror(vec3 from, vec3 dir, mat4 proj, mat4 inv_proj) {
	float s = 0.0;
	float len = 0.15;
	for (int i = 0; i < STEPS; i++) {
		s += len;
		vec3 q = from + dir * s;
		vec2 uv = to_screen(q, proj);
		if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
			return vec4(0.0);
		}
		float gap = view_z(uv, inv_proj) - q.z;
		if (gap > 0.05 && gap < 0.6 + len * 1.5) {
			float lo = s - len;
			float hi = s;
			for (int k = 0; k < 4; k++) {
				float mid = (lo + hi) * 0.5;
				vec3 qm = from + dir * mid;
				vec2 um = to_screen(qm, proj);
				if (view_z(um, inv_proj) - qm.z > 0.05) {
					hi = mid;
					uv = um;
				} else {
					lo = mid;
				}
			}
			float edge = smoothstep(0.0, 0.05, min(min(uv.x, 1.0 - uv.x), 1.0 - uv.y));
			// One wild pixel must not become a white disc in the bloom.
			vec3 seen = min(textureLod(screen_tex, uv, 0.0).rgb, vec3(2.5));
			return vec4(seen, edge * (1.0 - smoothstep(9.0, 14.0, hi)));
		}
		len *= 1.155;
	}
	return vec4(0.0);
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME;
	vec2 water = vec2(1.0 - smoothstep(0.75, 1.0, COLOR.r) * 0.6, 0.0);
	if (flood < 0.5) {
		water = standing_water(p, puddle_level, UV2.x, COLOR.a, fbm(p * 2.6));
	}
	float keep = max(water.x, water.y * damp_strength);
	if (keep < 0.01) {
		discard;
	}
	// Wind on open water; on the street a breath of it, and the round tops of the
	// damp setts, which smear the picture down the street.
	vec2 slope = (vec2(noise(p * 1.3 + t * 0.22), noise(p * 1.3 + 17.0 - t * 0.19)) - 0.5) * mix(0.02, 0.05, flood);
	slope += (vec2(noise(p * 4.7 - t * 0.5), noise(p * 4.7 + 40.0 + t * 0.4)) - 0.5) * mix(0.012, 0.07, flood);
	float rough = (1.0 - water.x) * (1.0 - flood);
	slope += (vec2(noise(p * 9.0), noise(p * 9.0 + 31.0)) - 0.5) * 0.34 * rough;
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 eye = eye_dir(VIEW, PROJECTION_MATRIX);
	vec3 dir = reflect(-eye, normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz));
	vec4 hit = mirror(VERTEX, dir, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	// Bands of smoke and cloud, so bare sky does not lie on the street as a flat sheet.
	vec2 c = vec2(p.x - p.y, (p.x + p.y) * 0.4);
	vec3 sky = sky_color * sky_strength * smoothstep(0.25, 0.75, fbm(c * 0.3 + t * 0.012)) * 1.7 * water.x;
	// The skin of the water catches the light along its rim.
	sky *= 1.0 + 2.2 * water.x * (1.0 - water.x) * 4.0;
	ALBEDO = mix(sky, hit.rgb * mirror_strength, hit.a) * keep;
}
