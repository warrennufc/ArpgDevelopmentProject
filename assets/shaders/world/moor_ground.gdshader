shader_type spatial;
// Emberfall moor ground (World & Levels, Slieve Morne). Winter bog and mountain:
// a matted thatch of dead grass with moss and bare peat in it, a gritty trodden
// road, lying snow with a crisp melted edge, and jointed granite on the steep
// faces. Everything is worked out per pixel from the world position.
//
// The rock is cut in the plane of the screen, and its pieces run deep into the screen.
// The camera never turns, so no face squeezes them into strokes, as cutting along the
// world's axes did. Each mass of rock turns its own joints within that plane.
//
// The mesh carries: COLOR.rgb the ground's own colour without snow, COLOR.a how
// wet it is, UV2.x how much snow lies there (0 to 1), UV2.y how trodden it is.
// Original work.

uniform vec3 moss : source_color = vec3(0.27, 0.29, 0.13);
uniform vec3 peat : source_color = vec3(0.13, 0.1, 0.075);
uniform vec3 thatch : source_color = vec3(0.5, 0.41, 0.26);
uniform vec3 grit : source_color = vec3(0.47, 0.42, 0.36);
uniform vec3 rock_light : source_color = vec3(0.6, 0.565, 0.545);
uniform vec3 rock_dark : source_color = vec3(0.32, 0.3, 0.292);
uniform vec3 lichen : source_color = vec3(0.45, 0.45, 0.31);
// 0 on banks of peat, which are steep but never stone.
uniform float rock_amount = 1.0;
uniform vec3 snow_lit : source_color = vec3(0.8, 0.82, 0.86);
uniform vec3 snow_deep : source_color = vec3(0.57, 0.62, 0.71);

// Random numbers, 256 x 256 (dress_slieve.gd _grain): r for noise, g the same shifted
// by GRAIN_STEP so that one read gives two layers, b and a two more. One read costs far
// less than working eight hashes out, and this shader covers most of the screen.
uniform sampler2D grain : filter_linear, repeat_enable, hint_default_white;

const float GRAIN_SIZE = 256.0;
const vec2 GRAIN_STEP = vec2(37.0, 17.0);
// The game camera's right, up and away-from-the-screen (yaw 45, pitch 35.26).
const vec3 CAM_RIGHT = vec3(0.70711, 0.0, -0.70711);
const vec3 CAM_UP = vec3(-0.40825, 0.8165, -0.40825);
const vec3 CAM_BACK = vec3(0.57735);

varying vec3 v_world;
varying vec3 v_nrm;

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(grain, (i + f + 0.5) / GRAIN_SIZE, 0.0).r;
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 two = textureLod(grain, (i.xy + GRAIN_STEP * i.z + f.xy + 0.5) / GRAIN_SIZE, 0.0).rg;
	return mix(two.x, two.y, f.z);
}

vec3 hash33(vec3 p) {
	return texelFetch(grain, ivec2(p.xy + GRAIN_STEP * p.z) & ivec2(255), 0).rba;
}

