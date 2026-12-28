shader_type spatial;
// Emberfall dead ember crystal (World & Levels, Act 2's mines): smoke-black glass
// in six-sided prisms, with worn bright edges, fine lines running the length of
// each face and pale veils hanging inside. COLOR.rgb tints the glass; COLOR.a is
// how much ember is left in the stone, 0 dead to 1 living, shown as fire deep in
// the prism. UV.x runs 0 to 1 across a prism's face and UV.y metres along it;
// a face with UV.x at 0.5 throughout has no edges. Original work.

uniform vec3 veil_color : source_color = vec3(0.47, 0.46, 0.55);
uniform vec3 ember_color : source_color = vec3(1.0, 0.4, 0.1);
uniform float ember_energy = 2.4;
uniform vec3 edge_color : source_color = vec3(0.46, 0.52, 0.66);

varying vec3 v_world;
varying flat float v_face;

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
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// One number per flat face: the lines and veils in it are its own.
	v_face = dot(NORMAL, vec3(17.3, 5.1, 29.7));
}

void fragment() {
	// The camera is orthographic, so its own axis is the true eye direction.
	vec3 eye = INV_VIEW_MATRIX[2].xyz;
	vec3 deep = v_world - eye * 0.45;
	// Veils hang inside, long with the prism; the deeper ones slide as you walk.
	float veil = noise(vec3(UV.x * 3.0 + v_face, UV.y * 0.8, 3.0)) * 0.6 + noise(vec3(UV.x * 7.0, UV.y * 2.1, v_face)) * 0.4;
	veil = smoothstep(0.52, 0.8, veil);
	float cloud = smoothstep(0.4, 0.75, noise(deep * 1.4 + 17.0));
	vec3 col = COLOR.rgb * (0.65 + 0.7 * cloud);
	col = mix(col, veil_color * (0.3 + 0.6 * cloud), veil * 0.38);

	// Fine growth lines from root to tip, finer than a finger, gone where they would shimmer.
	float across = UV.x * 26.0;
	float line = noise(vec3(across, UV.y * 0.35, v_face)) - 0.5;
	line *= 1.0 - smoothstep(0.25, 0.7, fwidth(across));
	col *= 1.0 + 0.55 * line;

	// Flaws: a few clean breaks across the prism that catch the light as a sheet.
	float flaw = fract(UV.y * 0.7 + (UV.x - 0.5) * 0.35 * sin(v_face) + noise(vec3(v_face, 1.0, 2.0)));
	flaw = smoothstep(0.93, 0.99, flaw) * smoothstep(0.45, 0.7, noise(vec3(UV.x * 2.0, UV.y * 1.3, 8.0)));
	col = mix(col, veil_color * 0.8, flaw * 0.45);

	// Edges knocked pale, about a pixel and a half wide however far they stand.
	float rim = min(UV.x, 1.0 - UV.x) / max(fwidth(UV.x), 1e-4);
	float edge = (1.0 - smoothstep(0.7, 2.0, rim)) * step(UV.x, 1.0) * step(0.0, UV.x);
	edge *= 0.35 + 0.65 * noise(v_world * 3.1);
	col = mix(col, edge_color, edge * 0.55);

	// A living stone glows like a coal seen through smoked glass, one hairline in it.
	float vein = abs(noise(deep * 1.5 + 31.0) - 0.5);
	float coal = smoothstep(0.35, 0.8, noise(deep * 1.1 + 5.0));
	float crack = 0.42 * coal * coal + 0.55 * (1.0 - smoothstep(0.0, 0.025, vein));
	float beat = 0.8 + 0.2 * sin(TIME * 1.3 + v_world.x + v_world.z);
	ALBEDO = col;
	EMISSION = ember_color * ember_energy * (crack + edge * 0.08) * COLOR.a * beat;
	ROUGHNESS = clamp(0.14 + 0.35 * veil + 0.25 * abs(line) + 0.3 * edge, 0.0, 1.0);
	SPECULAR = 0.65;
}
