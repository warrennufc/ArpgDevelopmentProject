shader_type spatial;
// The each-uisce's body: painted hide, kelp and iron in one drawing, lit as painterly.gdshaderinc
// lights everything else, with the gloss of wet hide on top. fade turns what is flesh into seawater.
// mr_tex: R is 1 on flesh and 0 on iron, which never dissolves; G roughness, B metal.
// The torn ends of the kelp are cut out of albedo_tex by its alpha.
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mr_tex : filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform float normal_strength = 0.9;
uniform float normal_far = 0.5;
uniform float value_lift = 0.72;
uniform float saturation = 1.1;
uniform float wet_gloss = 0.42;

uniform float fade : hint_range(0.0, 1.0) = 0.0;
// Height of the ground under the head, in the body's frame: the iron drops to it as the hide goes.
uniform float iron_floor = 0.0;
uniform vec3 water : source_color = vec3(0.10, 0.25, 0.27);
uniform vec3 deep : source_color = vec3(0.03, 0.09, 0.11);
uniform vec3 foam : source_color = vec3(0.72, 0.82, 0.8);

uniform vec3 shadow_tint : source_color = vec3(0.36, 0.38, 0.72);
uniform float shadow_floor = 0.3;
uniform float band_softness = 0.08;
uniform float brush_scale = 9.0;
uniform float brush_strength = 0.18;
uniform vec3 sky_fill : source_color = vec3(0.42, 0.5, 0.72);
uniform vec3 ground_fill : source_color = vec3(0.36, 0.28, 0.22);
uniform float fill_strength = 1.25;
uniform float top_light = 0.2;
// Cold light along the upper outline, whatever lights the zone: it parts him from dark water.
uniform float edge_light = 0.16;
uniform vec3 rim_color : source_color = vec3(0.62, 0.78, 1.0);
uniform float rim_strength = 0.6;

varying vec3 place;
varying float v_brush;
varying float v_rough;
varying float v_metal;
varying float v_wet;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

const float IRON_HALF = 0.016; // half the thickness that iron on the ground keeps
const vec3 IRON_FALLS = vec3(-0.90, 0.0, -0.436); // which way the empty bridle topples

// The head melts out of the bridle: it topples like a thing let go, each part in its own moment,
// and lies as an open tangle. At the end only the links' own thickness stands off the ground.
void drop_iron(inout vec3 at, inout vec3 normal) {
	float late = 0.25 * noise(at * 4.0 + 20.0);
	float t = clamp((fade - 0.2 - late) / 0.55, 0.0, 1.0);
	float turn = t * t * 1.5708;
	float high = at.y - iron_floor;
	normal = normalize(normal + IRON_FALLS * normal.y * sin(turn)
		- vec3(0.0, dot(normal, IRON_FALLS) * sin(turn) + normal.y * (1.0 - cos(turn)), 0.0));
	float lie = IRON_HALF * (1.0 + 0.5 * noise(at * 9.0 + 20.0) + normal.y);
	at += IRON_FALLS * max(high, 0.0) * sin(turn) * 0.8;
	at.y = iron_floor + high * cos(turn) + lie * t * t;
}

void vertex() {
	place = VERTEX;
	if (fade > 0.0) {
		if (textureLod(mr_tex, UV, 0.0).r < 0.5) {
			drop_iron(VERTEX, NORMAL);
		} else {
			// Melting flesh sags before it goes.
			VERTEX.y -= fade * fade * 0.25 * noise(VERTEX * 5.0 + 20.0);
		}
	}
}

void fragment() {
	vec4 paint = texture(albedo_tex, UV);
	if (paint.a < 0.5) {
		discard;
	}
	vec3 mr = texture(mr_tex, UV).rgb;
	float edge = 0.0;
	float turned = 0.0;
	if (fade > 0.0 && mr.r > 0.5) {
		float grain = noise(place * 7.0 + 20.0) * 0.7 + noise(place * 19.0 + 20.0) * 0.3;
		float left = grain - fade * 1.15 + 0.06;
		if (left < 0.06) {
			discard;
		}
		turned = smoothstep(0.0, 0.45, fade);
		edge = 1.0 - smoothstep(0.06, 0.12, left);
	}
	vec3 c = pow(paint.rgb, vec3(value_lift));
	c = max(mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, saturation), vec3(0.0));
	c = mix(c, mix(deep, water, noise(place * 4.0 + 20.0)), turned * 0.9);
	c = mix(c, foam, edge * 0.8);
	v_rough = mix(mr.g, 0.15, turned);
	v_metal = mr.b;
	v_wet = mr.r * (1.0 - v_rough);
	float px = max(length(fwidth(place)), 1e-5);
	float fine = smoothstep(1.5, 4.0, 1.0 / (brush_scale * 2.3 * px));
	vec3 bp = (place + 20.0) * brush_scale;
	v_brush = noise(bp * vec3(1.0, 2.6, 1.0)) * 0.65
		+ (noise(bp * 2.3) - 0.5) * 0.35 * fine - 0.325;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength * mix(1.0, normal_far, smoothstep(0.004, 0.016, px));
	ALBEDO = c * mix(1.0, 0.62, v_metal);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 fill = mix(ground_fill, sky_fill, wn.y * 0.5 + 0.5);
	EMISSION = ALBEDO * fill * fill_strength * (1.0 + v_brush * 0.5);
	EMISSION += ALBEDO * top_light * smoothstep(-0.2, 0.9, wn.y);
	float outline = smoothstep(0.45, 0.85, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	EMISSION += rim_color * outline * smoothstep(-0.3, 0.6, wn.y) * edge_light * mr.r;
	float sky = smoothstep(0.15, 0.55, wn.y) - smoothstep(0.75, 0.95, wn.y) * 0.5;
	// Iron on the ground all faces the sky: it stays dull rust instead of turning pale.
	EMISSION += c * v_metal * sky * vec3(0.55, 0.65, 0.85) * 0.5 * (1.0 - 0.8 * fade);
}

void light() {
	float ndl = dot(NORMAL, LIGHT) + v_brush * brush_strength;
	float s = band_softness;
	// Three soft steps: core shadow, half tone, full light.
	float band = smoothstep(-0.15 - s, -0.15 + s, ndl) * 0.45
		+ smoothstep(0.2 - s, 0.2 + s, ndl) * 0.35
		+ smoothstep(0.62 - s, 0.62 + s, ndl) * 0.2;
	float lit = band * ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * mix(shadow_tint * shadow_floor, vec3(1.0), lit) / PI * 1.7;
	float gleam = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(44.0, 8.0, v_rough));
	gleam = smoothstep(0.1, 1.0, gleam + v_brush * 0.25) * ATTENUATION;
	vec3 shine = mix(vec3(0.13, 0.16, 0.16) * wet_gloss * v_wet, ALBEDO * 1.3 * (1.0 - v_rough * 0.7), v_metal);
	SPECULAR_LIGHT += shine * gleam * LIGHT_COLOR;
	float to_eye = dot(NORMAL, VIEW);
	float rim = pow(1.0 - clamp(to_eye, 0.0, 1.0), 2.5) * smoothstep(-0.12, 0.03, to_eye);
	vec3 own = mix(vec3(1.0), min(ALBEDO * 2.0, vec3(1.0)), 0.6);
	DIFFUSE_LIGHT += rim_color * own * smoothstep(0.25, 0.9, rim) * smoothstep(-0.3, 0.4, ndl)
		* rim_strength * ATTENUATION * LIGHT_COLOR;
}
