shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Emberfall light thread (World & Levels, Act 2's mines): a hair of light drawn out
// of living crystal and eaten. UV.x runs from the stone (0) to the mouth (1), UV.y
// tells the threads apart. Amber, kept clear of telegraph red. Original work.

uniform vec3 stone_color : source_color = vec3(1.0, 0.5, 0.16);
uniform vec3 mouth_color : source_color = vec3(1.0, 0.76, 0.42);
uniform float energy = 0.6;
// 1 while he drinks; the boss fight can bring it to 0.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float speed = 0.22;

void fragment() {
	float t = UV.x;
	float id = UV.y;
	float flow = TIME * speed * (0.8 + 0.5 * id);
	// Beads of light running to the mouth, closer together as they near it.
	float bead = fract(t * t * 3.0 + t * 2.0 - flow * 3.0 + id * 17.0);
	bead = smoothstep(0.8, 0.97, bead) * (1.0 - smoothstep(0.97, 1.0, bead));
	float breath = 0.7 + 0.3 * sin(TIME * 0.9 + id * 40.0);
	float body = 0.2 + 0.35 * t * t;
	float ends = smoothstep(0.0, 0.08, t);
	ALBEDO = mix(stone_color, mouth_color, t) * energy * (body * breath + 1.5 * bead) * ends * strength;
	ALPHA = 1.0;
}
