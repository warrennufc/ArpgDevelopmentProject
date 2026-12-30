shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Emberfall living sea (World & Levels, Act 1 coast). Cold grey Atlantic water
// for the open sea, the tidal channels and the swash that runs up the sand.
//
// Three uses, set by uniforms: the sea, a channel, and either one's "film", a
// skin of water laid on the sand that hides the terrain grid at the waterline
// and carries the swash, its foam lines and the wet sheen it leaves behind.
//
// UV.x is the distance to the shoreline in metres (negative in the water).
// UV2 on channels is distance along and across the stream.
//
// Reflections: Godot's screen-space reflections give next to nothing under the
// orthographic game camera, so the shader walks a short reflected ray (9 depth
// reads, and 7 more where it meets something) and falls back to an overcast sky tone. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform bool channel = false;
uniform bool film = false;
uniform float still = 0.0; // 1 = an inland pool: no tide, so no foam at its rim
uniform vec4 weir = vec4(0.0); // the weir's line in world xz, ends xy to zw; all 0 = none
uniform float level = 0.0;
uniform vec3 deep_color : source_color = vec3(0.075, 0.105, 0.125);
uniform vec3 shallow_color : source_color = vec3(0.17, 0.2, 0.195);
uniform vec3 foam_color : source_color = vec3(0.66, 0.7, 0.72);
uniform vec3 sky_color : source_color = vec3(0.42, 0.47, 0.52);
uniform vec3 wet_color : source_color = vec3(0.17, 0.165, 0.155);
uniform float reflect_strength = 0.72;
uniform float wave_height = 0.22;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

varying vec3 v_world;

// Height of the breakers: a steep face shoreward, a long back.
float wave_shape(float sd, float x) {
	float ph = fract(x);
	float crest = max(smoothstep(0.16, 0.0, ph), smoothstep(0.5, 1.0, ph));
	return crest * smoothstep(-22.0, -5.0, sd) * smoothstep(0.5, -1.5, sd);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!film && !channel) {
		vec2 p = v_world.xz;
		float t = TIME * 0.6;
		float swell = sin(p.x * 0.21 + p.y * 0.13 + t) * 0.6 + sin(p.x * 0.07 - p.y * 0.31 + t * 0.7) * 0.4;
		VERTEX.y += swell * 0.1 * smoothstep(-1.0, -9.0, UV.x);
		VERTEX.y += wave_shape(UV.x, (UV.x + wave_warp(p)) / WAVE_LEN - TIME / WAVE_TIME) * wave_height;
		v_world.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	}
}

vec3 view_at(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}

