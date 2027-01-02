shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha,
	skip_vertex_transform;
// The flash where a heavy blow bites: a thin slash along the swing and spikes thrown forward along the
// blow. White-hot, then ember orange, then dark red as it breaks up from behind. Little of it points
// back, so it never lies over the one who strikes.
// INSTANCE_CUSTOM: the blow's way (x, z), age from 0 to 1, a number of its own.

uniform vec3 hot : source_color = vec3(1.0, 0.95, 0.82);
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.08);
uniform vec3 cooling : source_color = vec3(0.5, 0.07, 0.02);
uniform float bright = 1.9;
uniform float covering : hint_range(0.0, 1.0) = 0.6;
// Share of its life in which it reaches full size.
uniform float grown = 0.25;

varying flat float age;
varying flat float own;

const int SPIKES = 7;

float hash(float n) {
	return fract(sin(n * 91.7 + own * 47.3) * 4375.5);
}

void vertex() {
	age = INSTANCE_CUSTOM.z;
	own = INSTANCE_CUSTOM.w;
	vec2 way = (VIEW_MATRIX * vec4(INSTANCE_CUSTOM.x, 0.0, INSTANCE_CUSTOM.y, 0.0)).xy;
	way = length(way) > 0.001 ? normalize(way) : vec2(1.0, 0.0);
	float size = length(MODEL_MATRIX[0].xyz) * mix(0.55, 1.0, min(age / grown, 1.0));
	vec4 seen = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	seen.xy += (way * VERTEX.x + vec2(-way.y, way.x) * VERTEX.y) * size;
	// Nearer by its second scale, so the struck body does not swallow it but the hero stays in front.
	seen.z += length(MODEL_MATRIX[1].xyz);
	VERTEX = seen.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

// 1 in the middle of a splinter from a to b, 0 at its edge: thick near a, a point at b.
float splinter(vec2 p, vec2 a, vec2 b, float thick) {
	vec2 along = b - a;
	float t = dot(p - a, along) / dot(along, along);
	float off = length(p - a - along * clamp(t, 0.0, 1.0));
	float wide = thick * smoothstep(-0.02, 0.18, t) * (1.0 - clamp(t, 0.0, 1.0));
	return clamp(1.0 - off / max(wide, 0.0001), 0.0, 1.0);
}

void fragment() {
	// Forward is +x. The struck point lies left of the middle, so most of the quad is ahead of it.
	vec2 p = vec2(UV.x - 0.3, 0.5 - UV.y);
	float gone = clamp((age - grown) / (1.0 - grown), 0.0, 1.0);

	// The slash: a bent lens across the blow, thinning as it cools.
	vec2 q = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p;
	float reach = abs(q.y) / 0.47;
	float bend = q.x + 0.38 * q.y * q.y;
	float wide = 0.065 * (1.0 - reach * reach) * (1.0 - 0.7 * gone);
	float heat = clamp(1.0 - abs(bend) / max(wide, 0.0001), 0.0, 1.0) * step(reach, 1.0);

	// The spikes: they let go of the struck point and fly on.
	for (int i = 0; i < SPIKES; i++) {
		float n = float(i);
		float turn = (n / float(SPIKES - 1) - 0.5) * 2.0 + (hash(n) - 0.5) * 0.3;
		vec2 way = vec2(cos(turn), sin(turn));
		// A few long ones among short ones: all alike, they make a star.
		float far = mix(0.2, 0.69, pow(hash(n + 9.0), 1.6)) * (1.0 - 0.35 * abs(turn));
		float from = far * 0.75 * gone;
		heat = max(heat, splinter(p, way * from, way * far, 0.036 * (1.0 - 0.6 * gone)));
	}
	// A round heart for the first frames only.
	float heart = 0.13 * (1.0 - min(gone * 1.6, 1.0));
	heat = max(heat, 1.3 * clamp(1.0 - length(p) / max(heart, 0.0001), 0.0, 1.0));

	float body = smoothstep(0.0, 0.25, heat);
	float warm = clamp(heat * 1.8 + 0.1 - gone * 1.2, 0.0, 1.0);
	vec3 glow = mix(cooling, ember, smoothstep(0.0, 0.3, warm));
	glow = mix(glow, hot, smoothstep(0.45, 0.9, warm));
	float a = body * (1.0 - smoothstep(0.4, 1.0, gone));
	ALBEDO = glow * a * bright;
	ALPHA = a * covering;
}
