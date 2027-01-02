// One piece of a hit's spray, flown from where and when it started. It takes the
// zone's light, so pale chips don't glow in a dark cave.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled,
	skip_vertex_transform;

uniform float now = 0.0;
uniform float life = 0.4;
uniform float gravity = 14.0;

varying flat vec4 paint;
varying flat float share;

void vertex() {
	float age = now - INSTANCE_CUSTOM.w;
	share = clamp(age / life, 0.0, 1.0);
	paint = COLOR;
	bool dust = COLOR.a < 0.3;
	bool chip = !dust && COLOR.a < 0.8;
	vec3 fly = INSTANCE_CUSTOM.xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 stretch = vec2(size);
	if (dust) {
		// Rolls out fast and hangs, growing.
		at += fly * life * (1.0 - pow(1.0 - share, 3.0));
		stretch *= 0.6 + 0.8 * share;
	} else {
		at += fly * age - vec3(0.0, 0.5 * gravity * age * age, 0.0);
		fly.y -= gravity * age;
		// Drawn out along its way, and smaller to the end.
		stretch = size * (1.0 - 0.6 * share * share) * vec2(1.0 + 0.25 * length(fly), 1.0);
	}
	vec2 way = (VIEW_MATRIX * vec4(fly, 0.0)).xy;
	way = length(way) > 0.001 ? normalize(way) : vec2(1.0, 0.0);
	if (chip) {
		// A splinter, turning over as it flies.
		float turn = 30.0 * age + float(INSTANCE_ID);
		way = vec2(cos(turn), sin(turn));
		stretch = size * vec2(1.3, 0.45);
	}
	vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
	if (dust) {
		// A cloud stands on the ground instead of being cut off by it.
		seen.z += 0.5 * stretch.x;
	}
	seen.xy += way * VERTEX.x * stretch.x + vec2(-way.y, way.x) * VERTEX.y * stretch.y;
	VERTEX = seen.xyz;
	// Lit from above, like the ground it flies over.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	float off = length(UV - 0.5) * 2.0;
	ALBEDO = paint.rgb;
	ROUGHNESS = 1.0;
	if (paint.a < 0.3) {
		ALPHA = 0.75 * (1.0 - smoothstep(0.2, 1.0, off)) * (1.0 - share);
	} else if (paint.a < 0.8) {
		ALPHA = 1.0 - smoothstep(0.7, 1.0, share);
	} else {
		ALPHA = (1.0 - smoothstep(0.75, 1.0, off)) * (1.0 - smoothstep(0.7, 1.0, share));
	}
}