// Walks the mirrored ray up the screen; a is 0 where it meets only sky.
vec4 mirror(vec3 from, vec3 dir, mat4 proj, mat4 inv_proj) {
	float s = 0.0;
	float len = 0.16;
	for (int i = 0; i < 9; i++) {
		s += len;
		len *= 1.27;
		vec3 q = from + dir * s;
		vec4 c = proj * vec4(q, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (uv.y > 1.0 || uv.y < 0.0 || uv.x < 0.0 || uv.x > 1.0) {
			return vec4(0.0);
		}
		float gap = view_at(uv, inv_proj).z - q.z;
		if (gap > 0.04 && gap < 0.9 + s * 0.8) {
			float lo = s - len / 1.27;
			float hi = s;
			for (int k = 0; k < 5; k++) {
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
			// Passing well behind a thing is not meeting it: such hits come and go from
			// pixel to pixel along the thing's rim, so they fade out instead.
			// The same is asked a little to either side: a leaning post is met by one pixel
			// and missed by the next, which peppered the water under it with dark dots.
			float deep = (from + dir * hi).z;
			vec2 by = vec2(0.0022, 0.0);
			vec3 gaps = vec3(view_at(uv, inv_proj).z, view_at(uv - by, inv_proj).z, view_at(uv + by, inv_proj).z) - deep;
			vec3 met = (1.0 - smoothstep(vec3(0.2), vec3(0.7), gaps)) * smoothstep(vec3(-0.7), vec3(-0.25), gaps);
			edge *= min(met.x, min(met.y, met.z));
			return vec4(textureLod(screen_tex, uv, 0.0).rgb, edge * (1.0 - smoothstep(3.0, 6.5, hi)));
		}
	}
	return vec4(0.0);
}

// Thin wandering threads, the lace foam leaves as it thins.
float threads(vec2 p, float width) {
	vec2 q = p + (vec2(noise(p * 1.3), noise(p * 1.3 + 31.0)) - 0.5) * 1.1;
	float torn = smoothstep(0.38, 0.72, noise(p * 0.9 + 50.0));
	return torn * (smoothstep(width, 0.0, abs(noise(q * 1.15) - 0.5)) + 0.7 * smoothstep(width, 0.0, abs(noise(q * 2.3 + 9.0) - 0.5)));
}

// Long bands of sky lying between the swells.
float open_sheen(vec2 p, float t) {
	vec2 q = vec2(dot(p, vec2(0.94, 0.35)) * 0.5 - t * 0.12, dot(p, vec2(0.35, -0.94)) * 0.16);
	return 0.18 + 0.5 * smoothstep(0.35, 0.75, noise(q));
}

// White water inside the break, thinning to threads as it runs up the sand.
// The sea and the film both draw it, so the terrain's edge never shows between.
float white_wash(vec2 p, float sd, float t) {
	float zone = smoothstep(-5.5, -1.0, sd) * smoothstep(2.2, -0.4, sd);
	float patch_mask = smoothstep(0.5, 0.74, fbm(p * 0.8 + vec2(-t * 0.12, t * 0.05)));
	return zone * max(threads(p * 0.75 + vec2(t * 0.08, -t * 0.05), 0.055) * 0.55, patch_mask * 0.7);
}

// The tide going out through a weir's stakes: white where it falls, torn into streaks
// down the stream. The stream runs to the left of the line from xy to zw.
float spill(vec2 p, float t) {
	vec2 run = weir.zw - weir.xy;
	float len = max(length(run), 0.001);
	vec2 dir = run / len;
	vec2 off = p - weir.xy;
	float along = dot(off, dir) + (noise(p * 0.8) - 0.5) * 0.8;
	float down = dot(off, vec2(dir.y, -dir.x));
	float reach = 5.0 + 2.6 * noise(vec2(along * 0.9, 3.0 - t * 0.1));
	float body = smoothstep(-0.4, 0.5, down) * smoothstep(reach, reach * 0.4, down);
	body *= smoothstep(-0.8, 0.8, along) * smoothstep(-0.8, 0.8, len - along);
	// Each gap between the stakes throws its own tongue, drawn out by the stream.
	float tongue = noise(vec2(along * 4.2, down * 0.5 - t * 1.1));
	float froth = noise(p * 7.0 + vec2(-dir.y, dir.x) * t * 1.4) * 0.6 + noise(p * 15.0) * 0.4;
	float lace = threads(vec2(along * 2.4, down * 0.3 - t * 0.4), 0.1);
	float fresh = smoothstep(4.6, 1.0, down); // solid at the fall, threads further out
	float white = smoothstep(0.62 - 0.5 * fresh, 0.95 - 0.35 * fresh, tongue * 0.6 + froth * 0.4);
	return body * max(white * (0.5 + 0.5 * froth), max(lace * 0.7, 0.4 * fresh));
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME;
	float sd = UV.x;
	float foam = 0.0;
	float alpha = 1.0;
	float mirror_amount = reflect_strength;
	float sheen = 0.55;
	float depth = 3.0;
	if (!film) {
		depth = max(VERTEX.z - view_at(SCREEN_UV, INV_PROJECTION_MATRIX).z, 0.0);
	}
	vec2 slope = vec2(noise(p * 1.1 + vec2(t * 0.35, t * 0.2)), noise(p * 1.1 + 17.0 - vec2(t * 0.2, t * 0.3))) - 0.5;
	slope += (vec2(noise(p * 3.1 + t * 0.6), noise(p * 3.1 + 40.0 - t * 0.5)) - 0.5) * 0.6;
	// Rings a hand across: at half a metre they read as bubbles.
	vec3 rings = rain_ring(p, 0.52, t) + rain_ring(p * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) + 11.3, 0.38, t + 0.4);
	vec3 water;

	if (channel) {
		// The tide creeping in: long scum lines and slick bands along the stream.
		vec2 s = UV2;
		float bend = noise(vec2(s.x * 0.12 - t * 0.05, s.y * 0.4)) * 2.0;
		float slick = noise(vec2(s.x * 0.3 - t * 0.12, s.y * 0.7 + bend)) * 0.65 + noise(p * vec2(1.1, 1.1) + slope * 1.5) * 0.35;
		float scum = smoothstep(0.07, 0.0, abs(noise(vec2(s.x * 0.2 - t * 0.14, s.y * 0.8 + bend + 9.0)) - 0.5));
		scum *= smoothstep(0.45, 0.75, noise(vec2(s.x * 0.45 - t * 0.12, s.y * 1.5 + 4.0)));
		foam = scum * 0.2 * smoothstep(0.3, 0.7, noise(p * 2.4));
		if (!film && weir != vec4(0.0)) {
			foam = max(foam, spill(p, t));
		}
		water = mix(deep_color, shallow_color, smoothstep(-3.2, 0.2, sd) * 0.8);
		sheen = 0.22 + 0.34 * smoothstep(0.35, 0.7, slick);
		slope *= mix(0.7, 0.35, slick);
		// The ragged waterline, kept clear of the terrain's own 1 m steps.
		float line = -0.05 + (noise(p * 0.6) - 0.5) * 0.7 + (noise(p * 2.2) - 0.5) * 0.25 + sin(t * 0.7 + s.x * 0.4) * 0.05;
		float edge = sd - line;
		float rim = smoothstep(0.16, 0.0, abs(edge + 0.14)) * smoothstep(0.25, 0.6, noise(p * 1.4 + t * 0.06)) * (1.0 - 0.93 * still);
		if (film) {
			float climb = v_world.y - level;
			float under = smoothstep(0.1, -0.02, edge);
			float low = (1.0 - smoothstep(0.35, 0.75, climb)) * COLOR.b;
			foam = max(foam * under, rim * 0.8);
			alpha = max(under * 0.96, smoothstep(1.3, 0.0, edge) * 0.4) * low * smoothstep(-0.12, 0.0, climb);
			water = mix(wet_color * 0.75, water, under);
			sheen *= mix(0.4, 1.0, under);
			mirror_amount *= under;
			rings *= under;
		} else {
			foam = max(foam, rim * 0.7);
			alpha = smoothstep(0.0, 0.2, depth);
			alpha *= COLOR.r; // lets the sea take over at the mouth
		}
	} else {
		float warp = wave_warp(p);
		float x = (sd + warp) / WAVE_LEN - t / WAVE_TIME;
		float ph = fract(x);
		float along = dot(p, vec2(0.35, -0.94));
		float near = smoothstep(-24.0, -4.0, sd);
		// Crest foam: hard along the front, torn into threads behind it.
		float ahead = ph * WAVE_LEN;
		float behind = (1.0 - ph) * WAVE_LEN;
		float id = ph < 0.5 ? floor(x) : floor(x) + 1.0;
		float strength = smoothstep(0.38, 0.68, noise(vec2(along * 0.14, id * 7.3)));
		// More of the crest breaks the nearer it comes to the sand.
		strength = max(strength, smoothstep(0.3, 0.6, noise(vec2(along * 0.2 + 4.0, id * 3.1))) * smoothstep(-9.0, -4.5, sd) * 0.8);
		strength *= smoothstep(-19.0, -7.0, sd);
		float ragged = (noise(p * 1.1 + 6.0) - 0.5) * 0.7 + (noise(p * 3.4) - 0.5) * 0.35;
		float front = ph < 0.5 ? smoothstep(0.28, 0.0, ahead + ragged - 0.1) : 1.0;
		float body = front * (ph < 0.5 ? 1.0 : smoothstep(1.15, 0.1, behind + ragged * 1.4));
		float tail = ph < 0.5 ? 0.0 : smoothstep(4.6, 0.4, behind);
		float lines = threads(p * 0.75 + vec2(t * 0.08, -t * 0.05), 0.055);
		foam = body * strength * (0.8 + 0.2 * noise(p * 5.0));
		foam = max(foam, smoothstep(0.12, 0.0, abs(ahead + ragged - 0.12)) * strength * 0.95);
		foam = max(foam, tail * strength * lines * 0.6);
		foam = max(foam, white_wash(p, sd, t));
		// How high on the swell this is, seen by the light: up the long back, over the
		// crest and down the face in a metre, so an unbroken wave never ends in a cut edge.
		float swell_top = ph < 0.5 ? smoothstep(1.1, 0.0, ahead) : smoothstep(0.55, 1.0, ph);
		float wave_sheen = open_sheen(p, t) + 0.25 * swell_top * near;
		vec3 wave_water = mix(deep_color, shallow_color, near * 0.55 + 0.35 * swell_top * near);
		// The face of a breaker stands in its own shade.
		wave_water *= 1.0 - 0.32 * smoothstep(2.6, 1.1, ahead) * smoothstep(0.2, 1.1, ahead) * near;
		if (film) {
			float reach = swash_reach(p, t, warp) * COLOR.b - (1.0 - COLOR.b) * 0.3;
			float edge = sd - reach;
			float under = smoothstep(0.06, -0.05, edge);
			float thin = smoothstep(-2.6, 0.0, edge);
			float lead = smoothstep(0.2, 0.0, abs(edge + 0.12)) * smoothstep(0.2, 0.5, noise(p * 1.6));
			float lace = threads(p * 0.9 + vec2(t * 0.05, 0.0), 0.05) * smoothstep(-3.4, -0.6, edge) * smoothstep(0.35, 0.65, noise(p * 0.7 + 3.0));
			// Older swashes left faint broken lines higher up the sand.
			float mark = sd - 2.5 - (noise(p * 0.4 + 8.0) - 0.5) * 2.2;
			float old = smoothstep(0.07, 0.0, abs(mark)) * smoothstep(0.45, 0.65, noise(p * 1.2 + 2.0)) * 0.35;
			foam = max(under * clamp(max(lead * 0.9 + lace * 0.6, foam * smoothstep(2.0, -0.2, sd)), 0.0, 1.0), old * COLOR.b);
			float wet = smoothstep(8.5, 1.4, sd + (noise(p * 0.35) - 0.5) * 3.0) * COLOR.b;
			water = mix(wave_water, wet_color, smoothstep(0.0, 3.0, sd) * 0.5);
			water = mix(wet_color * 0.8, water, under);
			alpha = mix(wet * 0.62, mix(0.95, 0.7, thin * smoothstep(-0.2, 1.8, sd)), under);
			alpha *= smoothstep(-0.55, -0.25, v_world.y - level) * smoothstep(0.0, 0.35, COLOR.b);
			mirror_amount *= mix(wet * 0.75, 0.9, under);
			sheen = mix(0.2 * wet, wave_sheen * mix(1.0, 0.75, smoothstep(0.0, 2.5, sd)), under);
			slope *= mix(0.12, mix(1.0, 0.45, smoothstep(-0.5, 1.5, sd)), under);
			rings *= max(under * 0.7, wet * 0.35);
		} else {
			// Far streaks of wind-blown foam on the open sea.
			vec2 w = vec2(dot(p, vec2(0.94, 0.35)) * 0.55, along * 0.12);
			foam = max(foam, smoothstep(0.03, 0.0, abs(noise(w + vec2(t * 0.03, 0.0)) - 0.5)) * smoothstep(0.55, 0.8, noise(p * 0.2 + 7.0)) * 0.22);
			water = wave_water;
			sheen = wave_sheen;
			alpha = smoothstep(0.0, 0.3, depth);
		}
	}

	foam = clamp(foam, 0.0, 1.0);
	if (film && max(alpha, foam) < 0.01) {
		discard; // most of the film is dry sand: skip its reflection march
	}
	vec3 light = sky_color * sheen * 0.42;
	float mir = mirror_amount * (1.0 - foam) * alpha;
	if (mir > 0.03) {
		vec3 n = normalize(vec3(slope.x * 0.05 + rings.x * 0.08, 1.0, slope.y * 0.05 + rings.y * 0.08));
		vec3 dir = reflect(-eye_dir(VIEW, PROJECTION_MATRIX), normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz));
		vec4 hit = mirror(VERTEX, dir, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		light = mix(light, hit.rgb * 0.32, hit.a * min(mirror_amount * 1.45, 1.0));
		water *= 1.0 - 0.9 * hit.a * mirror_amount;
	}
	light += sky_color * rings.z * 0.3;
	ALBEDO = mix(water, foam_color, foam);
	EMISSION = light * (1.0 - foam);
	ROUGHNESS = mix(0.24, 0.85, foam);
	SPECULAR = mix(0.22, 0.1, foam);
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x * 0.22 + rings.x * 0.3, 1.0, slope.y * 0.22 + rings.y * 0.3, 0.0)).xyz);
	ALPHA = clamp(max(alpha, foam * step(0.02, alpha)), 0.0, 1.0);
}

// The stock highlight takes VIEW, which fans out under the orthographic camera
// and burns one corner of the screen white. Same highlight, with the true eye.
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
