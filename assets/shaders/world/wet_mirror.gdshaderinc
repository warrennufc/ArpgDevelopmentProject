// The walk of a mirrored ray up the screen (World & Levels): what wet paving shows of
// the picture behind it. Shared by Act 4's streets (city_mirror.gdshader) and Kilfarrow's
// (town_mirror.gdshader). Original work.

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

const int STEPS = 20;

// How thick the things in the picture are taken to be, beyond one step of the ray, and
// the brightest a mirrored lamp may be. A street may set its own before including this.
#ifndef MIRROR_THICK
#define MIRROR_THICK 0.6
#endif
#ifndef MIRROR_PEAK
#define MIRROR_PEAK 2.5
#endif

float view_z(vec2 uv, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	return v.z / v.w;
}

vec2 to_screen(vec3 q, mat4 proj) {
	vec4 c = proj * vec4(q, 1.0);
	return c.xy / c.w * 0.5 + 0.5;
}

// Walks the mirrored ray up the screen; a is 0 where it meets only sky. `calm` is 1 on
// standing water and 0 on damp stone, whose rough skin only ever shows a soft, dim
// picture: a lamp seen sharp and full in single stones sparkled as the hero walked.
// `far` is how many metres off the thing it meets stands.
vec4 mirror_far(vec3 from, vec3 dir, float calm, mat4 proj, mat4 inv_proj, out float far) {
	far = 1000.0;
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
		if (gap > 0.05 && gap < MIRROR_THICK + len * 1.5) {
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
			far = hi;
			float edge = smoothstep(0.0, 0.05, min(min(uv.x, 1.0 - uv.x), 1.0 - uv.y));
			// One wild pixel must not become a white disc in the bloom.
			float blur = mix(3.0, min(0.4 + hi * 0.25, 1.6), calm);
			vec3 seen = min(textureLod(screen_tex, uv, blur).rgb, vec3(mix(0.32, MIRROR_PEAK, calm)));
			return vec4(seen, edge * (1.0 - smoothstep(9.0, 14.0, hi)));
		}
		len *= 1.155;
	}
	return vec4(0.0);
}

vec4 mirror(vec3 from, vec3 dir, float calm, mat4 proj, mat4 inv_proj) {
	float far;
	return mirror_far(from, dir, calm, proj, inv_proj, far);
}
