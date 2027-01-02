shader_type canvas_item;
render_mode unshaded;
// The finished picture of a zone, painted over once more before it reaches the screen (docs/art/painted-picture.md):
//  - brush: fine texture away from the hero runs together into dabs, so the ground is a backdrop and
//    the hero, who stays sharp, is the most detailed thing on it,
//  - one colour: greys and weak colours take the zone's own three paints (dark, middle, light), while
//    strong colours (fire, blood, warning circles, magic) keep their hue and get stronger,
//  - a stage: the light gathers round the hero and sinks towards the zone's dark paint at the edges.
// It draws under the HUD and above the 3D picture. Original work.

uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 dark_paint : source_color = vec3(0.03, 0.05, 0.12);
uniform vec3 mid_paint : source_color = vec3(0.16, 0.24, 0.4);
uniform vec3 light_paint : source_color = vec3(0.62, 0.7, 0.8);
// How much of a grey's colour is the zone's paint.
uniform float paint : hint_range(0.0, 1.0) = 0.7;
// How much of its own weak tint a painted surface keeps on top, so grass, stone and wood stay apart.
uniform float own_hue : hint_range(0.0, 2.0) = 0.8;
// How warm the zone's plain ground is (red minus blue, as a share): only what is warmer counts as lit by fire.
uniform float warm_ground : hint_range(-0.5, 0.5) = 0.0;
// How much of its colour ground in strong firelight gives up.
uniform float fire_ground : hint_range(0.0, 1.0) = 0.7;
uniform float strength : hint_range(0.0, 3.0) = 1.5; // saturation of what keeps its own colour
uniform float exposure : hint_range(0.0, 2.0) = 0.9;
uniform float contrast : hint_range(1.0, 2.5) = 1.35;
// The level (0 to 1) the contrast bends round: it stays, darker sinks, lighter rises.
uniform float pivot = 0.34;
uniform float edge_dark : hint_range(0.0, 1.0) = 0.7;
uniform float brush : hint_range(0.0, 1.0) = 0.8;
// Dab size in pixels on a picture 1080 lines high.
uniform float brush_size = 3.0;
// Where the hero is on the screen, 0 to 1 each way.
uniform vec2 hero = vec2(0.5);

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

// The calmest of four overlapping squares round the pixel (Kuwahara): flattens grain, keeps edges.
vec3 dab(sampler2D tex, vec2 uv, vec2 reach) {
	vec3 best = vec3(0.0);
	float calm = 1e9;
	for (int q = 0; q < 4; q++) {
		vec2 side = vec2(float(q & 1) * 2.0 - 1.0, float(q >> 1) * 2.0 - 1.0);
		vec3 sum = vec3(0.0);
		float sq = 0.0;
		float l1 = 0.0;
		for (int x = 0; x < 3; x++) {
			for (int y = 0; y < 3; y++) {
				vec3 c = textureLod(tex, uv + side * vec2(float(x), float(y)) * 0.5 * reach, 0.0).rgb;
				float l = dot(c, LUMA);
				sum += c;
				l1 += l;
				sq += l * l;
			}
		}
		float unrest = sq / 9.0 - (l1 / 9.0) * (l1 / 9.0);
		if (unrest < calm) {
			calm = unrest;
			best = sum / 9.0;
		}
	}
	return best;
}

void fragment() {
	vec2 pixels = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 away = (SCREEN_UV - hero) * vec2(pixels.x / pixels.y, 1.0); // in picture heights
	// the hero and what he fights stay sharp: nothing is run together within arm's reach
	float backdrop = smoothstep(0.1, 0.22, length(away));
	vec3 c = textureLod(picture, SCREEN_UV, 0.0).rgb;
	if (brush * backdrop > 0.001) {
		vec2 reach = SCREEN_PIXEL_SIZE * brush_size * pixels.y / 1080.0;
		c = mix(c, dab(picture, SCREEN_UV, reach), brush * backdrop);
	}

	float most = max(c.r, max(c.g, c.b));
	float sat = most > 0.001 ? (most - min(c.r, min(c.g, c.b))) / most : 0.0;
	// a colour that means something: a strong one, or ground that a fire or a lantern warms
	float warm = smoothstep(0.1, 0.34, (c.r - c.b) / max(most, 0.001) - warm_ground)
		* smoothstep(0.12, 0.4, most);
	float own = max(smoothstep(0.32, 0.62, sat) * smoothstep(0.08, 0.25, most), warm * 0.75);
	// Ground that a fire paints orange gives way to the zone's paint, so that a red circle on it still
	// stands out: red is no orange, and a flame itself is both brighter and purer.
	float orange = smoothstep(0.07, 0.17, (c.g - c.b) / max(c.r - c.b, 0.001)) * step(c.g, c.r) * step(c.b, c.g);
	float flame = smoothstep(0.62, 0.78, sat) * smoothstep(0.65, 0.85, most);
	// the yellow heart of a flame is paler than its rim: yellower than any ground a fire lights
	flame = max(flame, smoothstep(0.62, 0.76, (c.g - c.b) / max(c.r - c.b, 0.001)) * smoothstep(0.45, 0.6, sat) * smoothstep(0.65, 0.85, most));
	float give = fire_ground * orange * own * (1.0 - flame);
	own -= give * own;
	float glow = own * smoothstep(0.45, 0.8, most); // fire, magic: lights its own corner of the stage

	float l = dot(c, LUMA);
	float stage = smoothstep(0.28, 0.95, length(away * vec2(0.82, 1.0)));
	float light = (1.0 - 0.3 * give) * exposure * mix(1.0, 1.0 - edge_dark, stage * (1.0 - glow * 0.7));
	// contrast round a dark middle, so the ground sinks and lit things stand out
	float deep = pow(clamp(l * light, 0.0, 1.0) / pivot, contrast) * pivot;
	deep = deep / (1.0 + max(deep - 0.55, 0.0) * 0.6);
	// where he fights the ground may be dim but never black: shade close to him keeps two thirds of its light
	float near = 1.0 - smoothstep(0.2, 0.6, length(away));
	deep = max(deep, l * 0.64 * near);
	// fire and magic keep the light they had: a yellow that is dimmed turns olive
	deep = mix(deep, max(deep, l), glow);

	vec3 painted = mix(dark_paint, mid_paint, smoothstep(0.0, 0.3, deep));
	painted = mix(painted, light_paint, smoothstep(0.26, 0.85, deep));
	painted *= deep / max(dot(painted, LUMA), 0.02);
	painted = max(painted + (c - vec3(l)) * (deep / max(l, 0.001)) * own_hue * (1.0 - give), vec3(0.0));
	vec3 kept = c * (deep / max(l, 0.001));
	kept = max(mix(vec3(deep), kept, strength), vec3(0.0));
	COLOR = vec4(mix(kept, painted, paint * (1.0 - own)), 1.0);
}
