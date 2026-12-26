shader_type spatial;
// Emberfall dead ember crystal (World & Levels, Act 2's mines): smoke-black
// glass with pale veils hanging inside it. COLOR.rgb tints the glass; COLOR.a is
// how much ember is left in the stone, 0 dead to 1 living, shown as thin cracks
// of fire deep in the prism. Original work.

uniform vec3 veil_color : source_color = vec3(0.47, 0.46, 0.55);
uniform vec3 ember_color : source_color = vec3(1.0, 0.4, 0.1);
uniform float ember_energy = 2.4;
uniform vec3 edge_color : source_color = vec3(0.3, 0.38, 0.55);

varying vec3 v_world;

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

float fbm(vec3 p) {
	return noise(p) * 0.55 + noise(p * 2.2 + 3.7) * 0.3 + noise(p * 4.6 + 9.1) * 0.15;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// The camera is orthographic, so its own axis is the true eye direction.
	vec3 eye = INV_VIEW_MATRIX[2].xyz;
	vec3 near = v_world - eye * 0.12;
	vec3 deep = v_world - eye * 0.45;
	float veil = smoothstep(0.5, 0.78, fbm(near * vec3(2.4, 1.1, 2.4)));
	float cloud = smoothstep(0.42, 0.75, fbm(deep * vec3(1.3, 0.7, 1.3) + 17.0));
	vec3 col = COLOR.rgb * (0.7 + 0.6 * cloud);
	col = mix(col, veil_color * (0.35 + 0.65 * cloud), veil * 0.5);
	// Growth lines across the faces.
	float lines = smoothstep(0.75, 1.0, abs(sin(v_world.y * 21.0 + fbm(v_world * 1.5) * 7.0)));
	col *= 1.0 - 0.22 * lines;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize((VIEW_MATRIX * vec4(eye, 0.0)).xyz)), 0.0, 1.0), 2.5);
	// A living stone glows like a coal seen through smoked glass, one hairline in it.
	float vein = abs(noise(deep * 1.5 + 31.0) - 0.5);
	float coal = smoothstep(0.35, 0.8, noise(deep * 1.1 + 5.0));
	float crack = 0.42 * coal * coal + 0.55 * (1.0 - smoothstep(0.0, 0.025, vein));
	float beat = 0.8 + 0.2 * sin(TIME * 1.3 + v_world.x + v_world.z);
	ALBEDO = col;
	EMISSION = ember_color * ember_energy * crack * COLOR.a * beat + edge_color * rim * 0.14;
	ROUGHNESS = mix(0.16, 0.5, max(veil, lines * 0.4));
	SPECULAR = 0.62;
	NORMAL_MAP = normalize(vec3(0.5 + (veil - 0.5) * 0.12, 0.5 + lines * 0.08, 1.0));
	NORMAL_MAP_DEPTH = 0.4;
}
