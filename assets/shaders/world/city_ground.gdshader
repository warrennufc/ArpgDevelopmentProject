shader_type spatial;
// Emberfall city ground (World & Levels, Act 4). Like zone_terrain: the level
// generator bakes the base colour (winter grass, trodden road, ash, rubble) into
// the vertex colour and wetness into the vertex alpha. UV2.x says how paved the
// ground is (0 earth, 1 setts, up to 2 the more feet have worn it) and UV2.y how
// scorched it is, or, below 0, how thick pale ash lies on it (under the fights, so dark
// mobs stand out). Setts are worn and rounded with dark joints; rain stands in the
// hollows between them and mirrors the fires (city_mirror.gdshader, the pass drawn over
// this one). Round the fallen star the ground is split by cold, glowing cracks.
// Original work.

#include "res://assets/shaders/world/city_wet.gdshaderinc"

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.26;
uniform vec2 sett_size = vec2(0.36, 0.25);
uniform vec3 joint_color : source_color = vec3(0.075, 0.065, 0.055);
uniform vec3 wet_tint : source_color = vec3(0.7, 0.65, 0.62);
// The fallen star: plan centre (world x, z) and the radii of its crater.
uniform vec2 star_center = vec2(0.0, 0.0);
uniform vec2 star_radii = vec2(0.0, 0.0);
// How much of the hollows stays dry: higher means fewer, smaller puddles.
uniform float puddle_level = 0.6;
// A court laid in broad dressed flags instead of setts (the Queen's Rath): plan
// centre (world x, z) and radius. 0 leaves the streets as they are.
uniform vec2 flag_center = vec2(0.0, 0.0);
uniform float flag_radius = 0.0;
uniform vec2 flag_size = vec2(1.35, 0.9);
// Limestone worn pale and smooth down the middle of the way, its joints full of grit:
// a calm, light floor between darker verges, so the hero and the mobs stand out on it.
uniform vec3 trodden_color : source_color = vec3(0.77, 0.715, 0.62);
// South of this world z the road runs through open country: its outer setts are buried in
// the earth there, where a street's verge is dark stone.
uniform float open_road_from = 100000.0;
// Clods, pebbles, heel marks and trodden straw on ground that is not paved. 0 leaves a
// zone's bare earth as smooth as it was.
uniform float earth_detail : hint_range(0.0, 1.0) = 0.0;
uniform vec3 ash_color : source_color = vec3(0.52, 0.49, 0.46);
uniform vec3 star_color : source_color = vec3(0.5, 0.68, 1.0);
uniform float star_energy = 1.25;

varying vec3 v_world;
varying vec3 v_normal_w;

// Distance to the nearest border of a jittered cell pattern, in cells.
float crack_distance(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + vec2(hash(n + g), hash(n + g + 19.0)) - f;
			float d = dot(r, r);
			if (d < md) { md = d; mr = r; mg = g; }
		}
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 r = g + vec2(hash(n + g), hash(n + g + 19.0)) - f;
			if (dot(mr - r, mr - r) > 0.00001) { md = min(md, dot(0.5 * (mr + r), normalize(r - mr))); }
		}
	}
	return md;
}

// Small stones half sunk in the earth, one to a cell at most. Returns how much of the spot
// is stone (x), the slope of its back (yz) and an id (w).
vec4 pebbles(vec2 p, float cell_size, float share) {
	vec2 q = p / cell_size;
	vec2 cell = floor(q);
	float id = hash(cell + 71.0);
	vec2 c = vec2(hash(cell + 3.0), hash(cell + 8.0)) * 0.44 + 0.28;
	vec2 d = fract(q) - c;
	float turn = id * 40.0;
	d = vec2(d.x * cos(turn) - d.y * sin(turn), (d.x * sin(turn) + d.y * cos(turn)) * 1.45);
	float r = mix(0.1, 0.27, hash(cell + 15.0));
	float inside = 1.0 - smoothstep(r * 0.72, r, length(d) * (0.86 + 0.28 * noise(p * 14.0)));
	return vec4(inside * step(id, share), d / r, fract(id * 91.7));
}

