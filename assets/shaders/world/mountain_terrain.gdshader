shader_type spatial;
// Emberfall mountain terrain (World & Levels, Act 2). Same painted ground as
// zone_terrain.gdshader (baked colour, brush breakup, wet sheen), plus rock on
// the steep faces: tilted granite beds with dark joints, scree below them, and
// snow caught on the ledges, so a shoulder is a rock face and not a smooth
// grey slope. Original work.

uniform float breakup_scale = 0.35;
uniform float detail_scale = 2.6;
uniform float breakup_strength = 0.3;
uniform vec3 wet_tint : source_color = vec3(0.55, 0.6, 0.72);
uniform vec3 rock_light : source_color = vec3(0.5, 0.455, 0.435);
uniform vec3 rock_dark : source_color = vec3(0.27, 0.245, 0.24);
uniform vec3 ledge_snow : source_color = vec3(0.68, 0.71, 0.78);
uniform float snow_line = 7.0;

varying vec3 v_world;
varying vec3 v_nrm;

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

// Relief of a weathered granite face, 0 in a gully to 1 on a proud ledge: long
// broken beds that dip along the face, thinner partings between them, and soft
// gullies running down it. Plain stretched noise, so there is no lattice or line.
float beds(vec2 along, float up) {
	float warp = fbm(along * 0.13) * 3.0;
	float lay = up + along.x * 0.18 + warp;
	float ledges = noise(vec2(along.x * 0.3 + along.y * 0.12, lay * 1.5));
	float partings = noise(vec2(along.x * 0.9 + 7.0, lay * 4.6));
	float gully = noise(vec2(along.x * 0.75 + warp * 0.8, up * 0.2 + along.y * 0.35 + 20.0));
	float grain = fbm(vec2(along.x * 2.2, lay * 3.4));
	return clamp((ledges * 0.36 + partings * 0.2 + gully * 0.24 + grain * 0.2 - 0.22) * 1.75, 0.0, 1.0);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = v_world.xz;
	float big = fbm(p * breakup_scale);
	float fine = fbm(p * detail_scale);
	vec3 col = COLOR.rgb * (1.0 - breakup_strength + 2.0 * breakup_strength * big);
	col *= 0.86 + 0.28 * fine;
	float wet = clamp(COLOR.a + (big - 0.5) * 0.25, 0.0, 1.0);
	col = mix(col, col * wet_tint * 0.7, wet * 0.6);

	float steep = 1.0 - normalize(v_nrm).y;
	// Bare rock belongs to the heights; the valley's banks stay earth and grass.
	float high = smoothstep(5.0, 9.0, v_world.y + (big - 0.5) * 3.0);
	float face = smoothstep(0.17, 0.32, steep + (big - 0.5) * 0.16) * mix(0.18, 1.0, high);
	vec2 along = vec2(p.x + p.y, p.x - p.y) * 0.7071;
	float bed = beds(along, v_world.y);
	float crack = 1.0 - smoothstep(0.1, 0.42, bed);
	vec3 rock = mix(rock_dark, rock_light, bed * (0.55 + 0.7 * fine));
	rock = mix(rock, rock_dark * 0.8, crack * 0.4);
	rock = mix(rock, vec3(0.33, 0.33, 0.22), smoothstep(0.62, 0.75, fbm(p * 0.9 + 31.0)) * 0.3);
	// Snow lies on the ledges, more with height, never on the sheer parts.
	float ledge = smoothstep(0.55, 0.75, bed) * smoothstep(0.42, 0.6, fbm(p * 1.3 + 5.0));
	ledge *= smoothstep(snow_line, snow_line + 6.0, v_world.y) * (1.0 - smoothstep(0.4, 0.6, steep));
	rock = mix(rock, ledge_snow, ledge * 0.85);
	// Scree and grit where the face meets the slope.
	float skirt = smoothstep(0.08, 0.17, steep) * (1.0 - face);
	float grit = smoothstep(0.52, 0.8, fbm(p * 5.5)) * skirt;
	col = mix(col, rock_dark * (0.9 + fine), grit * 0.55);
	col = mix(col, rock, face);

	wet *= 1.0 - face * 0.8;
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.32, wet);
	SPECULAR = mix(0.25, 0.5, wet);
	NORMAL_MAP = normalize(vec3(0.5 + (fine - 0.5) * 0.35, 0.5 + (big - 0.5) * 0.35, 1.0));
	NORMAL_MAP_DEPTH = 0.6;
	vec3 relief = vec3(dFdx(bed), dFdy(bed), 0.0);
	NORMAL = normalize(NORMAL - relief * face * 0.9);
	AO = 1.0 - crack * face * 0.25;
}
