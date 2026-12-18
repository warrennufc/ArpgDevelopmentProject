shader_type spatial;
// Original stylised look for Emberfall tests: 3-band cel ramp, soft terminator,
// painterly colour lift, cold rim light. Inspiration only.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D emission_tex : source_color, hint_default_black;
uniform bool emission_on = false;
uniform vec3 rim_color : source_color = vec3(0.55, 0.75, 1.0);
uniform vec3 shadow_tint : source_color = vec3(0.45, 0.5, 0.78);

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	// painterly: lift saturation, flatten micro-contrast
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, 1.35);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (emission_on) {
		EMISSION = texture(emission_tex, UV).rgb * 3.0;
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.05, 0.05, ndl) * 0.6 + smoothstep(0.45, 0.55, ndl) * 0.4;
	vec3 lit = mix(shadow_tint * 0.35, vec3(1.0), band) * ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * lit / PI * 2.2;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += rim_color * smoothstep(0.35, 0.45, rim) * 0.25 * ATTENUATION * LIGHT_COLOR;
}
