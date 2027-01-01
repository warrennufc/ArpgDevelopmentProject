shader_type spatial;
// Emberfall hold stone (World & Levels, Act 2): the granite, slate and timber
// of Dunkeel. The level generator bakes each face's colour into the vertex
// colour; vertex alpha picks the pattern: 1 coursed granite rubble, 0.47 straw
// thatch, 0.4 stone slates, 0.25 living rock, 0.15 ice, 0.1 plain and swept of snow, 0 plain (timber, iron, cloth). Patterns are laid in
// metres on each face's own plane. Snow lies on whatever looks up. A lofted rock
// face gives UV.x = 2 + how much its rounded shape looks up, so snow follows the
// rock and not its triangles. Original work.

#include "res://assets/shaders/world/hold_common.gdshaderinc"

uniform vec3 joint_color : source_color = vec3(0.075, 0.07, 0.07);
uniform vec3 snow_color : source_color = vec3(0.74, 0.79, 0.88);
uniform vec3 ice_color : source_color = vec3(0.42, 0.53, 0.64);
uniform float snow : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world;
varying vec3 v_normal_w;
varying vec3 v_own;
varying vec3 v_own_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_own = VERTEX;
	v_own_n = NORMAL;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Which armful of straw lies on top here. x: its number (0 to 1), y: how far up from
// its cut ends, in armfuls. Each covers the ones that start above it.
vec2 armful(vec2 p) {
	vec2 q = p / vec2(0.44, 0.36);
	vec2 i = floor(q);
	float best = 1e6;
	vec2 out_of = vec2(0.5);
	for (int y = -2; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = i + vec2(float(x), float(y));
			// One hash gives all its numbers: this runs twelve times a pixel.
			float dice = hash(g);
			vec2 to = q - g - vec2(dice, fract(dice * 37.3));
			float wide = 0.6 + 0.4 * fract(dice * 71.9);
			// Its foot is round; it runs up from there under the next.
			float up = to.y + to.x * to.x * (0.1 + 0.4 * fract(dice * 113.7));
			if (abs(to.x) < wide && up > 0.0 && up < best) {
				best = up;
				out_of = vec2(fract(dice * 191.1), up);
			}
		}
	}
	return out_of;
}

