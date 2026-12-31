// Emberfall limestone (World & Levels, Act 2's Barrowdeep). The generators bake
// base colour and shade into the vertex colour; this paints the surface from
// the world position: level beds with dark partings, black water streaks down
// the face that catch the light, and pale flowstone where the seep has been
// running longest. UV.x is how far passing hands have rubbed a wall smooth and pale:
// there the streaks and partings fade. Original work.
//
// CUT_OPEN (cave_rock_open.gdshader): a gate the road runs through sinks to a low cut
// while it stands between the camera and the hero (section.gdshaderinc). The cut shows
// a level bed of rubble, not the hollow stones. Shadows keep the whole gate.

#ifdef CUT_OPEN
#include "res://assets/shaders/world/cutaway.gdshaderinc"
#include "res://assets/shaders/world/section.gdshaderinc"
#endif

uniform vec3 calcite : source_color = vec3(0.62, 0.56, 0.45);
uniform vec3 damp : source_color = vec3(0.1, 0.105, 0.12);
uniform float seep = 1.0;
uniform float bed_scale = 1.35;

varying vec3 v_world;
varying vec3 v_nrm;
varying vec3 v_obj;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	v_obj = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef CUT_OPEN
	float stands = 0.0;
	if (!IN_SHADOW_PASS) {
		stands = section_height(v_obj, CAMERA_POSITION_WORLD, INV_VIEW_MATRIX, MODEL_MATRIX);
		if (v_obj.y > stands) {
			discard;
		}
	}
#endif
	vec3 p = v_world;
	float rough_left = 1.0 - 0.85 * clamp(UV.x, 0.0, 1.0);
	float broad = noise(p * 0.45);
	float fine = noise(p * 5.5);
	float grain = noise(p * 15.0);
	float side = 1.0 - smoothstep(0.45, 0.8, abs(v_nrm.y));
	float lay = p.y * bed_scale + broad * 1.6;
	float bed = noise(vec3(p.x * 0.35, lay * 2.2, p.z * 0.35));
	float parting = 1.0 - smoothstep(0.0, 0.14, abs(fract(lay) - 0.5 + (fine - 0.5) * 0.16));
	parting *= rough_left * smoothstep(0.35, 0.6, noise(vec3(p.x * 0.7, floor(lay), p.z * 0.7)));
	vec3 col = COLOR.rgb * (0.62 + 0.38 * fine + 0.3 * (grain - 0.5) + 0.35 * (bed - 0.4));
	col *= 1.0 - 0.4 * parting * side;
	float run = noise(vec3(p.x * 1.7, p.y * 0.16, p.z * 1.7));
	float wet = smoothstep(0.46, 0.86, run) * side * seep * rough_left;
	float flow = smoothstep(0.42, 0.9, noise(vec3(p.x * 0.3 + 9.0, p.y * 0.1, p.z * 0.3)) * 0.7 + run * 0.3) * side * seep * rough_left;
	float lit = dot(COLOR.rgb, vec3(0.333));
	vec3 stone = calcite * (0.6 + 0.4 * noise(vec3(p.x * 4.0, p.y * 0.5, p.z * 4.0))) * clamp(lit * 3.2, 0.0, 1.0);
	col = mix(col, stone, flow * 0.7);
	col = mix(col, damp * clamp(lit * 4.0, 0.0, 1.0), wet * 0.6);
	// A face seen edge-on can blend its colour far out of range, and glow then spreads that
	// one pixel into a white ball (#376).
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.92, 0.34, max(wet, flow * 0.7));
	SPECULAR = mix(0.2, 0.5, max(wet, flow));
	float relief = fine * 0.5 + bed * 0.6 - parting * 0.5 * side;
	NORMAL = normalize(NORMAL - vec3(dFdx(relief), dFdy(relief), 0.0) * 1.1);
#ifdef CUT_OPEN
	if (!FRONT_FACING) {
		// Looking into a cut stone: paint what the eye meets at the cut itself.
		vec3 eye = -normalize(INV_VIEW_MATRIX[2].xyz);
		vec3 at = v_world + eye * ((stands - v_obj.y) / eye.y);
		float lump = noise(vec3(at.x * 3.0, 0.0, at.z * 3.0));
		float grit = noise(vec3(at.x * 11.0, 4.0, at.z * 11.0));
		ALBEDO = vec3(0.33, 0.32, 0.3) * (0.6 + 0.5 * lump + 0.3 * grit);
		ROUGHNESS = 1.0;
		SPECULAR = 0.1;
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
#endif
}