// Rock broken into blocks: which block this is (its number), and how far in from the
// nearest joint it lies. `from` is where in the block this is, from its middle.
vec4 blocks(vec3 x, out vec3 from) {
	vec3 base = floor(x - 0.5);
	float near = 9.0;
	float next = 9.0;
	vec3 id = base;
	for (int i = 0; i < 8; i++) {
		vec3 c = base + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 to = x - (c + 0.5 + (hash33(c) - 0.5) * 0.62);
		vec3 q = abs(to);
		float d = max(q.x, max(q.y, q.z)) * 0.65 + dot(q, vec3(0.21));
		if (d < near) {
			next = near;
			near = d;
			id = c;
			from = to;
		} else {
			next = min(next, d);
		}
	}
	return vec4(id, next - near);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

float comb(vec2 p, float turn) {
	vec2 d = vec2(cos(turn), sin(turn));
	return noise(vec2(dot(p, d), dot(p, vec2(-d.y, d.x))) * vec2(2.6, 10.0) + turn * 9.0);
}

// Dead grass combed flat: short strokes that lie one way here and another there. Each
// lie is its own straight field (turning one field by place would wind it into rings).
float strokes(vec2 p) {
	float a = noise(p * 0.8 + 40.0);
	float c = noise(p * 0.9 + 8.0);
	float m = mix(comb(p, 0.4), comb(p, 1.5), smoothstep(0.35, 0.65, a));
	m = mix(m, comb(p, 2.6), smoothstep(0.4, 0.7, c));
	return mix(m, noise(p * 7.0 + 21.0), 0.35);
}

// How high the ground stands in small: clods, and the soft swells of drifted snow.
float swell(vec2 p, float snow) {
	float clod = noise(p * 1.1 + 13.0) * 0.1 + noise(p * 2.7 + 5.0) * 0.05;
	float drift = noise(p * 0.55 + 70.0) * 0.3 + noise(p * 1.5 + 33.0) * 0.07;
	return mix(clod, drift, snow);
}

// Small stones trodden into the road: x how much of one is here, y how lit it is.
vec2 pebbles(vec2 p) {
	vec2 base = floor(p - 0.5);
	vec2 best = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 c = base + vec2(float(i & 1), float(i >> 1));
		vec4 r = texelFetch(grain, ivec2(c) & ivec2(255), 0);
		vec2 to = p - (c + 0.5 + (r.rb - 0.5) * 0.6);
		to = vec2(to.x * r.a + to.y * (1.0 - r.a), to.y * r.a - to.x * (1.0 - r.a)) * vec2(1.0, 1.45);
		float size = 0.08 + 0.36 * r.g * r.g * r.g;
		float in_it = 1.0 - smoothstep(size * 0.72, size, length(to));
		if (r.g > 0.35 && in_it > best.x) {
			best = vec2(in_it, 0.5 + 0.5 * (to.x * 0.7 - to.y * 0.7) / size + (r.b - 0.5) * 0.4);
		}
	}
	return best;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = v_world.xz;
	float big = fbm(p * 0.33);
	float mid = fbm(p * 1.1 + 13.0);
	float fine = noise(p * 9.0);
	vec3 up = normalize(v_nrm);
	float steep = 1.0 - up.y;
	float trodden = clamp(UV2.y + (mid - 0.5) * 0.5 * smoothstep(0.02, 0.3, UV2.y), 0.0, 1.0);

	// Turf: thatch over moss over peat, kept near the mesh's own lightness so that a
	// fighter still stands out from it.
	vec3 col = COLOR.rgb;
	float lum = dot(col, vec3(0.35, 0.5, 0.15));
	float mat = strokes(p);
	float damp = smoothstep(0.54, 0.7, fbm(p * 0.45 + 60.0));
	vec3 turf = mix(col, moss * (0.35 + lum * 2.1), damp * 0.55);
	turf = mix(turf, thatch * (0.3 + lum * 2.0), smoothstep(0.5, 0.85, mat) * 0.34);
	turf = mix(turf, peat * (0.5 + lum * 1.4), (1.0 - smoothstep(0.14, 0.44, mat)) * smoothstep(0.35, 0.7, mid) * 0.36);
	turf *= 0.86 + 0.3 * big;
	// The road: earth with grit and small stones pressed into it.
	vec3 track = col * (0.8 + 0.34 * mid);
	vec2 stone = pebbles(p * 4.2) * vec2(smoothstep(0.42, 0.62, mid * 0.6 + big * 0.4), 1.0);
	track = mix(track, grit * (0.45 + 1.35 * lum) * (0.55 + 0.95 * stone.y), stone.x * 0.62);
	track *= 0.9 + 0.2 * fine;
	col = mix(turf, track, trodden);

	// Standing water in the ruts and hollows, with a skin of ice at its rim.
	float wet = clamp(COLOR.a + (mid - 0.5) * 0.4, 0.0, 1.0);
	float pool = smoothstep(0.62, 0.7, wet);
	float rim = smoothstep(0.54, 0.62, wet) * (1.0 - pool);
	col = mix(col, col * vec3(0.5, 0.52, 0.58), smoothstep(0.2, 0.6, wet) * 0.75);
	col = mix(col, col * 0.55 + vec3(0.05, 0.057, 0.07), pool * 0.8);
	col = mix(col, vec3(0.45, 0.5, 0.56), rim * 0.22 * (1.0 - trodden * 0.4));

	// Bare rock on the steep faces of the heights; the valley's banks stay earth.
	float high = smoothstep(4.5, 7.5, v_world.y + (big - 0.5) * 3.0);
	float face = smoothstep(0.15, 0.24, steep + (mid - 0.5) * 0.14) * mix(0.1, 1.0, high) * rock_amount;
	vec3 bump = vec3(0.0);
	float joint = 0.0;
	float ledge = 0.0;
	if (face > 0.01) {
		// A cliff parts first into a few great masses, each with its own joints: some
		// stay whole slabs, some break into big blocks, and some of those are shattered
		// to pieces of their own size. A piece never crosses the edge of the one it broke
		// from, and every mass has its own tilt, so no course of blocks runs on past it.
		vec3 warp = vec3(noise3(v_world * 0.5), noise3(v_world * 0.5 + 7.0), noise3(v_world * 0.5 + 15.0)) - 0.5;
		vec3 q = vec3(dot(v_world, CAM_RIGHT), dot(v_world, CAM_UP), dot(v_world, CAM_BACK));
		float slow = noise3(v_world * 0.17 + 21.0) - 0.5;
		vec3 in_mass;
		vec4 mass = blocks((q + warp * 0.3 + slow * vec3(3.0, -2.0, 0.0)) * vec3(0.17, 0.15, 0.07), in_mass);
		vec3 kind = hash33(mass.xyz + 29.0);
		float turn = (kind.x - 0.5) * 1.5;
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		q.xy = spin * q.xy + mass.xy * 7.3;
		q += warp * 0.3;
		float skin = noise3(v_world * 4.0) * 0.6 + noise3(v_world * 9.0) * 0.4;
		float open = smoothstep(0.4, 0.75, noise3(v_world * 0.45 + 60.0));
		// Where the rock has stayed whole its blocks are only faint facets, with no joints.
		float broken = mix(0.15, 1.0, step(0.36, kind.y));
		vec3 in_large;
		vec3 in_small = vec3(0.0);
		vec4 large = blocks(q * mix(vec3(0.24, 0.42, 0.16), vec3(0.5, 0.27, 0.16), kind.z), in_large);
		vec4 small = vec4(large.xyz, 1.0);
		// Here and there a block has gone to pieces, most often in broken rock.
		vec3 fate = hash33(large.xyz + 41.0);
		float shattered = step(mix(0.86, 0.6, step(0.5, broken)), fate.y);
		if (shattered > 0.5) {
			float size = mix(0.7, 1.7, fate.x);
			small = blocks(q * vec3(0.95, 1.35, 0.4) * size + large.xyz * 3.3, in_small);
		}
		// Back from the mass's own tilt to the screen's right and up.
		in_large.xy = in_large.xy * spin;
		in_small.xy = in_small.xy * spin;
		vec3 lean = (kind.zxy - 0.5) * 0.9 + (hash33(large.xyz + 3.0) - 0.5) * mix(0.35, 0.75, broken);
		vec3 chip = (hash33(small.xyz + 11.0) - 0.5) * shattered;
		// The joints between masses gape and hold the dark; the rest are mostly tight. A
		// gape closes again along its length, and no joint is drawn wider than a hand:
		// where a face runs nearly along one it would smear into a black band.
		float along = open * smoothstep(-0.1, 0.14, warp.y);
		float hand = 0.1 / max(length(dFdx(v_world)), 0.0001);
		float gape_wide = min(0.006 + 0.022 * along * along, fwidth(mass.w) * hand);
		float gape = (1.0 - smoothstep(0.0, max(gape_wide, 0.0001), mass.w)) * (0.2 + 0.8 * along);
		float wide = max(min(0.02 + 0.05 * open, fwidth(large.w) * hand * 1.5), 0.0001);
		joint = (1.0 - smoothstep(0.0, wide, large.w)) * (0.03 + 0.7 * open) * broken;
		joint = max(joint, (1.0 - smoothstep(0.0, 0.07, small.w)) * (0.04 + 0.5 * open) * shattered);
		joint = max(joint, gape);
		// A block is palest along its top edge and darkest under its foot.
		float top = clamp(0.5 + in_mass.y * 0.45 + in_large.y * mix(0.3, 0.6, broken) + in_small.y * 0.35, 0.0, 1.0);
		float tone = 0.58 + 0.6 * lean.x + 0.35 * chip.x + 0.8 * (skin - 0.5) + 0.6 * (top - 0.5);
		vec3 rock = mix(rock_dark, rock_light, clamp(tone, 0.0, 1.0));
		// Water has run down the faces and left them streaked, least where they are broken small.
		float seep = noise3(vec3(dot(v_world, CAM_RIGHT) * 3.4 + warp.x * 2.0, dot(v_world, CAM_UP) * 0.3, 4.0));
		rock *= 1.0 - 0.34 * smoothstep(0.55, 0.85, seep + (skin - 0.5) * 0.5) * (1.0 - 0.6 * shattered);
		rock = mix(rock, lichen * (0.6 + 0.6 * skin), smoothstep(0.58, 0.72, noise3(v_world * 1.4 + 9.0)) * 0.4);
		rock = mix(rock, rock_dark * 0.5, joint * 0.6);
		col = mix(col, rock, face);
		// Worn edges: near a joint the face turns away from the block's middle.
		vec3 out_of = CAM_RIGHT * in_large.x + CAM_UP * in_large.y;
		vec3 off = CAM_RIGHT * in_small.x + CAM_UP * in_small.y;
		bump = (CAM_RIGHT * in_mass.x + CAM_UP * in_mass.y) * (1.0 - smoothstep(0.0, 0.05, mass.w)) * 0.8;
		bump += out_of * (1.0 - smoothstep(0.0, 0.1, large.w)) * (0.35 + 0.65 * open) * broken;
		bump += off * (1.0 - smoothstep(0.0, 0.18, small.w)) * 0.5 * shattered;
		bump += lean * 1.15 + chip * 0.7 + (skin - 0.5) * 0.45;
		// Snow lies along the tops of the blocks that lean back.
		ledge = smoothstep(0.5, 0.8, max(top, 0.42 + in_mass.y) + (skin - 0.5) * 0.35 - lean.y * 0.4 - chip.y * 0.3);
		wet *= 1.0 - face;
		pool *= 1.0 - face;
	}
	// Broken stone and grit where a face runs out into the slope.
	float skirt = smoothstep(0.07, 0.15, steep) * (1.0 - face) * high * rock_amount;
	float shard = smoothstep(0.56, 0.66, noise(p * 3.6 + 30.0) * 0.6 + fine * 0.4);
	col = mix(col, mix(rock_dark, rock_light, fine) * 0.85, shard * skirt * 0.8);

	// Lying snow. The edge follows small hollows and the lie of the grass, so it
	// breaks into patches and tongues; near the edge stalks stand through it.
	float lie = UV2.x + (fbm(p * 0.7 + 90.0) - 0.5) * 0.75 + (noise(p * 2.6) - 0.5) * 0.16 + (mat - 0.5) * 0.07;
	lie -= face * (0.3 + 0.75 * smoothstep(0.25, 0.5, steep)) - face * ledge * 0.75;
	lie -= joint * face * 0.3;
	float snow = smoothstep(0.475, 0.525, lie);
	float depth = smoothstep(0.5, 0.95, lie);
	// Drifted, not combed: broad soft swells and a fine dry grain, with no lines in it.
	float drift = noise(p * 0.55 + 70.0) * 0.7 + noise(p * 1.5 + 33.0) * 0.3;
	float grains = noise(p * 13.0) * 0.5 + noise(p * 29.0 + 4.0) * 0.5;
	vec3 white = mix(snow_deep, snow_lit, clamp(0.3 + 0.55 * drift + 0.3 * (big - 0.35) + 0.2 * (grains - 0.5), 0.0, 1.0));
	white = mix(white * vec3(0.84, 0.83, 0.82), white, depth);
	white = mix(white, col * 0.6 + vec3(0.2), trodden * 0.55);
	white = mix(white, col, smoothstep(0.62, 0.82, mat) * (1.0 - smoothstep(0.1, 0.6, depth)) * 0.35);
	col = mix(col, white, snow);
	wet *= 1.0 - snow;
	pool *= 1.0 - snow;

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.6, wet), 0.3, pool);
	SPECULAR = mix(0.2, 0.45, pool);
	// Relief: how the small swells of the ground slope, read a hand's breadth apart.
	const float APART = 0.16;
	float here = swell(p, snow);
	vec2 tilt = vec2(swell(p + vec2(APART, 0.0), snow), swell(p + vec2(0.0, APART), snow)) - here;
	tilt *= (1.0 - face) * (1.0 - pool) / APART;
	vec3 grad = vec3(tilt.x, 0.0, tilt.y);
	vec3 n = normalize(up - grad * 0.9 + bump * face * (1.0 - snow * 0.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = 1.0 - joint * face * 0.5 * (1.0 - snow);
}
