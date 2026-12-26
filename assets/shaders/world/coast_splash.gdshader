shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
// Emberfall rain splash (World & Levels, Act 1 coast): where a drop lands, a
// tiny crown jumps and a flat ring opens. COLOR.a runs from 1 to 0 over the
// particle's life. Drawn in the shader, no texture. Original work.

uniform vec3 splash_color : source_color = vec3(0.66, 0.72, 0.77);
uniform float strength = 0.34;

varying float v_age;
varying float v_seed;

void vertex() {
	v_age = 1.0 - COLOR.a;
	vec3 mid = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + vec3(0.0, 0.05, 0.0), 1.0)).xyz;
	v_seed = fract(float(INSTANCE_ID) * 0.7548);
	float s = 0.2 + 0.14 * fract(float(INSTANCE_ID) * 0.61803);
	VERTEX = mid + vec3(VERTEX.xy * s, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = (UV - vec2(0.5, 0.62)) * 2.0;
	q.y = -q.y;
	// Ring on the ground, squashed by the camera's pitch.
	float r = length(vec2(q.x, q.y / 0.577));
	float ring = smoothstep(0.13, 0.0, abs(r - 0.15 - v_age * 0.6)) * (1.0 - v_age);
	// Four droplets thrown up in little arcs.
	float drops = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i) - 1.5;
		vec2 at = vec2(k * 0.62 * v_age, v_age * (0.9 - v_age) * (2.2 + v_seed * 1.4 * sign(k)));
		drops = max(drops, smoothstep(0.1, 0.0, length((q - at) * vec2(1.0, 0.7))));
	}
	ALBEDO = splash_color;
	ALPHA = clamp(ring * 0.6 + drops * (1.0 - v_age), 0.0, 1.0) * strength;
}
