shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Emberfall hair shading (art, 2026-12-19). Partner of painterly.gdshader for hair cards:
// alpha cut-out strips carrying a strand texture (see docs/art/blender/build_gear.py,
// strand_texture). What makes it read as hair from the game camera:
//  - two strand highlights along the hair direction (anisotropic, Kajiya-Kay style): a pale
//    one shifted toward the tip and a warm one tinted by the hair colour, broken up per strand,
//  - darker roots and a soft self-shadow toward the scalp, lighter ragged tips,
//  - the same soft three-step light ramp, cool shadows, hemisphere fill and cool rim as the
//    painterly shader, so hair sits in the painted look and not on top of it.
// Card UVs: U across the card, V along the strands with the root at V = 0. Original work.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float alpha_cut = 0.4;
// PLACEHOLDER (#110): the lit crown still reads light brown; next lever is the strand texture.
uniform float saturation = 0.8; // below 1: dark brown, not auburn, under the warm key
uniform float value_lift = 1.0; // 0.85 lifted dark brown to caramel under the key light
uniform float root_dark = 0.45; // how dark the roots get (0 = no change)
uniform float root_length = 0.35; // share of the strand that fades from root shade to full colour
uniform float tip_lift = 0.12;
uniform vec3 shadow_tint : source_color = vec3(0.36, 0.38, 0.72);
uniform float shadow_floor = 0.3;
uniform float band_softness = 0.12;
uniform vec3 sky_fill : source_color = vec3(0.42, 0.5, 0.72);
uniform vec3 ground_fill : source_color = vec3(0.36, 0.28, 0.22);
uniform float fill_strength = 0.3;
// dark brown hair: the primary highlight is a soft warm sheen, not a white band (a pale 0.12 white
// highlight turned the crown blond and sparkled white on thin strands; QA on #61)
uniform vec3 spec1_color : source_color = vec3(0.78, 0.66, 0.52);
uniform float spec1_strength = 0.045;
uniform float spec1_power = 160.0;
uniform float spec1_shift = 0.12;
uniform float spec2_strength = 0.16;
uniform float spec2_power = 40.0;
uniform float spec2_shift = -0.1;
uniform float strand_jitter = 0.35; // per-strand variation of the highlight position
uniform vec3 rim_color : source_color = vec3(0.62, 0.78, 1.0);
uniform float rim_strength = 0.35;

varying float v_jit;
varying float v_root;
varying vec3 v_tg; // strand direction (view space)

float hash1(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALPHA = t.a * albedo_color.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	vec3 c = pow(t.rgb * albedo_color.rgb, vec3(value_lift));
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = clamp(mix(vec3(l), c, saturation), 0.0, 1.0);
	// roots in shade, tips a touch lighter (sun-bleached, thinner)
	v_root = smoothstep(0.0, root_length, UV.y);
	c *= mix(1.0 - root_dark, 1.0, v_root);
	c *= 1.0 + tip_lift * smoothstep(0.7, 1.0, UV.y);
	ALBEDO = c;
	v_tg = normalize(BINORMAL);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// strands run along V, so each thin column of the card gets its own highlight offset
	v_jit = (hash1(floor(UV.x * 512.0)) - 0.5) * strand_jitter;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 fill = mix(ground_fill, sky_fill, abs(wn.y) * 0.5 + 0.5);
	EMISSION = ALBEDO * fill * fill_strength * mix(0.6, 1.0, v_root);
}

float strand_spec(vec3 tangent, vec3 n, vec3 h, float shift, float power) {
	vec3 tt = normalize(tangent + n * shift);
	float th = dot(tt, h);
	float sin_th = sqrt(max(1.0 - th * th, 0.0));
	return pow(sin_th, power) * smoothstep(-1.0, 0.0, th);
}

void light() {
	// cards are two-sided: light the side we see
	float ndl = dot(NORMAL, LIGHT);
	float wrap = ndl * 0.5 + 0.5; // hair scatters light, so the ramp wraps further round
	float s = band_softness;
	float band = smoothstep(0.25 - s, 0.25 + s, wrap) * 0.5
		+ smoothstep(0.5 - s, 0.5 + s, wrap) * 0.3
		+ smoothstep(0.75 - s, 0.75 + s, wrap) * 0.2;
	float lit = band * ATTENUATION * mix(0.55, 1.0, v_root);
	vec3 shade = mix(shadow_tint * shadow_floor, vec3(1.0), lit);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * shade / PI * 1.7;
	// two strand highlights along the hair direction (BINORMAL follows V)
	vec3 h = normalize(LIGHT + VIEW);
	vec3 tg = normalize(v_tg);
	float sp1 = strand_spec(tg, NORMAL, h, spec1_shift + v_jit, spec1_power);
	float sp2 = strand_spec(tg, NORMAL, h, spec2_shift + v_jit, spec2_power);
	float vis = ATTENUATION * smoothstep(0.0, 0.4, wrap) * v_root;
	SPECULAR_LIGHT += (spec1_color * sp1 * spec1_strength
		+ ALBEDO * 1.4 * sp2 * spec2_strength) * LIGHT_COLOR * vis;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	DIFFUSE_LIGHT += rim_color * smoothstep(0.3, 0.6, rim) * smoothstep(0.3, 0.7, wrap)
		* rim_strength * ATTENUATION * LIGHT_COLOR;
}
