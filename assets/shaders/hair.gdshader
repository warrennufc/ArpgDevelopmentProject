shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, alpha_to_coverage;
// The mark that keeps the red attack circle off bodies (BodyMark).
stencil_mode write, 1;
// Emberfall hair shading (art, 2026-12-19). Partner of painterly.gdshader for hair cards:
// alpha cut-out strips carrying a strand texture (see docs/art/blender/build_gear.py,
// strand_texture). What makes it read as hair from the game camera:
//  - two strand highlights along the hair direction (anisotropic, Kajiya-Kay style): a pale
//    one shifted toward the tip and a warm one tinted by the hair colour, broken up per strand,
//  - darker roots and a soft self-shadow toward the scalp, lighter ragged tips,
//  - the same soft three-step light ramp, cool shadows, hemisphere fill and cool rim as the
//    painterly shader, so hair sits in the painted look and not on top of it.
// Card UVs: U across the card, V along the strands with the root at V = 0. Original work.
// Look pass (21 Dec, QA: "brown wood-grain noise with sparkly specks", black brows):
//  - highlights now vary per clump (a few dozen ribbons across a card) rather than per texel
//    column, and are broader and softer; the per-strand break-up only shows when strands are
//    several pixels wide,
//  - strand colour is read slightly blurrier than the alpha, so the strand texture's light/dark
//    streaks don't alias into grain, and alpha is lifted with distance (mip level) so thin strands
//    keep their coverage instead of breaking into specks; with MSAA the cut edge is resolved
//    with alpha to coverage,
//  - lighter shadow floor and roots, so short cards (brows) don't sink to black,
//  - shading normals bent toward a head shell (outward from shell_center, in mesh space): each
//    card lit by its own flat normal made the crown a pile of light and dark shingles; bent, the
//    hair takes the light as one painted mass while the strand highlights still follow the cards.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float alpha_cut = 0.4;
uniform float color_lod_bias = 0.8; // colour read this many mips blurrier than the alpha
uniform float alpha_mip_lift = 0.2; // alpha gain per mip level, keeps far strands from thinning out
uniform float saturation = 0.75;
uniform float value_lift = 1.0; // gamma; 0.85 lifted dark brown to caramel under the key light
// overall darkening as a multiply, not gamma: gamma above 1 crushed the dark brows to black
uniform float value_scale = 0.4; // tuned in Forward+; 0.5 was light brown there, 0.68 ginger
// Orange is reserved for the ember and fire (QA on #61: the lit hair measured 86% orange-band
// pixels). Hair takes most of the light's own hue out, so a warm key shows dark brown, not copper;
// cutting saturation further instead turned it ash grey in neutral light.
uniform float light_neutral = 0.7; // 0 = light keeps its colour, 1 = light only adds brightness
uniform float root_dark = 0.2; // how dark the roots get (0 = no change)
uniform float root_length = 0.35; // share of the strand that fades from root shade to full colour
uniform float tip_lift = 0.04;
uniform vec3 shadow_tint : source_color = vec3(0.36, 0.38, 0.72);
uniform float shadow_floor = 0.42;
uniform float band_softness = 0.2;
uniform float diffuse_gain = 1.0;
// how much cast shadow (from the shadow map) darkens hair: cards shadowing each other at shadow-map
// resolution made hard black wedges across the crown, so only part of it is kept
uniform float cast_shadow = 0.12; // 0.35 left a bright hard wedge where the hair doesn't self-shadow
uniform vec3 sky_fill : source_color = vec3(0.42, 0.5, 0.72);
uniform vec3 ground_fill : source_color = vec3(0.27, 0.27, 0.29); // neutral: a brown bounce read auburn
uniform float fill_strength = 0.45;
// dark brown hair: the primary highlight is a soft warm sheen, not a white band (a pale 0.12 white
// highlight turned the crown blond and sparkled white on thin strands; QA on #61)
uniform vec3 spec1_color : source_color = vec3(0.78, 0.66, 0.52);
uniform float spec1_strength = 0.012; // 0.03 out-shone the hair itself: pale lit edges
uniform float spec1_power = 90.0;
uniform float spec1_shift = 0.12;
uniform float spec2_strength = 0.05;
uniform float spec2_power = 28.0;
uniform float spec2_shift = -0.1;
uniform float clumps = 20.0; // highlight ribbons across a card's width
uniform float strand_jitter = 0.16; // per-clump variation of the highlight position
uniform float clump_shade = 0.07; // per-clump value variation (light and dark locks)
uniform float fine_jitter = 0.12; // per-strand break-up, only where strands are big on screen
// head centre in posed mesh space: vertices arrive here already skinned, so PainterlyLook moves this
// with the Head bone; left at its rest value, a bent or rolling head is lit as if it hung below
uniform vec3 shell_center = vec3(0.0, 1.7, 0.0);
uniform float shell_blend = 0.0; // 0 = card normals, 1 = head shell normals
uniform vec3 rim_color : source_color = vec3(0.62, 0.78, 1.0);
uniform float rim_strength = 0.2;

#include "res://assets/shaders/hero_light.gdshaderinc"

varying float v_jit;
varying float v_clump;
varying float v_root;
varying vec3 v_tg; // strand direction (view space)
varying vec3 v_shell; // outward from the head centre (view space)

float hash1(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	v_shell = (MODELVIEW_MATRIX * vec4(VERTEX - shell_center, 0.0)).xyz;
}