// Broken straw lying flat: a thin stroke a cell, each at its own angle.
float straw(vec2 p) {
	vec2 cell = floor(p / 0.3);
	float turn = hash(cell + 27.0) * 6.283;
	vec2 d = fract(p / 0.3) - 0.5 - (vec2(hash(cell + 31.0), hash(cell + 37.0)) - 0.5) * 0.35;
	float along = abs(d.x * cos(turn) + d.y * sin(turn));
	float across = abs(d.y * cos(turn) - d.x * sin(turn));
	return (1.0 - smoothstep(0.018, 0.05, across)) * (1.0 - smoothstep(0.2, 0.32, along));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = v_world.xz;
	float big = fbm(p * breakup_scale);
	float fine = fbm(p * detail_scale);
	vec3 col = COLOR.rgb * (1.0 - breakup_strength + 2.0 * breakup_strength * big);
	col *= 0.86 + 0.28 * fine;
	float paved = clamp(min(UV2.x, 1.0) + (big - 0.5) * 0.5, 0.0, 1.0);
	float trodden = clamp(UV2.x - 1.0, 0.0, 1.0);
	trodden *= 0.8 + 0.4 * big;
	// Courses of setts that wander a little, each row offset, each stone its own
	// size and height.
	vec2 q = (p + (vec2(noise(p * 0.5), noise(p * 0.5 + 23.0)) - 0.5) * 0.7) / sett_size;
	float row = floor(q.y);
	q.x += hash(vec2(row, 3.1)) * 0.5 + row * 0.5;
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	float id = hash(cell + vec2(row * 7.0, 1.3));
	vec2 e = abs(f) * 2.0;
	float edge = pow(pow(e.x, 4.0) + pow(e.y, 4.0), 0.25) + (fine - 0.5) * 0.22;
	float joint = smoothstep(0.72, 0.96, edge);
	float relief = 1.0;
	// The paving ends stone by stone, not along a line: the outer setts have gone or lie
	// sunk in the earth, which fills their joints.
	float loose = hash(cell + 53.0) * 0.5;
	float sunk = 1.0 - smoothstep(0.3, 0.9, paved);
	sunk = max(sunk, step(open_road_from, p.y) * (1.0 - smoothstep(0.1, 0.5, trodden)));
	float court = flag_radius > 0.0 ? step(length(p - flag_center), flag_radius) : 0.0;
	paved *= mix(smoothstep(loose, loose + 0.3, paved), 1.0, court);  // flags are far larger
	if (court > 0.5) {
		vec2 w = p / flag_size;
		float course = floor(w.y);
		w.x += course * 0.5 + (hash(vec2(course, 3.1)) - 0.5) * 0.3;
		cell = floor(w);
		f = fract(w) - 0.5;
		id = hash(cell + vec2(course * 7.0, 1.3));
		// Metres to the nearest joint, chipped by the fine noise.
		vec2 m = (0.5 - abs(f)) * flag_size;
		float gap = min(m.x, m.y) - (fine - 0.4) * 0.05;
		// One flag in four is split across.
		vec2 across = normalize(vec2(hash(cell + 4.0) - 0.5, hash(cell + 6.0) - 0.5) + 0.01);
		float split = abs(dot(f * flag_size, across) + (fine - 0.5) * 0.16);
		gap = mix(gap, min(gap, split + 0.012), step(0.75, hash(cell + 29.0)));
		joint = 1.0 - smoothstep(0.012, 0.045, gap);
		sunk = 0.0;
		edge = joint;  // or a missing flag shows the setts that are not there
		relief = 0.16;
		// Beyond the walked line the paving is broken up and the ground shows.
		paved = max(paved, smoothstep(0.42, 0.56, big + (hash(cell + 41.0) - 0.5) * 0.3) * 0.92);
	}
	vec3 stone = mix(vec3(0.2, 0.185, 0.17), vec3(0.34, 0.31, 0.27), id * id);
	stone = mix(stone, vec3(0.3, 0.235, 0.17), step(0.86, hash(cell + 9.0)) * 0.6);
	stone *= 0.82 + 0.36 * fine;
	vec3 worn = trodden_color * (0.84 + 0.22 * id) * (0.9 + 0.2 * fine);
	stone = mix(stone, worn, clamp(trodden, 0.0, 1.0));
	vec3 setts = mix(stone, mix(joint_color, trodden_color * 0.5, clamp(trodden, 0.0, 1.0)), joint);
	setts = mix(setts, COLOR.rgb * (0.95 + 0.3 * id) * (1.0 - 0.3 * joint), sunk * 0.8);
	// Missing setts show the earth below.
	float missing = step(0.94, hash(cell + 17.0)) * step(0.45, big);
	missing *= 1.0 - smoothstep(0.78, 0.94, edge);  // its neighbours keep their own edges
	paved *= 1.0 - missing;
	col = mix(col, setts * (0.8 + 0.4 * big), paved);
	// Unswept beside the walked line, so the way through reads at a glance.
	col *= mix(1.0, mix(0.5, 1.12, smoothstep(0.25, 0.75, UV2.x)), court);
	float scorch = clamp(UV2.y * (0.6 + big * 0.8), 0.0, 1.0);
	col = mix(col, col * vec3(0.36, 0.33, 0.31), scorch);
	// Ash trodden into the ground: it fills the joints and dulls every stone to one grey.
	float ash = clamp(-UV2.y, 0.0, 1.0) * (0.72 + 0.5 * (big - 0.5) + 0.35 * (fine - 0.5));
	// It never darkens ground that is paler already.
	vec3 dust = mix(max(ash_color, COLOR.rgb), trodden_color, clamp(trodden, 0.0, 1.0));
	col = mix(col, dust * (0.72 + 0.4 * fine + 0.25 * (1.0 - joint * paved)), clamp(ash, 0.0, 0.9));
	vec2 clod = vec2(0.0);
	float bare = earth_detail * (1.0 - paved);
	if (bare > 0.01) {
		// Dents where feet and hooves went in, darker and damp; crumbs between them.
		float dent = noise(p * 4.6 + 11.0) * 0.55 + noise(p * 8.7 + 40.0) * 0.45;
		float crumb = noise(p * 13.0) * 0.6 + noise(p * 27.0 + 5.0) * 0.4;
		col *= mix(1.0, (0.86 + 0.18 * smoothstep(0.25, 0.55, dent)) * (0.84 + 0.32 * crumb), bare);
		clod = (vec2(dent - noise(p * 4.6 + vec2(11.12, 11.0)), crumb - 0.5) * 0.3) * bare;
		float stony = smoothstep(0.35, 0.7, noise(p * 0.55 + 80.0));
		vec4 small = pebbles(p, 0.24, 0.16 + 0.4 * stony);
		vec4 large = pebbles(p + 5.0, 0.62, 0.05 + 0.25 * stony);
		vec4 s = large.x > 0.02 ? large : small;
		vec3 pebble = max(col, vec3(0.2)) * mix(vec3(0.78, 0.8, 0.85), vec3(1.4, 1.34, 1.24), s.w);
		col = mix(col, pebble, s.x * bare);
		clod = mix(clod, s.yz * 0.4, s.x * bare);
		float litter = straw(p) * smoothstep(0.45, 0.65, noise(p * 0.8 + 17.0));
		col = mix(col, max(col * 1.25, vec3(0.34, 0.27, 0.15)), litter * 0.55 * bare);
	}
	float wet = clamp(min(COLOR.a, 0.6) + (big - 0.5) * 0.25 + joint * paved * 0.25, 0.0, 1.0);
	// Standing water in the street's hollows: dark and flat; the mirror pass over
	// this one adds what it reflects.
	vec2 water = standing_water(p, puddle_level, rained_on(UV2), COLOR.a, fine);
	float puddle = water.x;
	wet = max(wet, water.y * 0.8);
	// The crown of the way drains first.
	wet *= 1.0 - 0.6 * clamp(trodden, 0.0, 1.0);
	col = mix(col, col * wet_tint * 0.7, wet * 0.6);
	col = mix(col, vec3(0.03, 0.03, 0.034), puddle * 0.85);
	vec2 slope = vec2(fine - 0.5, big - 0.5) * 0.35;
	slope += paved * f * (0.35 + 0.9 * edge) * 0.55 * relief * (1.0 - joint);
	slope += paved * (vec2(hash(cell + 2.0), hash(cell + 5.0)) - 0.5) * 0.22 * mix(1.0, 0.45, court);
	slope += clod;
	slope *= (1.0 - puddle * 0.94) * (1.0 - 0.45 * clamp(trodden, 0.0, 1.0));
	float glow = 0.0;
	if (star_radii.x > 0.0) {
		vec2 s = (p - star_center) / star_radii;
		float reach = length(s) + (big - 0.5) * 0.4;
		if (reach < 1.9) {
			vec2 bend = (vec2(noise(p * 1.1), noise(p * 1.1 + 7.0)) - 0.5) * 0.5;
			float wide = crack_distance(p * 0.24 + bend * 0.45);
			float thin = crack_distance(p * 0.62 + bend + 13.0);
			float near = 1.0 - smoothstep(0.35, 1.7, reach);
			float alive = smoothstep(0.62, 0.86, noise(p * 0.17 + 4.0) + near * 0.2);
			float vein = (1.0 - smoothstep(0.003, 0.014, wide)) + (1.0 - smoothstep(0.0, 0.03, thin)) * 0.07;
			float pulse = 0.75 + 0.25 * sin(TIME * 1.3 - reach * 7.0 + noise(p * 0.3) * 5.0);
			glow = vein * near * alive * pulse;
			// The burnt crust stands up along each crack.
			float crust = 1.0 - smoothstep(0.02, 0.09, wide);
			col *= 1.0 + crust * near * 0.9;
			glow += (1.0 - smoothstep(0.0, 0.16, wide)) * near * alive * 0.04;
		}
	}
	ALBEDO = col;
	EMISSION = star_color * glow * star_energy;
	ROUGHNESS = mix(mix(mix(0.95, 0.72, paved * (1.0 - joint)), mix(0.72, 0.42, min(UV2.x, 1.0)), wet), 0.3, puddle);
	SPECULAR = mix(0.2, mix(0.22, 0.4, min(UV2.x, 1.0)), max(wet, puddle));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_normal_w) + vec3(slope.x, 0.0, slope.y), 0.0)).xyz);
}

// The stock highlight takes VIEW, which fans out under the orthographic camera and
// put bright patches where no fire was. The same highlight with the true eye, drawn
// out toward the viewer as light is on wet stone.
void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	vec3 lit = LIGHT_COLOR * ATTENUATION * facing;
	DIFFUSE_LIGHT += lit / PI;
	vec3 eye = eye_dir(VIEW, PROJECTION_MATRIX);
	vec3 half_way = normalize(LIGHT + eye);
	vec3 along = normalize(eye - NORMAL * dot(eye, NORMAL) + 1e-4);
	float ndh = max(dot(NORMAL, half_way), 0.0);
	float t = dot(along, half_way) / 1.7;
	float b2 = max(1.0 - ndh * ndh - t * t * 2.89, 0.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.05);
	float lobe = (t * t + b2) / (a * a) + ndh * ndh;
	SPECULAR_LIGHT += lit * SPECULAR_AMOUNT * 0.045 * min(1.0 / (PI * a * a * 1.7 * lobe * lobe), 9.0);
}
