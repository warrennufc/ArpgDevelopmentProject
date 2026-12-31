shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Emberfall still water (World & Levels, Act 3): the abbey's drowned garth and stew
// ponds. Black peat water that mirrors what stands over it (lit panes, blossoms, the
// broken walls), under rafts of duckweed, a scum line at the rim and rings of rain.
// COLOR.r is the rim mask from the level generator (1 at the shore).
//
// Reflections: Godot's screen-space reflections give next to nothing under the
// orthographic game camera, so the shader walks a short reflected ray itself, as
// Act 1's sea does (sea_water.gdshader). Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform vec3 deep_color : source_color = vec3(0.028, 0.034, 0.04);
uniform vec3 shallow_color : source_color = vec3(0.13, 0.105, 0.075);
uniform vec3 weed_color : source_color = vec3(0.27, 0.3, 0.15);
uniform vec3 sky_color : source_color = vec3(0.36, 0.34, 0.46);
uniform float sheen_strength = 0.16;
uniform float mirror_strength = 0.85;
// Share of the water under duckweed, 0 to 1.
uniform float weed_cover : hint_range(0.0, 1.0) = 0.4;
// How much more of it gathers at the shore.
uniform float weed_rim = 0.16;

// Metres along the mirrored ray where what it shows has faded out.
uniform float mirror_reach = 8.0;
// Rings of rain on it, 0 to 1.
uniform float rain = 1.0;
// The bright west lying in long calm lanes across the view, and its colour.
uniform float gleam = 0.0;
// Where a lane begins, 0 to 1: higher leaves fewer of them, with more black between.
uniform float gleam_from = 0.5;
uniform vec3 gleam_color : source_color = vec3(0.6, 0.5, 0.55);

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 view_at(vec2 uv, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	return v.xyz / v.w;
}

// Walks the mirrored ray up the screen; a is 0 where it meets only sky.
vec4 mirror(vec3 from, vec3 dir, mat4 proj, mat4 inv_proj) {
	float s = 0.0;
	float len = 0.16;
	for (int i = 0; i < 10; i++) {
		s += len;
		len *= 1.27;
		vec3 q = from + dir * s;
		vec4 c = proj * vec4(q, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
			return vec4(0.0);
		}
		float gap = view_at(uv, inv_proj).z - q.z;
		if (gap > 0.04 && gap < 0.9 + s * 0.8) {
			float lo = s - len / 1.27;
			float hi = s;
			for (int k = 0; k < 3; k++) {
				float mid = (lo + hi) * 0.5;
				vec3 qm = from + dir * mid;
				vec4 cm = proj * vec4(qm, 1.0);
				vec2 um = cm.xy / cm.w * 0.5 + 0.5;
				if (view_at(um, inv_proj).z - qm.z > 0.04) {
					hi = mid;
					uv = um;
				} else {
					lo = mid;
				}
			}
			float edge = smoothstep(0.0, 0.06, min(min(uv.x, 1.0 - uv.x), 1.0 - uv.y));
			return vec4(textureLod(screen_tex, uv, 0.0).rgb, edge * (1.0 - smoothstep(mirror_reach * 0.5, mirror_reach, hi)));
		}
	}
	return vec4(0.0);
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME;
	vec2 slope = vec2(noise(p * 0.9 + t * 0.09), noise(p * 0.9 + 17.0 - t * 0.07)) - 0.5;
	slope += (vec2(noise(p * 3.3 + t * 0.2), noise(p * 3.3 + 40.0 - t * 0.17)) - 0.5) * 0.4;
	vec3 rings = rain_ring(p, 0.85, t) + rain_ring(p * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) + 11.3, 0.62, t + 0.4);
	rings *= rain;
	// Duckweed gathers in rafts against the banks and breaks into crumbs at the edge.
	float raft = fbm(p * 0.34 + vec2(t * 0.004, 0.0)) + COLOR.r * weed_rim + (noise(p * 2.6) - 0.5) * 0.16;
	float crumbs = noise(p * 13.0) * 0.6 + noise(p * 27.0 + 5.0) * 0.4;
	float weed = smoothstep(0.0, 0.1, raft - (0.8 - weed_cover * 0.5) + (crumbs - 0.5) * 0.3);
	float rim = smoothstep(0.55, 0.95, COLOR.r + (noise(p * 1.7) - 0.5) * 0.5);
	vec3 water = mix(deep_color, shallow_color, rim * 0.7);
	float band = smoothstep(0.35, 0.75, noise(vec2(p.x + p.y, p.y - p.x) * vec2(0.16, 0.42) + t * 0.02));
	vec3 light = sky_color * sheen_strength * (0.45 + 0.75 * band);
	if (gleam > 0.0) {
		// Across the screen (x - z), broken by breaths of wind.
		vec2 lane = vec2(p.x - p.y, (p.x + p.y) * 2.2) * 0.06 + slope * 0.12;
		float calm = noise(lane + vec2(t * 0.006, 0.0)) * 0.7 + noise(lane * vec2(2.3, 3.7) + 6.0) * 0.3;
		light += gleam_color * gleam * smoothstep(gleam_from, 0.82, calm);
	}
	if (weed < 0.97) {
		vec3 n = normalize(vec3(slope.x * 0.035 + rings.x * 0.08, 1.0, slope.y * 0.035 + rings.y * 0.08));
		vec3 dir = reflect(-eye_dir(VIEW, PROJECTION_MATRIX), normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz));
		vec4 hit = mirror(VERTEX, dir, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		light = mix(light, hit.rgb * 0.5, hit.a * mirror_strength);
	}
	light += sky_color * rings.z * 0.22;
	vec3 leaf = weed_color * (0.55 + 0.75 * crumbs) * (0.8 + 0.4 * noise(p * 0.8 + 9.0));
	ALBEDO = mix(water, leaf, weed);
	EMISSION = light * (1.0 - weed);
	ROUGHNESS = mix(0.26, 0.9, weed);
	SPECULAR = mix(0.25, 0.1, weed);
	vec2 tilt = mix(slope * 0.16 + rings.xy * 0.3, vec2(crumbs - 0.5) * 0.35, weed);
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt.x, 1.0, tilt.y, 0.0)).xyz);
	// Deep enough to hide the bed, thin where it laps the bank.
	float depth = max(VERTEX.z - view_at(SCREEN_UV, INV_PROJECTION_MATRIX).z, 0.0);
	ALPHA = smoothstep(0.0, 0.16, depth);
}

// The stock highlight takes VIEW, which fans out under the orthographic camera and
// burns one corner of the screen white. Same highlight, with the true eye.
void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	vec3 lit = LIGHT_COLOR * ATTENUATION * facing;
	DIFFUSE_LIGHT += lit / PI;
	vec3 half_way = normalize(LIGHT + eye_dir(VIEW, PROJECTION_MATRIX));
	float a2 = pow(max(ROUGHNESS, 0.2), 4.0);
	float ndh = max(dot(NORMAL, half_way), 0.0);
	float lobe = ndh * ndh * (a2 - 1.0) + 1.0;
	SPECULAR_LIGHT += lit * SPECULAR_AMOUNT * 0.02 * min(a2 / (PI * lobe * lobe), 8.0);
}
