shader_type spatial;
render_mode cull_disabled;
// Emberfall (World & Levels, Act 3): the Thorn Abbess's great blossoms. Crumpled
// pale bramble petals lit from inside by the violet at their heart: dark in the
// throat, bright round it, veined and bruised toward a ragged pale rim. UV.x runs
// across one petal (0..1), UV.y from throat to rim; vertex colour red is a number
// for the petal. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.6, 0.5, 0.66);
uniform vec3 deep : source_color = vec3(0.3, 0.12, 0.62);
uniform float energy = 0.72;

void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float v = clamp(UV.y, 0.0, 1.0);
	float id = COLOR.r * 31.0;
	// Veins leave the throat together and fan out to the rim.
	float fan = u * (5.5 - 1.5 * v) + (noise(vec2(v * 5.0 + id, id)) - 0.5) * 0.8;
	float vein = smoothstep(0.34, 0.5, abs(fract(fan) - 0.5)) * (1.0 - 0.55 * v);
	float bruise = smoothstep(0.5, 0.72, noise(vec2(u * 3.5 + id, v * 5.0)));
	float rim = smoothstep(0.86, 1.0, max(v, abs(u) * 0.97));
	vec3 col = mix(deep, pale, smoothstep(0.1, 0.85, v));
	col *= 1.0 - 0.5 * vein;
	col = mix(col, deep * 0.8, bruise * 0.4);
	// Dusky toward the rim, so whoever stands before a flower is what shows.
	col *= 1.0 - 0.45 * smoothstep(0.45, 1.0, v);
	col = mix(col, vec3(0.16, 0.1, 0.14), rim * 0.55);
	ALBEDO = col;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	// Lit through from the heart: strongest just past the throat.
	float glow = smoothstep(0.0, 0.16, v) * (1.0 - 0.72 * smoothstep(0.2, 1.0, v));
	EMISSION = col * (0.1 + glow) * energy;
	BACKLIGHT = pale * 0.3;
}
