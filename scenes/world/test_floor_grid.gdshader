// Near-white floor with faint 1 m lines and stronger 5 m lines, so movement
// speed and distances are readable on the test floor. Placeholder only.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.92, 0.92, 0.9);
uniform vec3 line_color : source_color = vec3(0.7, 0.7, 0.68);
uniform float line_width = 0.03;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid(vec2 p, float cell) {
	vec2 g = abs(fract(p / cell + 0.5) - 0.5) * cell;
	return 1.0 - step(line_width, min(g.x, g.y));
}

void fragment() {
	float minor = grid(world_pos.xz, 1.0) * 0.4;
	float major = grid(world_pos.xz, 5.0);
	ALBEDO = mix(base_color, line_color, max(minor, major));
	ROUGHNESS = 0.9;
}