void fragment() {
	vec3 n = normalize(v_normal_w);
	bool flat_top = abs(n.y) > 0.93;
	vec3 along = flat_top ? vec3(0.7071, 0, -0.7071) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 up = flat_top ? vec3(-0.7071, 0, -0.7071) : normalize(cross(n, along));
	float pattern = COLOR.a;
	vec2 p = vec2(dot(v_world, along), dot(v_world, up));
	if (pattern > 0.18 && pattern < 0.32) {
		// Rock faces turn; one shared axis keeps their beds running through.
		p = vec2((v_world.x - v_world.z) * 0.7071, v_world.y + (v_world.x + v_world.z) * 0.35);
	}
	vec3 base = COLOR.rgb;
	float grain = noise(p * 7.0) * 0.55 + noise(p * 21.0) * 0.45;
	float broad = fbm(p * 0.35 + 7.0);
	vec3 col = base * (0.86 + 0.28 * grain);
	float rough = 0.85;
	float hold = 0.0;
	vec2 slope = vec2(grain - 0.5) * 0.2;
	if (pattern > 0.5) {
		vec4 s = masonry(p, 0.3, 0.6);
		float joint = 1.0 - smoothstep(0.006, 0.045, s.x + (grain - 0.5) * 0.02);
		vec3 stone = base * (0.58 + 0.66 * s.y) * (0.8 + 0.4 * grain);
		// Pink feldspar in one block, blue shade in the next: granite is never grey.
		stone *= mix(vec3(1.0), vec3(1.2, 0.97, 0.88), step(0.7, fract(s.y * 5.3)));
		stone *= mix(vec3(1.0), vec3(0.72, 0.8, 0.95), step(0.76, fract(s.y * 9.1)));
		stone = mix(stone, vec3(0.42, 0.42, 0.33), smoothstep(0.72, 0.84, noise(p * 4.3 + s.y * 9.0)) * 0.4);
		col = mix(stone, mix(joint_color, base, 0.2), joint * 0.9);
		rough = mix(0.74, 0.95, joint);
		float bevel = 1.0 - smoothstep(0.02, 0.11, s.x);
		slope += s.zw * bevel * 0.45;
		slope += (vec2(hash(vec2(s.y, 1.0)), hash(vec2(s.y, 2.0))) - 0.5) * 0.3;
		col *= 0.74 + 0.38 * noise(vec2(p.x * 2.6, p.y * 0.2));
		// Rime caught on the upper edge of proud stones.
		hold = smoothstep(0.55, 0.95, s.w) * smoothstep(0.5, 0.8, s.y) * 0.5;
	} else if (pattern > 0.44) {
		// Straw laid by the armful, each lying its own way over the one below, so that no
		// line runs from ridge to eaves. Laid on the house's own axes: a roof that sags
		// has no two faces alike, and each would start its own pattern.
		p = vec2(abs(v_own_n.x) > 0.6 ? v_own.z : v_own.x, v_own.y * 1.5);
		vec2 arm = armful(p + (vec2(noise(p * 3.1), noise(p * 3.1 + 40.0)) - 0.5) * 0.42);
		float lie = p.x + p.y * (arm.x - 0.5) * 0.8;
		float comb = noise(vec2(lie * 27.0 + arm.x * 90.0, p.y * 4.2)) * 0.6 + noise(vec2(lie * 58.0 + arm.x * 50.0, p.y * 8.0)) * 0.4;
		// The cut ends of an armful stand up in the light over the shade they throw.
		float ends = smoothstep(0.0, 0.42, arm.y + (comb - 0.5) * 0.6);
		col = base * mix(0.55, 1.42, comb) * (0.8 + 0.4 * arm.x) * (0.8 + 0.4 * broad) * mix(0.74, 1.06, ends);
		// Old straw goes grey, black where it never dries, and green under the ropes.
		col = mix(col, vec3(dot(col, vec3(0.4))) * vec3(1.0, 0.98, 0.94), 0.35);
		float rot = fbm(p * vec2(0.9, 1.2) + 21.0);
		col *= 1.0 - 0.45 * smoothstep(0.52, 0.72, rot);
		col = mix(col, vec3(0.13, 0.145, 0.075) * (0.5 + comb), 0.55 * smoothstep(0.56, 0.7, fbm(p * 1.5 + 55.0)));
		rough = 0.95;
		slope += vec2((comb - 0.5) * 0.55 + (arm.x - 0.5) * 0.35, (0.5 - ends) * 0.3);
	} else if (pattern > 0.32) {
		// Split by hand: courses waver and no two slates are one width.
		p.y += (noise(p * vec2(1.1, 0.5)) - 0.5) * 0.12;
		float row = floor(p.y / 0.27);
		float x = p.x / (0.3 + 0.14 * hash(vec2(row, 8.0))) + hash(vec2(row, 2.0)) * 5.0;
		x += (noise(vec2(x * 0.9, row * 3.0)) - 0.5) * 0.7;
		vec2 f = vec2(fract(x), fract(p.y / 0.27 + (hash(vec2(floor(x), row + 0.5)) - 0.5) * 0.16));
		float id = hash(vec2(floor(x), row));
		float gap = 1.0 - smoothstep(0.0, 0.09, min(f.x, 1.0 - f.x));
		float lap = 1.0 - smoothstep(0.0, 0.2, f.y);
		col = base * (0.62 + 0.75 * id) * (0.82 + 0.36 * grain);
		col *= 1.0 - 0.6 * max(gap * 0.8, lap);
		rough = 0.5 + 0.25 * id;
		slope += vec2((id - 0.5) * 0.2, -0.16);
		hold = lap * 0.3 - 0.12;
	} else if (pattern > 0.18) {
		// Granite in place: tall joints, sloping beds, partings, ice in the seeps.
		float warp = fbm(p * 0.16) * 3.0;
		float lay = p.y * 1.0 + p.x * 0.2 + warp;
		float beds = noise(vec2(p.x * 0.28, lay * 0.85));
		float part = noise(vec2(p.x * 0.8 + 7.0, lay * 2.9));
		float jx = p.x * 0.42 + warp * 0.35 + (noise(p * 0.8) - 0.5) * 0.5;
		float joints = abs(fract(jx) - 0.5) * 2.0;
		float relief = clamp((beds * 0.42 + part * 0.2 + grain * 0.18 + noise(vec2(jx * 1.0, p.y * 0.12)) * 0.3 - 0.2) * 1.5, 0.0, 1.0);
		float crack = (1.0 - smoothstep(0.0, 0.1, joints)) * smoothstep(0.35, 0.6, noise(vec2(floor(jx), p.y * 0.35)));
		crack = max(crack, 1.0 - smoothstep(0.08, 0.3, relief));
		col = base * mix(0.5, 1.45, relief) * (0.8 + 0.4 * grain);
		col *= mix(vec3(1.0), vec3(1.16, 0.97, 0.9), smoothstep(0.5, 0.75, noise(p * 0.5 + 60.0)));
		col = mix(col, base * 0.34, crack * 0.75);
		col = mix(col, vec3(0.36, 0.37, 0.27), smoothstep(0.66, 0.85, noise(p * 3.3 + 12.0) * 0.6 + noise(p * 11.0) * 0.4) * 0.35);
		float run = p.x + noise(vec2(p.x * 0.3, p.y * 0.45)) * 1.6;
		float seep = smoothstep(0.78, 0.92, noise(vec2(run * 0.5 + 3.0, p.y * 0.05)) + (noise(vec2(p.x * 3.0, p.y * 0.4)) - 0.5) * 0.2);
		seep *= 1.0 - smoothstep(0.5, 0.8, n.y);
		// It hangs in ropes that run together lower down, with wet rock between them.
		float ropes = noise(vec2(p.x * 4.2 + 0.25 * sin(p.y * 0.9), p.y * 0.12));
		float rope = smoothstep(0.4, 0.56, ropes + (noise(vec2(p.x * 9.0, p.y * 0.3)) - 0.5) * 0.22);
		col = mix(col, base * 0.4, seep * 0.7);
		vec3 ice = ice_color * mix(0.42, 1.25, smoothstep(0.45, 0.85, ropes)) * (0.85 + 0.3 * grain);
		col = mix(col, ice, seep * rope * 0.85);
		rough = mix(0.88, 0.3, seep);
		vec2 dr = vec2(dFdx(relief), dFdy(relief));
		slope += clamp(-dr * 5.0, vec2(-0.6), vec2(0.6));
		hold = (relief - 0.5) * 0.35 + (part - 0.5) * 0.25;
	} else if (pattern > 0.14) {
		// Ice: milky where it froze in a hurry, dark and clear in between, wet all over.
		float milk = noise(vec2(p.x * 5.0, p.y * 0.5)) * 0.65 + noise(p * vec2(13.0, 2.0)) * 0.35;
		col = base * mix(0.42, 1.2, smoothstep(0.3, 0.75, milk));
		rough = 0.24;
		slope = vec2(milk - 0.5, 0.0) * 0.5;
	} else {
		float fibre = noise(vec2(p.x * 3.0, p.y * 24.0)) * 0.5 + noise(vec2(p.x * 24.0, p.y * 3.0)) * 0.5;
		col = base * (0.78 + 0.44 * fibre) * (0.86 + 0.28 * broad);
		rough = 0.8;
	}
	// Snow: thick on flats, thinning out with slope, ragged at its edge.
	float looks_up = UV.x > 1.0 ? UV.x - 2.0 : n.y;
	float lies = looks_up + hold + (broad - 0.5) * 0.7 + (grain - 0.5) * 0.16;
	float cover = smoothstep(0.66, 0.76, lies) * snow;
	if (pattern > 0.18 && pattern < 0.32) {
		// On living rock it is blown thin: ragged at the rim, broken by the stone.
		// The rock's own beds are laid for walls and smear on a ledge, so there the
		// noise is laid as if from above.
		vec2 q = vec2(p.x, v_world.y + (v_world.x + v_world.z) * 0.7071);
		lies = looks_up + hold * (1.0 - looks_up * 0.8) + (fbm(q * 0.5 + 7.0) - 0.5) * 0.5;
		lies += (fbm(q * 2.1 + 17.0) - 0.5) * 0.5 + (noise(q * 9.0) - 0.5) * 0.12;
		// A cliff is all steep: its narrow beds hold what little lies.
		float thin = UV.x > 1.0 ? 0.17 : 0.0;
		// So there it lies in broken lines along the beds, never in sheets.
		float ledge = v_world.y + p.x * 0.14 + fbm(p * 0.22) * 1.1;
		ledge = noise(vec2(p.x * 0.4 + 31.0, ledge * 1.7)) * 0.65 + noise(vec2(p.x * 1.6, ledge * 4.0)) * 0.35;
		float steep = UV.x > 1.0 ? 1.0 - smoothstep(0.66, 0.86, looks_up) : 0.0;
		lies += (smoothstep(0.46, 0.66, ledge) - 0.78) * 1.1 * steep;
		cover = smoothstep(0.62 - thin, 0.86 - thin, lies) * snow * 0.94;
	}
	if (pattern > 0.05 && pattern < 0.18) {
		cover *= 0.06;
	}
	vec3 sn = snow_color * (0.86 + 0.18 * broad);
	col = mix(col, sn, cover);
	rough = mix(rough, 0.92, cover);
	slope *= 1.0 - cover * 0.8;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + along * slope.x + up * slope.y, 0.0)).xyz);
}