void fragment() {
	// cards carry the hair volume's outward normals (build_gear castaway_hair): flip them for the
	// back face, so a card seen from behind is not shaded as if it faced into the head
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 ts = vec2(textureSize(albedo_tex, 0));
	vec2 dx = dFdx(UV) * ts;
	vec2 dy = dFdy(UV) * ts;
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	float a = texture(albedo_tex, UV).a * (1.0 + alpha_mip_lift * mip);
	ALPHA = clamp(a, 0.0, 1.0) * albedo_color.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	// Godot adds the scissor threshold to this edge, so alpha_cut here would eat strands up to 0.8
	ALPHA_ANTIALIASING_EDGE = 0.05;
	ALPHA_TEXTURE_COORDINATE = UV * ts;
	vec3 c = pow(texture(albedo_tex, UV, color_lod_bias).rgb * albedo_color.rgb, vec3(value_lift));
	c *= value_scale;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = clamp(mix(vec3(l), c, saturation), 0.0, 1.0);
	// roots in shade, tips a touch lighter (sun-bleached, thinner)
	v_root = smoothstep(0.0, root_length, UV.y);
	c *= mix(1.0 - root_dark, 1.0, v_root);
	c *= 1.0 + tip_lift * smoothstep(0.7, 1.0, UV.y);
	// locks: each clump a touch lighter or darker, so the hair reads as ribbons, not grain
	float ci = floor(UV.x * clumps);
	v_clump = hash1(ci * 7.13 + 1.7) - 0.5;
	c *= 1.0 + v_clump * clump_shade * 2.0;
	ALBEDO = c;
	v_tg = normalize(BINORMAL);
	NORMAL = normalize(mix(NORMAL, normalize(v_shell), shell_blend));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	// strands run along V: each clump gets its own highlight offset; single strands (512 columns)
	// only add theirs once a strand column is wider than about two pixels
	float strand_px = 1.0 / max(length(vec2(dFdx(UV.x), dFdy(UV.x))) * 512.0, 1e-4);
	float fine = smoothstep(1.0, 3.0, strand_px);
	v_jit = (hash1(ci) - 0.5) * strand_jitter
		+ (hash1(floor(UV.x * 512.0)) - 0.5) * fine_jitter * fine;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 fill = mix(ground_fill, sky_fill, abs(wn.y) * 0.5 + 0.5);
	EMISSION = ALBEDO * fill * fill_strength * mix(0.6, 1.0, v_root);
	EMISSION += hero_glow(ALBEDO, NORMAL, VIEW, wn.y, 0.0);
}

float strand_spec(vec3 tangent, vec3 n, vec3 h, float shift, float power) {
	vec3 tt = normalize(tangent + n * shift);
	float th = dot(tt, h);
	float sin_th = sqrt(max(1.0 - th * th, 0.0));
	return pow(sin_th, power) * smoothstep(-1.0, 0.0, th);
}

void light() {
	float key_luma = dot(LIGHT_COLOR, vec3(0.299, 0.587, 0.114));
	vec3 light_col = mix(LIGHT_COLOR, vec3(key_luma), light_neutral);
	// cards are two-sided: light the side we see
	float ndl = dot(NORMAL, LIGHT);
	float wrap = ndl * 0.5 + 0.5; // hair scatters light, so the ramp wraps further round
	float s = band_softness;
	float band = smoothstep(0.25 - s, 0.25 + s, wrap) * 0.5
		+ smoothstep(0.5 - s, 0.5 + s, wrap) * 0.3
		+ smoothstep(0.75 - s, 0.75 + s, wrap) * 0.2;
	// only the key light's shadow is softened: for lamps ATTENUATION is also the distance falloff
	float att = LIGHT_IS_DIRECTIONAL ? mix(1.0, ATTENUATION, cast_shadow) : ATTENUATION;
	float lit = band * att * mix(0.55, 1.0, v_root);
	vec3 shade = mix(shadow_tint * shadow_floor, vec3(1.0), lit);
	// Godot multiplies DIFFUSE_LIGHT by ALBEDO after light(); multiplying here too squared the
	// albedo, so dark brown diffuse went near black and the strand highlights alone carried the
	// hair (the grain and sparkle). Diffuse now carries the form and highlights sit on top.
	DIFFUSE_LIGHT += light_col * shade / PI * diffuse_gain;
	// two strand highlights along the hair direction (BINORMAL follows V)
	vec3 h = normalize(LIGHT + VIEW);
	// keep the strand direction but make it tangent to the bent (shell) normal, so neighbouring
	// cards at different angles share one highlight band instead of a patchwork of them
	vec3 tg = normalize(v_tg - NORMAL * dot(v_tg, NORMAL));
	float sp1 = strand_spec(tg, NORMAL, h, spec1_shift + v_jit, spec1_power);
	float sp2 = strand_spec(tg, NORMAL, h, spec2_shift + v_jit, spec2_power);
	float vis = att * smoothstep(0.0, 0.4, wrap) * mix(0.5, 1.0, v_root);
	SPECULAR_LIGHT += (spec1_color * sp1 * spec1_strength
		+ ALBEDO * 1.4 * sp2 * spec2_strength) * light_col * vis;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	DIFFUSE_LIGHT += rim_color * smoothstep(0.3, 0.6, rim) * smoothstep(0.3, 0.7, wrap)
		* rim_strength * att * light_col;
}
