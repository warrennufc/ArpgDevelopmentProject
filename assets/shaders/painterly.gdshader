shader_type spatial;
// Emberfall painterly shading (art direction v0.7, chosen by M 2026-12-18).
// Soft two-band cel light with a cool shadow tint, a stylised metal highlight,
// a cold rim on the lit edge, lifted saturation and emissive glow for bloom.
// Use it on characters, gear and world props. Original work.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D mr_tex : hint_default_white, filter_linear_mipmap; // G roughness, B metal (glTF)
uniform float metallic_scale = 1.0;
uniform sampler2D normal_tex : hint_roughness_normal, filter_linear_mipmap;
uniform bool use_normal = false;
uniform float normal_strength = 0.7; // softened: painterly, not gritty
uniform sampler2D emission_tex : source_color, hint_default_black;
uniform float emission_energy = 3.0;
uniform float saturation = 1.3;
uniform vec3 shadow_tint : source_color = vec3(0.42, 0.48, 0.78);
uniform float shadow_floor = 0.32;
uniform float band_softness = 0.06;
uniform vec3 rim_color : source_color = vec3(0.6, 0.78, 1.0);
uniform float rim_strength = 0.35;

varying float v_metal;
varying float v_rough;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 mr = texture(mr_tex, UV).rgb;
	v_rough = mr.g;
	v_metal = clamp(mr.b * metallic_scale, 0.0, 1.0);
	// metals keep a dark body (ambient included) so the highlight band carries them
	ALBEDO = clamp(mix(vec3(l), c, saturation), 0.0, 1.0) * mix(1.0, 0.65, v_metal);
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = texture(emission_tex, UV).rgb * emission_energy;
	// painted sheen on metal: a cool sky band on up-facing planes, cheap stand-in for reflections
	float sky = smoothstep(0.15, 0.55, NORMAL.y) - smoothstep(0.75, 0.95, NORMAL.y) * 0.5;
	EMISSION += c * v_metal * sky * vec3(0.55, 0.65, 0.85) * 0.45;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float s = band_softness;
	float band = smoothstep(-s, s, ndl) * 0.65 + smoothstep(0.5 - s, 0.5 + s, ndl) * 0.35;
	float lit = band * ATTENUATION;
	vec3 shade = mix(shadow_tint * shadow_floor, vec3(1.0), lit);
	// metals: darker body, bright crisp highlight band
	vec3 base = ALBEDO;
	DIFFUSE_LIGHT += base * LIGHT_COLOR * shade / PI * 1.7;
	vec3 h = normalize(LIGHT + VIEW);
	float spec_pow = mix(80.0, 8.0, v_rough);
	float spec = smoothstep(0.55, 0.62, pow(max(dot(NORMAL, h), 0.0), spec_pow)) * ATTENUATION;
	SPECULAR_LIGHT += mix(vec3(0.04), ALBEDO * 2.5, v_metal) * spec * LIGHT_COLOR * mix(0.25, 1.1, v_metal) * (1.0 - v_rough * 0.7);
	// cold rim on the edge facing the light
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float facing = smoothstep(-0.2, 0.4, ndl);
	DIFFUSE_LIGHT += rim_color * smoothstep(0.3, 0.42, rim) * facing * rim_strength * ATTENUATION * LIGHT_COLOR;
}
