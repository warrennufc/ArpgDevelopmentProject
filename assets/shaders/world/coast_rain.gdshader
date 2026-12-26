shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
// Emberfall rain streaks (World & Levels, Act 1 coast). One particle is one
// drop; the drop's number picks a depth: a few long soft streaks close to the
// eye, the working rain, and fine far drizzle. All lean with the same wind, as
// in the concept paintings. Original work.

uniform vec3 fall = vec3(-0.17, -1.0, 0.17); // which way the rain falls
uniform vec3 rain_color : source_color = vec3(0.68, 0.74, 0.8);
uniform float strength = 0.78;

varying float v_alpha;

void vertex() {
	float h = fract(float(INSTANCE_ID) * 0.61803);
	float h2 = fract(float(INSTANCE_ID) * 0.35417 + 0.2);
	vec2 size = vec2(0.011, 0.5);
	v_alpha = 0.26;
	if (h < 0.07) {
		size = vec2(0.034, 1.7);
		v_alpha = 0.16;
	} else if (h < 0.42) {
		size = vec2(0.019, 0.95);
		v_alpha = 0.42;
	}
	size.y *= 0.75 + 0.5 * h2;
	// Never thinner than a pixel and a bit: fade instead, or the streak breaks up.
	float px = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wide = max(size.x, px * 2.4);
	v_alpha *= mix(1.0, size.x / wide, 0.45);
	size.x = wide;
	vec3 axis = normalize((VIEW_MATRIX * vec4(fall, 0.0)).xyz);
	vec3 side = normalize(cross(axis, vec3(0.0, 0.0, 1.0)));
	vec3 mid = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	VERTEX = mid + side * VERTEX.x * size.x + axis * VERTEX.y * size.y;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// Bright at the falling end, drawn out thin above it.
	float tail = smoothstep(0.0, 0.7, UV.y) * smoothstep(1.0, 0.93, UV.y);
	float core = smoothstep(1.0, 0.25, abs(UV.x * 2.0 - 1.0));
	ALBEDO = rain_color;
	ALPHA = v_alpha * tail * core * strength;
}
