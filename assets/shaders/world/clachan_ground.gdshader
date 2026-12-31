shader_type spatial;
// Emberfall clachan ground (World & Levels, Ballywrack). A shore town paves its
// lanes with what it throws away: crushed cockle and limpet shell trodden into the
// mud, with flat beach cobbles set down the middle and round the fire. Trodden
// ground is warm and pale so the hero, whose clothes are dark, is easy to find
// (#214); the turf beside it stays dark. Its pattern is held quiet on purpose.
//
// COLOR.rgb base tone, COLOR.a wetness; UV2.x how trodden (0 turf, 1 lane,
// up to 2 a hollow that holds rain), UV2.y how much set cobble. Original work.

#include "res://assets/shaders/world/coast_common.gdshaderinc"

uniform vec3 sky_color : source_color = vec3(0.42, 0.47, 0.52);
uniform vec3 puddle_color : source_color = vec3(0.13, 0.125, 0.115);
uniform vec3 cobble_color : source_color = vec3(0.64, 0.6, 0.52);
uniform vec3 cliff_color : source_color = vec3(0.11, 0.12, 0.14);
uniform float cobble_size = 0.36;

varying vec3 v_world;
varying vec3 v_up;
varying float v_gloss; // 1 in a puddle, a little on wet stone

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

// Rounded stones fitted side by side. x: distance to the joint, y: stone id,
// zw: offset from the stone's middle.
vec4 cobbles(vec2 p) {
	vec2 cell = floor(p);
	float near = 8.0;
	float next = 8.0;
	vec2 best = vec2(0.0);
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 at = c + 0.5 + (vec2(hash(c + 1.7), hash(c + 8.3)) - 0.5) * 0.62;
			float d = length(p - at);
			if (d < near) {
				next = near;
				near = d;
				best = p - at;
				id = hash(c + 21.0);
			} else if (d < next) {
				next = d;
			}
		}
	}
	return vec4(next - near, id, best);
}

