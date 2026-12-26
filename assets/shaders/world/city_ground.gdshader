shader_type spatial;
// Emberfall city ground (World & Levels, Act 4). Like zone_terrain: the level
// generator bakes the base colour (winter grass, trodden road, ash, rubble) into
// the vertex colour and wetness into the vertex alpha. UV2.x says how paved the
// ground is (0 earth, 1 setts) and UV2.y how scorched it is. Setts are laid in
// courses of worn, rounded stones with dark joints, so streets read as cobbled at
// the isometric camera. Original work.

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.26;
uniform vec2 sett_size = vec2(0.34, 0.24);
uniform vec3 joint_color : source_color = vec3(0.08, 0.07, 0.065);
uniform vec3 wet_tint : source_color = vec3(0.55, 0.6, 0.72);

varying vec3 v_world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	float big = fbm(p * breakup_scale);
	float fine = fbm(p * detail_scale);
	vec3 col = COLOR.rgb * (1.0 - breakup_strength + 2.0 * breakup_strength * big);
	col *= 0.86 + 0.28 * fine;
	float paved = clamp(UV2.x + (big - 0.5) * 0.5, 0.0, 1.0);
	// Courses of setts: each row offset by half a stone, stones jittered in size.
	vec2 q = p / sett_size;
	float row = floor(q.y);
	q.x += hash(vec2(row, 3.1)) * 0.5 + row * 0.5;
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	float id = hash(cell + vec2(row * 7.0, 1.3));
	vec2 e = abs(f) * 2.0;
	float edge = max(pow(e.x, 6.0), pow(e.y, 5.0));
	float joint = smoothstep(0.55, 0.95, edge + (fine - 0.5) * 0.25);
	vec3 stone = mix(vec3(0.27, 0.25, 0.23), vec3(0.36, 0.33, 0.29), id);
	stone = mix(stone, vec3(0.3, 0.27, 0.22), step(0.85, hash(cell + 9.0)) * 0.6);
	stone *= 0.85 + 0.3 * fine;
	vec3 setts = mix(stone * (0.75 + 0.5 * COLOR.rgb / max(dot(COLOR.rgb, vec3(0.333)), 0.05) * 0.3), joint_color, joint);
	// Missing setts show the earth below.
	float missing = step(0.93, hash(cell + 17.0)) * step(0.45, big);
	paved *= 1.0 - missing;
	col = mix(col, setts, paved);
	float scorch = clamp(UV2.y * (0.6 + big * 0.8), 0.0, 1.0);
	col = mix(col, col * vec3(0.32, 0.3, 0.29), scorch);
	float wet = clamp(COLOR.a + (big - 0.5) * 0.25 + joint * paved * 0.25, 0.0, 1.0);
	col = mix(col, col * wet_tint * 0.7, wet * 0.6);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.75, paved * (1.0 - joint)), 0.32, wet);
	SPECULAR = mix(0.25, 0.5, wet);
	vec2 bevel = paved * (1.0 - joint) * f * 0.9;
	NORMAL_MAP = normalize(vec3(0.5 + (fine - 0.5) * 0.3 + bevel.x, 0.5 - bevel.y + (big - 0.5) * 0.3, 1.0));
	NORMAL_MAP_DEPTH = 0.7;
}
