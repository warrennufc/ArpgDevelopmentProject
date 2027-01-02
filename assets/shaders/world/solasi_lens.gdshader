shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Emberfall Binding Lens (World & Levels, Act 4): a great burning-glass, thick, clouded and
// seedy like old crown glass, that still holds the fallen star's light: cold white at the
// wound and along the cracks, grey-blue glass everywhere else. The cracks, the bevel and the broken walls are modelled
// (solasi_lens.gd); this lights them. UV is the place on the disc, whose edge is at 1.
// Vertex red is the tone of the piece; green what it is (0 front, 0.33 bevel, 0.66 broken
// wall, 1 light in a crack); blue how deep a broken wall lies, or how far out on the bevel;
// alpha, on the front, how near a crack is. Cold light only. Original work.

uniform vec3 white_color : source_color = vec3(0.4, 0.665, 1.0);
uniform vec3 star_color : source_color = vec3(0.38, 0.57, 0.98);
uniform vec3 deep_color : source_color = vec3(0.03, 0.085, 0.27);
// The glass itself, where no star-light is held: grey, thick, old.
uniform vec3 body_color : source_color = vec3(0.32, 0.41, 0.54);
uniform vec2 wound = vec2(-0.16, 0.2);
uniform float energy = 1.0;

varying vec2 v_disc;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// The painted picture turns plain white to cream, and to grey near the edge of the screen: cold
// white has to keep enough blue to count as a colour of its own.
// Deep blue, star blue, then white as the light grows.
vec3 glow(float l) {
	vec3 c = mix(deep_color * 0.35, deep_color, smoothstep(0.0, 0.18, l));
	c = mix(c, star_color * 0.55, smoothstep(0.15, 0.5, l));
	return mix(c, white_color * 0.85, smoothstep(0.5, 1.15, l));
}

void vertex() {
	v_disc = UV;
}

void fragment() {
	vec2 p = v_disc;
	float tone = COLOR.r;
	float kind = COLOR.g;
	vec2 q = p - wound;
	float r = length(q);
	float breathe = 0.93 + 0.07 * sin(TIME * 0.8 + r * 4.0);
	vec3 light;
	if (kind > 0.9) {
		// A crack: white all through near the wound, star blue where it dies out.
		light = mix(white_color * 1.05, star_color * 1.2, smoothstep(0.25, 0.95, r)) * COLOR.b;
	} else if (kind > 0.5) {
		// The bared thickness: a white arris, then flakes going down into deep blue glass.
		float flake = noise(vec2(atan(q.y, q.x) * 34.0, r * 17.0) + tone * 9.0);
		float l = mix(0.72, 0.12, smoothstep(0.0, 0.85, COLOR.b)) * (0.55 + 0.75 * tone);
		l += 0.18 * smoothstep(0.55, 0.8, flake) * (1.0 - COLOR.b);
		light = glow(l) + white_color * 0.9 * (1.0 - smoothstep(0.02, 0.1, COLOR.b));
	} else if (kind > 0.2) {
		// The bevel: one ground face all round, paler where it looks up at the sky.
		float to_sky = 0.5 + 0.5 * dot(normalize(p), normalize(vec2(-0.6, 0.8)));
		float facet = hash(vec2(floor(atan(p.y, p.x) / TAU * 14.0), 3.0));
		light = body_color * (0.6 + 0.95 * to_sky * to_sky) * (0.9 + 0.2 * facet) * mix(1.15, 0.6, COLOR.b);
		// Its inner arris is a worn bright line.
		light += star_color * (0.15 + 0.75 * to_sky) * (1.0 - smoothstep(0.05, 0.16, COLOR.b));
	} else {
		// A thick clouded body: grey-blue, no two pieces quite alike, darker toward its edge.
		vec2 s = p + (vec2(tone, fract(tone * 7.3)) - 0.5) * 0.3;
		float cloud = noise(s * 2.4 + 4.0) * 0.6 + noise(s * 5.5) * 0.4;
		light = body_color * (0.5 + 0.8 * cloud) * (0.72 + 0.56 * tone);
		light *= 1.0 - 0.45 * smoothstep(0.35, 0.87, length(p));
		// Its far rim seen through it, a hand lower than the near one: how thick it is.
		float far = length(p - vec2(0.012, 0.05)) - 0.775;
		light *= 1.0 - 0.45 * smoothstep(0.0, 0.03, far);
		light += body_color * 0.9 * (1.0 - smoothstep(0.004, 0.014, abs(far)));
		// The star's light is held only at the wound and creeps along the cracks.
		light += glow(0.95 * exp(-r * 4.2)) * smoothstep(1.1, 0.2, r);
		light += star_color * 0.34 * COLOR.a * COLOR.a * (1.15 - r);
		// Seeds: a few blown bubbles.
		vec2 cell = s * 9.0;
		vec2 at = fract(cell) - 0.5 - (vec2(hash(floor(cell)), hash(floor(cell) + 5.0)) - 0.5) * 0.6;
		float size = 0.06 + 0.1 * hash(floor(cell) + 11.0);
		light += body_color * step(0.74, hash(floor(cell) + 23.0)) * (1.0 - smoothstep(size * 0.8, size, length(at)));
		// Flat reflections that lie still on the polish, cut off short at every crack.
		float bar = dot(p, normalize(vec2(0.62, -0.78))) + (tone - 0.5) * 0.3;
		float shine = smoothstep(0.012, 0.0, abs(bar + 0.44) - 0.085) + 0.6 * smoothstep(0.012, 0.0, abs(bar + 0.27) - 0.025);
		shine += 0.5 * smoothstep(0.012, 0.0, abs(bar - 0.42) - 0.06);
		light += body_color * 0.95 * shine;
	}
	ALBEDO = deep_color * 0.5;
	// The shine is drawn above: a lamp's own highlight stood on the glass like a moon.
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	EMISSION = light * energy * breathe;
}
