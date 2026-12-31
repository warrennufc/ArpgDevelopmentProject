shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;
// Emberfall rain splash (World & Levels, Act 1 coast): where a drop lands, a
// tiny crown jumps (the ring it leaves is the water's own: rain_on_water()). COLOR.a runs from 1 to 0 over the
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
	// Droplets thrown up in little arcs, two to four of them, no two crowns alike.
	float drops = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i) - 1.5;
		float own = fract(v_seed * 91.7 + float(i) * 0.6180);
		float also = fract(v_seed * 37.3 + float(i) * 0.7548);
		vec2 at = vec2((k * 0.5 + (own - 0.5) * 0.7) * v_age, v_age * (0.6 + 0.4 * also - v_age) * (1.4 + 2.6 * own));
		float size = 0.05 + 0.05 * also;
		drops = max(drops, smoothstep(size, 0.0, length((q - at) * vec2(1.0, 0.7))) * step(0.3, fract(own * 5.3)));
	}
	ALBEDO = splash_color;
	ALPHA = clamp(drops * (1.0 - v_age), 0.0, 1.0) * strength;
}
