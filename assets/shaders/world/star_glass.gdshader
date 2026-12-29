shader_type spatial;
// Emberfall star-glass (World & Levels, Act 4): dark crystal grown where the star
// fell. Nearly black glass, each facet its own depth of blue, a thin worn light along
// every arris, and cold white light in straight, jagged fractures that pulse slowly.
// Never green (hostile colour) and never orange (fire only).
//
// Vertex colour red is the light in the piece. Alpha says what the rest means (see
// city_kit.gd): 1 plain glass (globes), down to 0.76 the more frosted (the kneeling
// court: glass_court.gd), 0.5 a crystal's shaft
// (green across the face, blue up it), 0 its point (green and blue the weights of its
// two foot corners). Original work.

uniform vec3 glass_color : source_color = vec3(0.075, 0.09, 0.125);
uniform vec3 deep_color : source_color = vec3(0.3, 0.42, 0.62);
uniform vec3 vein_color : source_color = vec3(0.62, 0.76, 1.0);
uniform vec3 frost_color : source_color = vec3(0.7, 0.76, 0.86);
uniform float vein_energy = 2.2;
// Fractures per metre.
uniform float vein_scale = 0.8;
uniform float pulse_speed = 0.35;
// Light from what the crystal grows out of, held in its root and gone by its point (the
// Ember Heart: rath_heart.gd). Off everywhere else.
uniform vec3 root_color : source_color = vec3(0.0);
uniform float root_energy = 0.0;

varying vec3 v_world;
varying vec3 v_normal_w;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

// Distance to the nearest wall between two shattered cells. The glass broke along
// planes, so on a facet the walls are straight lines that meet at corners.
float fracture(vec3 p) {
	vec3 n = floor(p - 0.5);
	float d1 = 1e4;
	float d2 = 1e4;
	vec3 c1 = vec3(0.0);
	vec3 c2 = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		vec3 g = n + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 c = g + 0.15 + 0.7 * vec3(hash(g), hash(g + 19.0), hash(g + 47.0));
		float d = dot(c - p, c - p);
		if (d < d1) {
			d2 = d1;
			c2 = c1;
			d1 = d;
			c1 = c;
		} else if (d < d2) {
			d2 = d;
			c2 = c;
		}
	}
	return (d2 - d1) * 0.5 / max(length(c2 - c1), 0.05);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// The true eye: VIEW fans out under the orthographic game camera.
	vec3 eye = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : VIEW;
	float facet = hash(floor(normalize(v_normal_w) * 6.0));
	bool shaft = COLOR.a > 0.25 && COLOR.a < 0.75;
	bool point = COLOR.a <= 0.25;
	float up = shaft ? COLOR.b : (point ? 1.0 : 0.3);
	float arris = 0.0;
	if (shaft || point) {
		float in_from = shaft ? min(COLOR.g, 1.0 - COLOR.g) : min(min(COLOR.g, COLOR.b), 1.0 - COLOR.g - COLOR.b);
		arris = 1.0 - smoothstep(0.0, clamp(fwidth(COLOR.g) * 1.6, 0.02, 0.12), in_from);
		// Worn unevenly: bright where a sharp edge is left, gone where it is chipped.
		arris *= smoothstep(0.3, 0.75, noise(v_world * 1.9 + 31.0));
	}
	// Fractures, kinked a little, lit in runs and dark between them.
	vec3 kink = vec3(noise(v_world * 3.1), noise(v_world * 3.1 + 9.0), noise(v_world * 3.1 + 21.0)) - 0.5;
	float wall = fracture(v_world * vein_scale + kink * 0.16);
	float px = fwidth(dot(v_world, vec3(0.577))) * vein_scale;
	float vein = 1.0 - smoothstep(0.003, 0.008 + px, wall);
	float halo = 1.0 - smoothstep(0.0, 0.13, wall);
	float rare = shaft || point ? 0.0 : 0.13;
	float lit = smoothstep(0.52 + rare, 0.7 + rare, noise(v_world * 0.75 + 11.0) + (0.4 - up) * 0.12);
	float pulse = 0.65 + 0.35 * sin(TIME * pulse_speed * 6.2831 + v_world.y * 0.5 + facet * 3.0);
	// Light held deep in the glass, clouded and stronger toward the root.
	float cloud = noise(v_world * 1.7 + eye * 0.4) * 0.6 + noise(v_world * 4.3) * 0.4;
	float held = mix(0.9, 0.25, up) * smoothstep(0.3, 0.8, cloud) * (0.4 + facet);
	float skim = pow(1.0 - clamp(dot(NORMAL, eye), 0.0, 1.0), 3.0);
	ALBEDO = glass_color * (0.25 + 2.1 * facet * facet) * (0.8 + 0.4 * cloud) + deep_color * arris * 0.35;
	// Frost: the pale bloom that lets a face, a hand or a fold be read in black glass. It
	// lies thickest on what looks up.
	float frost = shaft || point ? 0.0 : clamp((1.0 - COLOR.a) * 4.2, 0.0, 1.0);
	float skyward = 0.35 + 0.65 * smoothstep(-0.2, 0.8, normalize(v_normal_w).y);
	ALBEDO = mix(ALBEDO, frost_color * (0.8 + 0.4 * cloud), frost * skyward);
	METALLIC = 0.0;
	ROUGHNESS = mix(0.24 + 0.16 * facet, 0.5, arris);
	SPECULAR = 0.42;
	EMISSION = vein_color * (vein * lit * pulse * vein_energy + halo * halo * lit * 0.12) * COLOR.r;
	// A lamp's globe that still holds its spark (plain glass at full red) burns white.
	if (!shaft && !point) {
		EMISSION += vein_color * smoothstep(0.93, 1.0, COLOR.r) * 2.6 * (0.55 + 0.45 * dot(NORMAL, eye));
	}
	EMISSION += deep_color * (held * 0.07 * COLOR.r + arris * 0.1 + skim * 0.16);
	if (root_energy > 0.0 && (shaft || point)) {
		float breath = 0.86 + 0.14 * sin(TIME * 0.9);
		float root = pow(1.0 - 0.97 * up, 3.2) * (0.3 + 1.1 * facet) * (0.7 + 0.6 * cloud);
		EMISSION += root_color * root * root_energy * breath;
	}
}

// One long facet used to flash as a flat grey plank: the stock highlight takes the
// fanned-out VIEW. The true eye instead, and a ceiling on how bright a facet gets.
void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	vec3 lit = LIGHT_COLOR * ATTENUATION * facing;
	DIFFUSE_LIGHT += lit / PI;
	vec3 eye = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : VIEW;
	float ndh = max(dot(NORMAL, normalize(LIGHT + eye)), 0.0);
	SPECULAR_LIGHT += lit * SPECULAR_AMOUNT * min(pow(ndh, mix(90.0, 20.0, ROUGHNESS)) * 0.35, 0.12);
}
