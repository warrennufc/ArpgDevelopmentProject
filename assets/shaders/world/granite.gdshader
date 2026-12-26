shader_type spatial;
render_mode cull_disabled;
// Emberfall granite and drystone (World & Levels). The generators bake each
// stone's base colour, foot shade and snow cap into the vertex colour; this
// shader paints the surface: speckled feldspar and mica, broad weather stains,
// lichen blotches on lit faces and a little relief, all from the position in the
// model so a stone keeps its marks wherever it stands. Snow stays clean.
// Original work.

uniform float speckle_scale = 9.0;
uniform float stain_scale = 1.3;
uniform vec3 lichen : source_color = vec3(0.5, 0.5, 0.33);
uniform vec3 stain : source_color = vec3(0.2, 0.17, 0.15);
uniform float lichen_amount = 0.5;

varying vec3 v_obj;
varying vec3 v_up;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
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
	// Scaled by the instance size, so a big boulder is not a stretched pebble.
	v_obj = VERTEX * length(MODEL_MATRIX[1].xyz) + MODEL_MATRIX[3].xyz * 0.37;
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = COLOR.rgb;
	float snow = smoothstep(0.5, 0.72, min(c.r, c.b));
	float broad = noise(v_obj * stain_scale) * 0.65 + noise(v_obj * stain_scale * 2.7) * 0.35;
	float fine = noise(v_obj * speckle_scale);
	float grain = noise(v_obj * speckle_scale * 3.1);
	vec3 rock = c * (0.72 + 0.4 * fine + 0.22 * (grain - 0.5));
	rock = mix(rock, stain * (0.5 + c.g), smoothstep(0.5, 0.78, broad) * 0.55);
	float patches = noise(v_obj * 2.4 + 17.0) * 0.6 + fine * 0.4;
	rock = mix(rock, lichen * (0.45 + 0.6 * grain), smoothstep(0.6, 0.7, patches) * lichen_amount * smoothstep(-0.1, 0.7, v_up.y));
	ALBEDO = mix(rock, c * (0.94 + 0.1 * fine), snow);
	ROUGHNESS = 0.93;
	SPECULAR = 0.25;
	vec2 slope = vec2(fine - noise(v_obj * speckle_scale + vec3(0.35, 0.0, 0.0)), fine - noise(v_obj * speckle_scale + vec3(0.0, 0.35, 0.0)));
	NORMAL = normalize(NORMAL + vec3(slope, 0.0) * 0.7 * (1.0 - snow));
}
