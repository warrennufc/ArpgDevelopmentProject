shader_type spatial;
render_mode cull_disabled;
// Emberfall moor and cave water (World & Levels, Act 2): peat pools under a snow sky,
// Barrowdeep's black lake and the clear rimstone pans. Still water that mirrors what
// stands over it and keeps a soft glitter where a lamp or a daylight shaft falls.
// COLOR.r carries the rim mask from the generator (1 at the shore).
//
// Godot's screen-space reflections find next to nothing under the orthographic game
// camera, so the shader walks a short mirrored ray itself. The stock highlight takes
// VIEW, which fans out from the middle of an orthographic screen and burns white
// squiggles or whole pools; light() uses the true eye. Original work.

uniform vec3 deep_color : source_color = vec3(0.02, 0.025, 0.03);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.08, 0.05);
uniform float ripple_scale = 0.9;
uniform float ripple_speed = 0.05;
uniform float ripple_strength = 0.18;
uniform vec3 sky_sheen : source_color = vec3(0.3, 0.3, 0.34);
uniform float sheen_strength = 0.18;
uniform float mirror_strength : hint_range(0.0, 1.0) = 0.6;
uniform float water_roughness : hint_range(0.0, 1.0) = 0.3;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

varying vec3 v_world;

vec3 eye_dir(vec3 view, mat4 proj) {
	return proj[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : view;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float view_z(vec2 uv, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	return v.z / v.w;
}

// Walks the mirrored ray up the screen; a is 0 where it meets nothing.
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
		float gap = view_z(uv, inv_proj) - q.z;
		if (gap > 0.04 && gap < 0.9 + s * 0.8) {
			float edge = smoothstep(0.0, 0.06, min(min(uv.x, 1.0 - uv.x), 1.0 - uv.y));
			return vec4(textureLod(screen_tex, uv, 0.0).rgb, edge * (1.0 - smoothstep(4.0, 8.0, s)));
		}
	}
	return vec4(0.0);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz * ripple_scale;
	float t = TIME * ripple_speed;
	vec2 slope = vec2(noise(p + vec2(t, t * 0.6)), noise(p * 1.9 - vec2(t * 0.8, t * 1.3))) - 0.5;
	slope *= ripple_strength;
	vec3 eye = eye_dir(VIEW, PROJECTION_MATRIX);
	vec3 flat_n = normalize((VIEW_MATRIX * vec4(slope.x * 0.2, 1.0, slope.y * 0.2, 0.0)).xyz);
	vec4 hit = mirror(VERTEX, reflect(-eye, flat_n), PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
	// Breaks in the cloud lie across the water in long soft bands, ruffled by the wind.
	vec2 across = vec2(p.x - p.y, p.x + p.y);
	float band = noise(across * vec2(0.22, 0.75) + slope * 1.5 + t * 0.4);
	band = smoothstep(0.35, 0.85, band * 0.75 + noise(across * vec2(0.9, 3.2) - t) * 0.25);
	vec3 sky = sky_sheen * sheen_strength * (0.2 + 0.8 * band) * (1.0 - COLOR.r * 0.5);
	ALBEDO = mix(deep_color, shallow_color, COLOR.r * 0.6);
	EMISSION = mix(sky, hit.rgb * 0.6, hit.a * mirror_strength);
	METALLIC = 0.0;
	ROUGHNESS = water_roughness;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
}

void light() {
	vec3 lit = LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += lit / PI;
	vec3 half_way = normalize(LIGHT + eye_dir(VIEW, PROJECTION_MATRIX));
	float a2 = pow(max(ROUGHNESS, 0.2), 4.0);
	// Ripples draw a lamp's image out into a streak toward the eye.
	vec3 off = (half_way - NORMAL) * vec3(1.0, 0.42, 0.42);
	float ndh = max(1.0 - 0.5 * dot(off, off), 0.0);
	float lobe = ndh * ndh * (a2 - 1.0) + 1.0;
	float shine = SPECULAR_AMOUNT * (LIGHT_IS_DIRECTIONAL ? 0.004 : 0.05);
	SPECULAR_LIGHT += lit * shine * min(a2 / (PI * lobe * lobe), 8.0);
}
