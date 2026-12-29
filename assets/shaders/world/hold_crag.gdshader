shader_type spatial;
// Emberfall hold crag (World & Levels, Act 2): the living rock round Dunkeel. The
// blocks and the drifts on their ledges are modelled (dunkeel_crag.gd); this paints
// the stone of one block and the snow. COLOR.a is 0 on rock and 1 on a drift. Noise
// is read in the world's three axes, so nothing smears on a face seen edge-on.
// Original work.

uniform vec3 snow_color : source_color = vec3(0.72, 0.77, 0.86);
uniform vec3 lichen : source_color = vec3(0.4, 0.41, 0.33);
uniform vec3 seep_color : source_color = vec3(0.1, 0.105, 0.125);

varying vec3 v_world;
varying vec3 v_nrm;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = v_world;
	vec3 n = normalize(v_nrm);
	float broad = noise(p * 0.45);
	float mid = noise(p * 2.3 + 11.0);
	float fine = noise(p * 8.0);
	// Grain finer than a pixel turns to a weave: it fades out before that.
	float speck = mix(noise(p * 19.0), 0.5, smoothstep(0.35, 0.8, length(fwidth(p)) * 19.0));

	vec3 rock = COLOR.rgb * (0.62 + 0.3 * broad + 0.26 * mid + 0.24 * fine);
	// Quartz and mica: pale and black grains.
	rock *= 1.0 + smoothstep(0.62, 0.82, speck) * 0.45 - (1.0 - smoothstep(0.2, 0.38, speck)) * 0.3;
	// Hairline cracks that wander over a face.
	float line = abs(noise(p * vec3(0.55, 1.3, 0.55) + 40.0 + mid * 0.25) - 0.5);
	float crack = (1.0 - smoothstep(0.003, 0.018, line)) * smoothstep(0.45, 0.6, broad);
	rock *= 1.0 - 0.34 * crack;
	rock = mix(rock, lichen * (0.6 + 0.6 * fine), smoothstep(0.52, 0.85, mid * 0.5 + fine * 0.5) * 0.24);
	// Meltwater runs down from the ledges and dries dark.
	float run = noise(vec3(p.x * 1.3, p.y * 0.1, p.z * 1.3) + 5.0);
	float wet = smoothstep(0.6, 0.8, run + (fine - 0.5) * 0.12) * (1.0 - smoothstep(0.3, 0.7, n.y));
	rock = mix(rock, seep_color, wet * 0.55);

	// Thin snow on whatever leans back far enough, blown off the crowns.
	float lies = n.y + (broad - 0.5) * 0.35 + (mid - 0.5) * 0.4 + (fine - 0.5) * 0.22;
	float dusted = smoothstep(0.6, 0.78, lies) * 0.92;
	// Rime in the pores of a face that looks a little up.
	dusted = max(dusted, smoothstep(0.5, 0.75, fine * 0.7 + mid * 0.4 + n.y * 0.5 - 0.1) * smoothstep(0.1, 0.45, n.y) * 0.5);
	float snow = max(COLOR.a, dusted);
	vec3 drift = snow_color * (0.88 + 0.14 * broad + 0.05 * (fine - 0.5));

	ALBEDO = mix(rock, drift, snow);
	ROUGHNESS = mix(mix(0.86, 0.45, wet), 0.93, snow);
	SPECULAR = 0.3;
	vec3 bump = vec3(noise(p * 6.0 + 3.0), noise(p * 6.0 + 23.0), noise(p * 6.0 + 53.0)) - 0.5;
	bump += (vec3(noise(p * 7.7 + 3.0), noise(p * 7.7 + 23.0), speck) - 0.5) * 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + bump * mix(0.55, 0.08, snow), 0.0)).xyz);
}