void fragment() {
	vec2 p = v_world.xz;
	float flat_ground = smoothstep(0.93, 0.985, normalize(v_up).y);
	float broad = fbm(p * 0.17);
	float mid = noise(p * 0.8 + 5.0);
	float fine = noise(p * 9.0) * 0.6 + noise(p * 23.0) * 0.4;
	float trod = smoothstep(0.3, 0.62, UV2.x + (noise(p * 1.7 + 4.0) - 0.5) * 0.5 + (fine - 0.5) * 0.16);
	float wet = clamp(COLOR.a + (broad - 0.5) * 0.5, 0.0, 1.0);

	// Turf: dull winter grass, broken up by hand-wide brush marks.
	vec3 turf = COLOR.rgb * (0.8 + 0.4 * broad) * (0.94 + 0.12 * mid) * (0.86 + 0.28 * fine);
	turf = mix(turf, vec3(dot(turf, vec3(0.3, 0.55, 0.15))) * vec3(1.06, 1.0, 0.88), 0.45);

	// Shell grit: large soft stretches worn paler or left muddier, a few whole shells.
	float stretch = smoothstep(0.25, 0.75, noise(p * 0.22 + 21.0) * 0.7 + noise(p * 0.6 + 2.0) * 0.3);
	vec3 grit = COLOR.rgb * (0.76 + 0.36 * stretch) * (0.9 + 0.2 * fine);
	vec2 g = p * 5.2;
	vec2 cell = floor(g);
	vec2 off = fract(g) - 0.5 - (vec2(hash(cell + 2.3), hash(cell + 6.1)) - 0.5) * 0.5;
	float turn = hash(cell + 5.0) * 6.28;
	off = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * off;
	float shell = smoothstep(0.24, 0.17, length(off * vec2(1.0, 1.5))) * step(0.92, hash(cell));
	grit = mix(grit, vec3(0.62, 0.59, 0.52), shell * 0.5);

	// Set cobbles, their tops worn smooth and the joints full of the same grit.
	vec4 cob = cobbles(p / cobble_size + (vec2(noise(p * 1.6), noise(p * 1.6 + 9.0)) - 0.5) * 0.5);
	float laid = smoothstep(0.36, 0.6, UV2.y + (noise(p * 0.9 + 60.0) - 0.5) * 0.7 + (cob.y - 0.5) * 0.3) * trod;
	float top = smoothstep(0.05, 0.2, cob.x);
	vec3 stone = cobble_color * (0.78 + 0.3 * cob.y) * (0.92 + 0.16 * fine);
	stone *= mix(vec3(1.0), vec3(0.86, 0.92, 1.0), step(0.7, fract(cob.y * 7.3)));
	vec3 paved = mix(COLOR.rgb * 0.7, stone, top);
	vec3 way = mix(grit, paved, laid);
	vec3 col = mix(turf, way, trod);

	// Puddles stand where the way is worn hollow, never on turf or a slope.
	float hollow = noise(p * vec2(0.42, 0.5) + 3.0) * 0.66 + noise(p * 1.1 + 8.0) * 0.26 + noise(p * 4.2) * 0.08;
	hollow -= smoothstep(0.997, 0.955, normalize(v_up).y) * 0.4 + (1.0 - trod) * 0.4 + 0.05 * top * laid;
	// A set hollow: the noise decides its outline, the layout only where it lies.
	hollow += clamp(UV2.x - 1.0, 0.0, 1.0) * 0.3 + smoothstep(0.1, 0.6, UV2.x - 1.0) * (noise(p * 1.9 + 30.0) - 0.4) * 0.3;
	// Behind the cliff's columns is only shadow, not a bare slope catching the light.
	float face = smoothstep(0.86, 0.68, normalize(v_up).y);
	col = mix(col, cliff_color * (0.8 + 0.4 * broad), face);

	float line = 0.7;
	float pool = smoothstep(line, line + 0.06, hollow);
	float damp = smoothstep(line - 0.17, line, hollow);
	float soak = clamp(max(smoothstep(0.4, 1.0, wet) * 0.6, damp * 0.7), 0.0, 1.0);
	col *= mix(1.0, 0.74, soak);

	vec3 tilt = vec3(cob.z, 0.0, cob.w) * (1.0 - top * 0.6) * laid * trod * 0.3;
	vec2 r = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * p * 11.0;
	tilt += vec3(noise(r) - 0.5, 0.0, noise(r + 7.3) - 0.5) * 0.12;
	float rough = mix(0.95, 0.55, soak);
	vec3 n = NORMAL;
	vec3 glow = vec3(0.0);
	if (pool > 0.01) {
		vec3 rings = rain_ring(p, 0.45, TIME) + rain_ring(p + 5.3, 0.6, TIME + 0.3);
		vec3 chop = vec3(noise(p * 4.0 + TIME) - 0.5, 0.0, noise(p * 4.0 + 9.0 - TIME) - 0.5);
		tilt = mix(tilt, vec3(rings.x, 0.0, rings.y) * 0.35 + chop * 0.2, pool);
		n = normalize(mix(n, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, pool));
		// Shallow enough to see the grit through it.
		col = mix(col, mix(puddle_color, col, 0.3), pool);
		rough = mix(rough, 0.25, pool);
		float sky = 0.2 + 0.6 * smoothstep(0.28, 0.78, noise(p * vec2(0.7, 1.6) + 4.0 + chop.xz * 0.5));
		glow = sky_color * (sky + rings.z * 0.6) * 0.45 * pool;
	}
	v_gloss = max(pool * 0.55, soak * 0.12 * trod);
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.4, max(pool, soak * trod)) * mix(0.6, 1.0, flat_ground);
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(tilt, 0.0)).xyz);
}

void light() {
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += facing * ATTENUATION * LIGHT_COLOR / PI;
	vec3 mirrored = reflect(-eye_dir(VIEW, PROJECTION_MATRIX), NORMAL);
	float along = clamp(dot(mirrored, LIGHT), 0.0, 1.0);
	// A flame lies in a puddle as a streak, not as a lit sheet of gold; the storm
	// sun only leaves a faint glint.
	float lobe = LIGHT_IS_DIRECTIONAL ? pow(along, 24.0) * 0.06 : pow(along, 22.0) * 0.8 + pow(along, 90.0) * 2.0;
	SPECULAR_LIGHT += lobe * v_gloss * ATTENUATION * LIGHT_COLOR;
}
