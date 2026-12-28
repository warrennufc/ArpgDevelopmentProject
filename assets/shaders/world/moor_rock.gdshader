shader_type spatial;
render_mode cull_disabled;
// Emberfall weathered granite (World & Levels, Slieve Morne): ice-smoothed
// boulders, crags and drystone. The mesh gives each stone its base colour; this
// shader adds crystals, weather stains, lichen and hair cracks, and lays snow by
// the way the surface faces, with a ragged melted edge, so a cap follows the
// stone and never cuts it flat.
//
// COLOR.a says how much snow a stone may take: 1 none, 0 a full cap. A colour that
// is already as pale as snow is left alone. Original work.

uniform vec3 lichen_grey : source_color = vec3(0.52, 0.53, 0.44);
uniform vec3 lichen_ochre : source_color = vec3(0.42, 0.36, 0.17);
uniform vec3 stain : source_color = vec3(0.17, 0.145, 0.13);
uniform vec3 snow_lit : source_color = vec3(0.8, 0.82, 0.86);
uniform vec3 snow_deep : source_color = vec3(0.57, 0.62, 0.71);
uniform float crack_amount = 0.28;

varying vec3 v_at;
varying vec3 v_up;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float c = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, c, f.z);
}

void vertex() {
	// Metres in the stone's own axes, shifted by where it stands: two copies of one
	// boulder never wear the same marks.
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_at = VERTEX * size + fract(MODEL_MATRIX[3].xyz * 0.137) * 40.0;
	v_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 up = normalize(v_up) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 c = COLOR.rgb;
	float painted = smoothstep(0.5, 0.68, min(c.r, c.b));
	float broad = noise(v_at * 0.9) * 0.6 + noise(v_at * 2.3 + 5.0) * 0.4;
	float mid = noise(v_at * 5.0);
	float grain = noise(v_at * 17.0) * 0.6 + noise(v_at * 31.0) * 0.4;
	vec3 rock = c * (0.74 + 0.3 * mid + 0.36 * grain);
	rock = mix(rock, stain * (0.45 + 1.4 * c.g), smoothstep(0.52, 0.74, broad) * 0.6);
	// Hair cracks: the zero line of a slow noise field.
	float line = abs(noise(v_at * vec3(0.9, 1.7, 0.9) + 31.0) - 0.5);
	float crack = (1.0 - smoothstep(0.006, 0.03, line)) * crack_amount;
	rock *= 1.0 - crack * 0.7;
	float spots = noise(v_at * 3.1 + 17.0) * 0.55 + mid * 0.2 + grain * 0.25;
	float lit = smoothstep(-0.3, 0.6, up.y);
	rock = mix(rock, lichen_grey * (0.6 + 0.7 * grain), smoothstep(0.58, 0.64, spots) * 0.6 * lit);
	rock = mix(rock, lichen_ochre * (0.6 + 0.8 * grain), smoothstep(0.7, 0.75, noise(v_at * 2.2 + 70.0) * 0.7 + grain * 0.3) * 0.7 * lit);
	float lie = up.y + (noise(v_at * 1.1 + 50.0) - 0.5) * 0.7 + (mid - 0.5) * 0.12 - COLOR.a * 1.4;
	float snow = smoothstep(0.5, 0.6, lie) * (1.0 - painted);
	vec3 white = mix(snow_deep, snow_lit, clamp(0.35 + 0.5 * mid + 0.4 * (up.y - 0.6), 0.0, 1.0));
	ALBEDO = mix(mix(rock, c * (0.9 + 0.15 * mid), painted), white, snow);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	vec3 slope = vec3(mid - noise(v_at * 5.0 + vec3(0.6, 0.0, 0.0)), 0.0, mid - noise(v_at * 5.0 + vec3(0.0, 0.0, 0.6)));
	slope += vec3(grain - 0.5) * 0.2;
	vec3 n = normalize(up + slope * 0.6 * (1.0 - 0.8 * max(snow, painted)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = 1.0 - crack * 0.4;
}
