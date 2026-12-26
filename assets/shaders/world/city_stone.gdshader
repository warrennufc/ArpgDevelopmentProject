shader_type spatial;
// Emberfall city masonry (World & Levels, Act 4): walls, towers and house shells.
// The level generator bakes each face's colour into the vertex colour; vertex
// alpha picks the pattern: 1 coursed rubble stone with lighter lime mortar, 0.5
// lime render over the stone (peeling in patches), 0 plain (timber, slate, iron).
// Stones are laid in courses on the face's own plane (world position), with a
// different tint and roughness per stone and shadowed joints. Original work.

uniform vec2 stone_size = vec2(0.78, 0.36);
uniform vec3 mortar_color : source_color = vec3(0.5, 0.47, 0.41);

varying vec3 v_world;
varying vec3 v_normal_w;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(v_normal_w);
	// Face plane coordinates: along the wall and up it (or the ground plane on tops).
	vec2 p = n.y > 0.7 ? v_world.xz : vec2(n.x > n.z ? v_world.z : v_world.x, v_world.y);
	float pattern = COLOR.a;
	vec2 q = p / stone_size;
	float row = floor(q.y + noise(vec2(q.x * 0.3, 0.0)) * 0.35);
	q.x += hash(vec2(row, 1.7)) * 3.0 + row * 0.47;
	q.x *= 0.75 + 0.5 * hash(vec2(row, 4.1));
	vec2 cell = vec2(floor(q.x), row);
	vec2 f = vec2(fract(q.x), fract(q.y + noise(vec2(q.x * 0.3, 0.0)) * 0.35)) - 0.5;
	float id = hash(cell);
	vec2 e = abs(f) * 2.0;
	float joint = smoothstep(0.8, 0.99, max(pow(e.x, 3.0), pow(e.y, 2.0)) + (noise(p * 9.0) - 0.5) * 0.3);
	float grain = noise(p * 6.0) * 0.6 + noise(p * 17.0) * 0.4;
	vec3 base = COLOR.rgb;
	vec3 stone = base * (0.66 + 0.6 * id) * (0.82 + 0.36 * grain);
	stone *= mix(vec3(1.0), vec3(1.06, 0.97, 0.88), hash(cell + 11.0));
	stone = mix(stone, stone * vec3(1.08, 1.02, 0.86), step(0.8, hash(cell + 3.0)) * 0.5);
	vec3 mortar = mix(mortar_color, base, 0.35) * (0.8 + 0.2 * grain);
	vec3 masonry = mix(stone, mortar * 0.6, joint);
	// Lime render: one broad patch per wall that peels to show the stone.
	float render_amt = smoothstep(0.35, 0.6, noise(p * 0.35 + 7.0) + (pattern - 0.5) * 2.0);
	vec3 render = base * (0.92 + 0.16 * grain);
	vec3 plain = base * (0.9 + 0.2 * grain);
	vec3 col = pattern > 0.75 ? masonry : (pattern > 0.25 ? mix(masonry, render, render_amt) : plain);
	// Grime: soft vertical streaks.
	float streak = noise(vec2(p.x * 2.0, p.y * 0.15));
	col *= 0.85 + 0.15 * streak;
	ALBEDO = col;
	float is_stone = pattern > 0.25 ? 1.0 - render_amt * step(pattern, 0.75) : 0.0;
	ROUGHNESS = mix(0.82, 0.97, joint) - 0.1 * id * is_stone;
	vec2 bevel = f * (1.0 - joint) * is_stone * 0.8;
	NORMAL_MAP = normalize(vec3(0.5 + bevel.x + (grain - 0.5) * 0.25, 0.5 + bevel.y + (grain - 0.5) * 0.25, 1.0));
	NORMAL_MAP_DEPTH = 0.8;
}
