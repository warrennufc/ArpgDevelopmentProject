shader_type spatial;
// Emberfall gorge river (World & Levels, Act 2): fast black snowmelt far below
// Dunkeel's bridge, broken white over boulders, plates of ice along its edges.
// UV.x runs downstream in metres, UV.y crosses from 0 (town side) to 1.
// Original work.

#include "res://assets/shaders/world/hold_common.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.02, 0.035, 0.05);
uniform vec3 foam : source_color = vec3(0.55, 0.63, 0.72);
uniform vec3 ice : source_color = vec3(0.38, 0.48, 0.58);
uniform float speed = 1.6;

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float t = TIME * speed;
	float bend = (noise(vec2(x * 0.09, 2.0)) - 0.5) * 0.5;
	vec2 flow = vec2(x - t, y * 9.0 + bend * 6.0);
	float lines = fbm(vec2(flow.x * 0.35, flow.y * 1.8));
	float chop = noise(vec2(flow.x * 1.7, flow.y * 2.6 + 9.0));
	float rapid = smoothstep(0.45, 0.75, noise(vec2(x * 0.13, y * 2.5 + 4.0)));
	float white = smoothstep(0.55, 0.78, lines + (chop - 0.5) * 0.35 + rapid * 0.22 - 0.05);
	float edge = min(y, 1.0 - y);
	float shelf = smoothstep(0.24, 0.1, edge + (fbm(vec2(x * 0.5, y * 6.0)) - 0.5) * 0.28);
	float plate = noise(vec2(x * 1.4, y * 14.0));
	vec3 col = mix(deep * (0.7 + 0.8 * lines), foam, white * 0.75);
	col = mix(col, ice * (0.75 + 0.5 * plate), shelf);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.16, 0.7, white), 0.5, shelf);
	SPECULAR = 0.5;
	NORMAL_MAP = vec3(0.5 + (chop - 0.5) * 0.3 * (1.0 - shelf), 0.5 + (lines - 0.5) * 0.3 * (1.0 - shelf), 1.0);
}
