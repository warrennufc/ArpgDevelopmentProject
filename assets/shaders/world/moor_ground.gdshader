shader_type spatial;
// Emberfall moor ground (World & Levels, Slieve Morne). Winter bog and mountain:
// a matted thatch of dead grass with moss and bare peat in it, a gritty trodden
// road, lying snow with a crisp melted edge, and jointed granite on the steep
// faces. Everything is worked out per pixel from the world position (in three
// dimensions on the rock, so a face never smears downhill).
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

varying vec3 v_world;
varying vec3 v_nrm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float c = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, c, f.z);
}

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Rock broken into blocks: which block this is (its number), and how far in from the
// nearest joint it lies.
vec4 blocks(vec3 x) {
	vec3 base = floor(x - 0.5);
	float near = 9.0;
	float next = 9.0;
	vec3 id = base;
	for (int i = 0; i < 8; i++) {
		vec3 c = base + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 q = abs(c + 0.5 + (hash33(c) - 0.5) * 0.62 - x);
		float d = max(q.x, max(q.y, q.z)) * 0.65 + dot(q, vec3(0.21));
		if (d < near) {
			next = near;
			near = d;
			id = c;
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
	return noise(vec2(dot(p, d), dot(p, vec2(-d.y, d.x))) * vec2(1.9, 9.0) + turn * 9.0);
}

// Dead grass combed flat: short strokes that lie one way here and another there. Each
// lie is its own straight field (turning one field by place would wind it into rings).
float strokes(vec2 p) {
	float a = noise(p * 0.8 + 40.0);
	float c = noise(p * 0.9 + 8.0);
	float m = mix(comb(p, 0.4), comb(p, 1.5), smoothstep(0.35, 0.65, a));
	return mix(m, comb(p, 2.6), smoothstep(0.4, 0.7, c));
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
	float stones = smoothstep(0.7, 0.82, noise(p * 6.5 + 3.0)) * smoothstep(0.35, 0.6, mid);
	track = mix(track, grit * (0.45 + 1.3 * lum) * (0.75 + 0.5 * fine), stones * 0.7);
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
		// Granite broken along its joints into big blocks, each split into smaller ones.
		// Every block has its own lean, so the light picks them out; only the odd joint
		// has opened into a dark crack.
		vec3 q = v_world + (vec3(noise3(v_world * 0.5), noise3(v_world * 0.5 + 7.0), noise3(v_world * 0.5 + 15.0)) - 0.5) * 1.5;
		q = vec3(q.x * 0.89 - q.z * 0.45, q.y + q.x * 0.2 - q.z * 0.12, q.x * 0.45 + q.z * 0.89);
		vec4 large = blocks(q * vec3(0.3, 0.42, 0.36));
		vec4 small = blocks(q * vec3(0.95, 1.35, 1.05) + large.xyz * 3.3);
		vec3 lean = hash33(large.xyz + 3.0) - 0.5;
		vec3 chip = hash33(small.xyz + 11.0) - 0.5;
		float skin = noise3(v_world * 4.0) * 0.6 + noise3(v_world * 9.0) * 0.4;
		float open = smoothstep(0.45, 0.75, noise3(v_world * 0.45 + 60.0));
		joint = (1.0 - smoothstep(0.0, 0.025 + 0.035 * open, large.w)) * (0.15 + 0.7 * open);
		joint = max(joint, (1.0 - smoothstep(0.0, 0.06, small.w)) * (0.06 + 0.3 * open));
		float tone = 0.5 + 0.55 * lean.x + 0.4 * chip.x + 0.6 * (skin - 0.5);
		vec3 rock = mix(rock_dark, rock_light, clamp(tone, 0.0, 1.0));
		rock = mix(rock, lichen * (0.6 + 0.6 * skin), smoothstep(0.58, 0.72, noise3(v_world * 1.4 + 9.0)) * 0.45);
		rock = mix(rock, rock_dark * 0.5, joint * 0.55);
		// Dark seeps running down from the ledges.
		float seep = smoothstep(0.6, 0.8, noise(vec2((p.x + p.y) * 0.9, v_world.y * 0.12)));
		rock *= 1.0 - seep * 0.3;
		col = mix(col, rock, face);
		bump = lean * vec3(1.0, 0.9, 1.0) + chip * 0.7 + (skin - 0.5) * 0.35;
		// Snow keeps to the blocks whose tops lie level.
		ledge = clamp(0.5 - lean.y * 1.3 - chip.y * 0.8, 0.0, 1.0);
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
	lie -= face * (0.3 + 0.75 * smoothstep(0.25, 0.5, steep)) - face * (ledge - 0.3) * 0.7;
	lie -= joint * face * 0.3;
	float snow = smoothstep(0.46, 0.55, lie);
	float depth = smoothstep(0.5, 0.95, lie);
	// Wind-packed ripples across the south-west wind.
	vec2 wind = vec2(0.7071, -0.7071);
	float across = dot(p, wind) + (fbm(p * 0.6) - 0.5) * 2.4;
	float ripple = noise(vec2(across * 3.1, dot(p, vec2(0.7071, 0.7071)) * 0.75));
	vec3 white = mix(snow_deep, snow_lit, clamp(0.28 + 0.5 * ripple + 0.4 * (big - 0.35), 0.0, 1.0));
	white = mix(white * vec3(0.84, 0.83, 0.82), white, depth);
	white = mix(white, col * 0.6 + vec3(0.2), trodden * 0.55);
	white = mix(white, col, smoothstep(0.62, 0.82, mat) * (1.0 - smoothstep(0.1, 0.6, depth)) * 0.35);
	col = mix(col, white, snow);
	wet *= 1.0 - snow;
	pool *= 1.0 - snow;

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.6, wet), 0.3, pool);
	SPECULAR = mix(0.2, 0.45, pool);
	// Relief: height as a grey field, tilted into the normal by its screen slope.
	float relief = mix(mid * 0.12, mid * 0.08, trodden) * (1.0 - pool);
	relief = mix(relief, ripple * 0.12 + depth * 0.1, snow);
	vec3 pos = v_world;
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec3 r1 = cross(dy, up);
	vec3 r2 = cross(up, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(relief) * r1 + dFdy(relief) * r2) / max(abs(det), 1e-7);
	grad = clamp(grad, vec3(-1.2), vec3(1.2));
	// The slope is read two pixels at a time, so it steps along a hard edge: let it go
	// flat at the rim of the water and of the snow.
	grad *= (1.0 - face) * (1.0 - smoothstep(0.52, 0.62, wet)) * (1.0 - 3.6 * snow * (1.0 - snow));
	vec3 n = normalize(up - grad * 0.8 + bump * face * (1.0 - snow * 0.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	AO = 1.0 - joint * face * 0.5 * (1.0 - snow);
}
