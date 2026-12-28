shader_type spatial;
// Emberfall Barrowdeep ground (World & Levels, Act 2). The baked vertex colour
// painted with brush breakup; COLOR.a is wetness. UV2.x is how far a spot lies
// under the roof: there the floor is trodden clay over limestone with standing
// water in the dips, drip-worn calcite and grit. UV2.y is how trodden it is: feet
// wear the pattern off, so the hero and a fight stand on calm, pale ground. Original work.

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.3;
uniform vec3 wet_tint : source_color = vec3(0.55, 0.6, 0.72);
uniform vec3 rock_light : source_color = vec3(0.4, 0.4, 0.39);
uniform vec3 rock_dark : source_color = vec3(0.18, 0.18, 0.185);
uniform vec3 calcite : source_color = vec3(0.42, 0.39, 0.33);

varying vec3 v_world;
varying vec3 v_nrm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = v_world.xz;
	float under = UV2.x;
	float trod = UV2.y;
	float big = fbm(p * breakup_scale);
	float fine = fbm(p * detail_scale);
	float grit = fbm(p * 7.0);
	float broken = breakup_strength * (1.0 - 0.55 * trod);
	vec3 col = COLOR.rgb * (1.0 - broken + 2.0 * broken * big);
	col *= mix(0.86 + 0.28 * fine, 0.93 + 0.14 * fine, trod);
	float lit = clamp(dot(COLOR.rgb, vec3(0.333)) * 7.0, 0.0, 1.0);

	// Cave floor: bare rock coming through the clay, grit, and calcite crusts.
	float bare = smoothstep(0.5, 0.62, fbm(p * 0.55 + 12.0)) * under * (1.0 - 0.85 * trod);
	col = mix(col, mix(rock_dark, rock_light, fine) * (0.7 + 0.5 * grit) * lit, bare * 0.6);
	// The crust is darker than trodden flour: on the line people walk it is worn off, or
	// the hero stands on a patch of his own tone.
	float crust = smoothstep(0.62, 0.72, fbm(p * 0.8 + 40.0)) * under * 0.45 * (1.0 - smoothstep(0.8, 1.0, trod));
	col = mix(col, calcite * (0.7 + 0.5 * fine) * lit, crust);
	// Trodden pebbles: small worn stones a shade off the clay, each with a lit
	// crown and a dark seat, thick in drifts and absent where feet have passed.
	vec2 cell = p * 3.1;
	vec2 id = floor(cell);
	vec2 at = fract(cell) - 0.5 - (vec2(hash(id), hash(id + 5.3)) - 0.5) * 0.5;
	float size = 0.1 + 0.2 * hash(id + 9.7) + (fine - 0.5) * 0.12;
	float drift = smoothstep(0.46, 0.66, fbm(p * 0.7 + 25.0)) * under * (1.0 - 0.6 * trod);
	float peb = (1.0 - smoothstep(size * 0.75, size, length(at))) * step(0.55, hash(id + 2.1)) * drift;
	float seat = (1.0 - smoothstep(size, size + 0.16, length(at - vec2(0.0, 0.1)))) * step(0.55, hash(id + 2.1)) * drift;
	col *= 1.0 - 0.18 * seat;
	col = mix(col, col * (1.15 + 0.5 * hash(id + 4.4)) + rock_light * 0.05 * lit, peb * (1.0 - 1.2 * length(at)));
	// Drying clay splits into plates beside the standing water.
	vec2 mud = p * 1.5 + (big - 0.5) * 2.0;
	vec2 mi = floor(mud);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mi + vec2(float(i), float(j));
			float d = length(g + vec2(hash(g + 1.7), hash(g + 8.2)) - mud);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float dry = smoothstep(0.47, 0.6, fbm(p * 0.42 + 77.0)) * under * (1.0 - bare) * (1.0 - peb) * (1.0 - 0.55 * trod);
	col *= 1.0 - 0.45 * (1.0 - smoothstep(0.02, 0.07, d2 - d1)) * dry;

	float wet = clamp(COLOR.a + (big - 0.5) * 0.25, 0.0, 1.0);
	// Standing water in the dips under the roof.
	float dip = smoothstep(0.665, 0.715, fbm(p * 0.42 + 77.0) + (fine - 0.5) * 0.03);
	dip *= under * lit * smoothstep(0.02, 0.15, COLOR.a);
	dip *= 1.0 - smoothstep(0.35, 0.8, trod);
	wet = max(wet, dip);
	col = mix(col, col * wet_tint * 0.7, wet * 0.6);
	col = mix(col, vec3(0.03, 0.038, 0.045), dip * 0.75);

	float steep = 1.0 - normalize(v_nrm).y;
	float face = smoothstep(0.2, 0.4, steep + (big - 0.5) * 0.16) * lit * (1.0 - under * 0.5);
	col = mix(col, mix(rock_dark, rock_light, fine), face * 0.6);

	ALBEDO = col;
	// So little sky is in frame that still water needs its cold sheen painted in.
	EMISSION = vec3(0.007, 0.01, 0.015) * dip * (0.5 + big);
	ROUGHNESS = mix(mix(0.95, 0.4, wet), 0.26, dip);
	SPECULAR = mix(0.25, 0.5, wet);
	NORMAL_MAP = normalize(vec3(0.5 + (fine - 0.5) * 0.35, 0.5 + (big - 0.5) * 0.35, 1.0));
	NORMAL_MAP_DEPTH = 0.7 - 0.4 * dip;
}
