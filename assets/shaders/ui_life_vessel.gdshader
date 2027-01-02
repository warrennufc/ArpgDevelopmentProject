shader_type canvas_item;
// Blood in a round glass: a level that sways a little, a pale part for what the last blow
// took, and a ring of cold light for a Mana Barrier. All shares run from 0 to 1.
uniform float share = 1.0;
uniform float trail = 1.0;
uniform float barrier = 0.0;
uniform float low = 0.0;
uniform float seconds = 0.0;
uniform vec3 deep : source_color = vec3(0.07, 0.006, 0.006);
uniform vec3 blood : source_color = vec3(0.36, 0.034, 0.026);
uniform vec3 lost : source_color = vec3(0.66, 0.47, 0.36);
uniform vec3 cold : source_color = vec3(0.5, 0.74, 0.92);

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(0.0, 1.0, 57.0, 58.0) + dot(i, vec2(1.0, 57.0))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

float cloud(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 9.1) * 0.15;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float up = (1.0 - at.y) / 2.0;
	float sway = sin(at.x * 3.2 + seconds * 1.3) * 0.008 + sin(at.x * 7.0 - seconds * 1.9) * 0.004;
	// The glass narrows at top and bottom: the same share always looks like the same share.
	float level = mix(-0.02, 1.02, share) + sway;
	float old_level = mix(-0.02, 1.02, trail) + sway;
	float ball = sqrt(max(1.0 - r * r, 0.0));

	vec3 glass = vec3(0.016, 0.013, 0.013) * (0.6 + ball);
	float swirl = cloud(at * 2.3 + vec2(seconds * 0.05, -seconds * 0.11));
	swirl = cloud(at * 3.0 + swirl * 1.6 + vec2(0.0, -seconds * 0.07));
	vec3 full = mix(deep, blood, smoothstep(0.15, 0.85, swirl) * 0.75 + 0.25 * ball);
	full *= 0.45 + 0.75 * ball;
	full *= 1.0 + low * 0.45 * sin(seconds * 5.2);
	float surface = smoothstep(0.035, 0.0, abs(up - level)) * step(0.005, share) * step(share, 0.995);
	vec3 c = glass;
	c = mix(c, lost * (0.35 + 0.4 * ball), step(up, old_level));
	c = mix(c, full, smoothstep(level + 0.006, level - 0.006, up));
	c += vec3(0.5, 0.13, 0.07) * surface * ball * 0.6;
	// One window's light on the glass, high and to the left like all the frames.
	c += vec3(0.5, 0.46, 0.42) * smoothstep(0.34, 0.0, length((at - vec2(-0.36, -0.5)) * vec2(1.0, 1.9))) * 0.2;
	float round_it = atan(at.x, -at.y) / TAU;
	round_it = round_it < 0.0 ? round_it + 1.0 : round_it;
	float band = smoothstep(0.86, 0.9, r) * smoothstep(0.995, 0.95, r) * step(round_it, barrier);
	c = mix(c, cold * (0.75 + 0.25 * sin(round_it * 60.0 + seconds)), band * 0.85);
	COLOR = vec4(c, smoothstep(1.0, 0.985, r));
}
