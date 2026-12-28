shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Emberfall pine needles (World & Levels, Slieve Morne): each card is one spray of
// needles, fanning up from the middle of its lower edge, drawn here with no texture.
// COLOR.rgb tints a card, COLOR.a is the card's own random number. Normals point out
// from the crown so a pad of cards shades as one soft mass. Original work.

uniform float sway_strength = 0.012;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = world.x * 0.23 + world.z * 0.19;
	vec3 sway = vec3(sin(TIME * 0.9 + phase), 0.0, cos(TIME * 0.7 + phase));
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway * sway_strength * VERTEX.y, 0.0)).xyz;
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.0)) * vec2(2.0, 1.0);
	float r = length(p);
	float a = atan(p.x, p.y);
	// Fifteen or so needles, each its own length, thinning to a point.
	float k = a * 7.0 + COLOR.a * 17.0;
	float id = floor(k) + floor(COLOR.a * 60.0) * 31.0;
	float reach = 0.62 + 0.38 * hash(id);
	float across = abs(fract(k) - 0.5) * 2.0;
	float body = 1.0 - smoothstep(0.0, 0.16, across - (1.0 - r / reach) * 1.35);
	float heart = 1.0 - smoothstep(0.3, 0.4, r);
	ALPHA = clamp(max(body * step(r, reach), heart), 0.0, 1.0) * step(abs(a), 1.45);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * 64.0;
	ALBEDO = COLOR.rgb * (0.5 + 0.75 * r) * (0.8 + 0.4 * hash(id + 3.0));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	BACKLIGHT = ALBEDO * 0.25;
}
