// The shape of Emberfall's house fire (World & Levels, Act 4), shared by the flame
// itself and by its image in the wet street, so both lick in step. Needs hash() and
// noise() from the file that includes it. Original work.

// rgb: colour, a: cover. `uv` as on a quad (y down), `y` up is measured from the fuel.
vec4 flame(vec2 uv, float t, float seed, float detail, vec3 core, vec3 body, vec3 rim) {
	float y = 1.0 - uv.y;
	float x = uv.x * 2.0 - 1.0;
	// It leans and snakes, more toward the tips.
	x += (noise(vec2(y * 1.7 - t * 1.2, seed)) - 0.5) * 0.8 * y;
	vec2 q = vec2(x * 1.7 * detail + seed, y * 1.9 * detail - t * 1.7);
	// Noise that bends itself: licks instead of blobs.
	q.x += (noise(q * 1.6 + vec2(0.0, -t)) - 0.5) * 0.7;
	float n = noise(q) * 0.5 + noise(q * vec2(2.3, 1.7) - vec2(0.0, t * 1.1)) * 0.32 + noise(q * vec2(4.9, 3.1) - vec2(0.0, t * 2.0)) * 0.18;
	float width = mix(0.9, 0.35, y) * smoothstep(-0.08, 0.16, y);
	float side = 1.0 - pow(clamp(abs(x) / max(width, 0.01), 0.0, 1.6), 2.0);
	float heat = side * 0.62 + (n - 0.5) * (0.9 + 1.5 * y) + 0.16 - y * 0.62;
	heat *= smoothstep(1.0, 0.86, y) * (1.0 - smoothstep(0.88, 1.0, abs(uv.x * 2.0 - 1.0)));
	vec3 c = mix(rim, body, smoothstep(0.08, 0.42, heat));
	c = mix(c, core, smoothstep(0.5, 0.95, heat + (0.35 - y) * 0.3));
	return vec4(c, smoothstep(0.0, 0.42, heat) * 0.86 * smoothstep(0.0, 0.05, y));
}
