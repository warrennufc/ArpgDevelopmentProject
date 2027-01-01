shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Thin air over the drop past the near edge of a cave's floor (World & Levels, Act 2):
// slow dust between the eye and the ledges below (tools/world/levels/cave_depths.gd).
// It only adds a little light to the dark. The mesh carries UV.x, metres off the floor,
// and UV.y, how much of a drop this is (0 to 1). Original work.

uniform vec3 haze : source_color = vec3(0.3, 0.34, 0.43);
uniform float strength = 0.11;

// Random numbers, 256 x 256 (tools/world/levels/grain_table.gd).
uniform sampler2D grain : filter_linear, repeat_enable, hint_default_white;

const float GRAIN_SIZE = 256.0;
// The game camera's right, up and away-from-the-screen (yaw 45, pitch 35.26).
const vec3 CAM_RIGHT = vec3(0.70711, 0.0, -0.70711);
const vec3 CAM_UP = vec3(-0.40825, 0.8165, -0.40825);
const vec3 CAM_BACK = vec3(0.57735);
// Brought this far toward the camera, which moves nothing in the picture, so that it
// hangs before the stones it drifts over.
const float LIFT = 4.0;

varying vec3 v_world;

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(grain, (i + f + 0.5) / GRAIN_SIZE, 0.0).r;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += CAM_BACK * LIFT;
}

void fragment() {
	vec2 s = vec2(dot(v_world, CAM_RIGHT), dot(v_world, CAM_UP));
	vec2 slow = vec2(TIME * 0.02, -TIME * 0.008);
	float drift = noise(s * vec2(0.13, 0.22) + slow) * 0.6 + noise(s * vec2(0.34, 0.5) - slow * 1.7 + 9.0) * 0.4;
	float much = smoothstep(0.34, 0.78, drift) * UV.y;
	much *= smoothstep(2.5, 6.5, UV.x) * (1.0 - smoothstep(10.0, 16.5, UV.x));
	ALBEDO = haze * much * strength;
	ALPHA = 1.0;
}
