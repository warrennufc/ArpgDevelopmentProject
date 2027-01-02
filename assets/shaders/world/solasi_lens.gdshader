shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Emberfall Binding Lens (World & Levels, Act 4): a great burning-glass, thick, swirled and
// seedy like old crown glass, that still holds the fallen star's light: cold white at the
// wound, deep blue at its edge. The cracks, the bevel and the broken walls are modelled
// (solasi_lens.gd); this lights them. UV is the place on the disc, whose edge is at 1.
// Vertex red is the tone of the piece; green what it is (0 front, 0.33 bevel, 0.66 broken
// wall, 1 light in a crack); blue how deep a broken wall lies, or how far out on the bevel;
// alpha, on the front, how near a crack is. Cold light only. Original work.

uniform vec3 white_color : source_color = vec3(0.4, 0.665, 1.0);
uniform vec3 star_color : source_color = vec3(0.38, 0.57, 0.98);
uniform vec3 deep_color : source_color = vec3(0.03, 0.085, 0.27);
uniform vec2 wound = vec2(0.2, 0.22);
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
		light = mix(white_color * 1.05, star_color * 1.2, smoothstep(0.25, 0.95, r));
	} else if (kind > 0.5) {
		// The bared thickness: a white arris, then flakes going down into deep blue glass.
		float flake = noise(vec2(atan(q.y, q.x) * 34.0, r * 17.0) + tone * 9.0);
		float l = mix(0.72, 0.12, smoothstep(0.0, 0.85, COLOR.b)) * (0.55 + 0.75 * tone);
		l += 0.18 * smoothstep(0.55, 0.8, flake) * (1.0 - COLOR.b);
		light = glow(l) + white_color * 0.9 * (1.0 - smoothstep(0.02, 0.1, COLOR.b));
	} else if (kind > 0.2) {
		// The bevel: ground flat in long facets, dark, each throwing the star back its own way.
		float a = atan(p.y, p.x) / TAU * 30.0;
		float facet = hash(vec2(floor(a), 3.0));
		float to_sky = 0.5 + 0.5 * dot(normalize(p), normalize(vec2(-0.6, 0.8)));
		float l = 0.05 + 0.16 * facet + 0.3 * to_sky * to_sky * step(0.35, facet);
		l *= mix(1.15, 0.45, COLOR.b);
		light = glow(l);
		// Its inner arris is the brightest line of the rim.
		light += mix(star_color, white_color, to_sky) * 0.7 * (1.0 - smoothstep(0.04, 0.13, COLOR.b)) * (0.35 + 0.65 * to_sky);
	} else {
		// Each piece shows the swirls behind it a little shifted.
		vec2 s = p + (vec2(tone, fract(tone * 7.3)) - 0.5) * 0.3;
		vec2 eye = s - vec2(-0.12, -0.06);
		float turn = atan(eye.y, eye.x);
		float ring = length(eye) + 0.16 * (noise(s * 2.3) - 0.5) + 0.02 * sin(turn * 3.0);
		// Crown glass: spun from the middle, so its cords run round it.
		float cords = mix(0.5, noise(vec2(ring * 15.0, 7.0) + eye * 1.6), smoothstep(0.04, 0.3, ring));
		float fine = noise(vec2(ring * 42.0, 3.0) + eye * 4.0);
		float cloud = noise(s * 3.1 + 4.0) * 0.65 + noise(s * 7.0) * 0.35;
		float heart = exp(-r * 2.5);
		float l = 0.07 + 0.95 * heart;
		l *= 0.62 + 0.5 * cords + 0.24 * fine * cloud;
		l *= 0.5 + 0.95 * tone;
		l += 0.16 * smoothstep(0.55, 0.8, cloud) * smoothstep(1.0, 0.2, r);
		// The thick glass takes the light toward its edge.
		l *= 1.0 - 0.55 * smoothstep(0.5, 0.87, length(p));
		// Light creeping out of the cracks.
		l += 0.3 * COLOR.a * COLOR.a * (1.1 - r);
		light = glow(l);
		// Seeds: blown bubbles, a bright rim lit from the wound's side.
		vec2 cell = s * 11.0;
		vec2 at = fract(cell) - 0.5 - (vec2(hash(floor(cell)), hash(floor(cell) + 5.0)) - 0.5) * 0.6;
		float size = 0.07 + 0.13 * hash(floor(cell) + 11.0);
		float bubble = step(0.62, hash(floor(cell) + 23.0)) * (1.0 - smoothstep(size * 0.8, size, length(at)));
		light += star_color * bubble * (0.25 + 0.9 * smoothstep(0.0, size, dot(at, -normalize(q))));
		// The sky in its polish: one broad soft bar, broken from piece to piece.
		float bar = dot(p, normalize(vec2(0.55, -0.83))) + (tone - 0.5) * 0.5 + 0.42 + p.x * p.x * 0.3;
		float shine = smoothstep(0.17, 0.02, abs(bar)) * (0.35 + 0.65 * cords);
		light += vec3(0.045, 0.13, 0.3) * shine;
	}
	ALBEDO = deep_color * 0.5;
	// The shine is drawn above: a lamp's own highlight stood on the glass like a moon.
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	EMISSION = light * energy * breathe;
}
