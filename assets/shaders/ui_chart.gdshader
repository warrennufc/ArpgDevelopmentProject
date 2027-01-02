shader_type canvas_item;
// The map's ground and its edges, in metres, shown only where the hero has been.
uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec4 bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 ink : source_color = vec4(1.0);
uniform float grain = 0.0;
varying vec2 metres;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(0.0, 1.0, 57.0, 58.0) + dot(i, vec2(1.0, 57.0))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	metres = VERTEX;
}

void fragment() {
	float known = texture(seen, (metres - bounds.xy) / bounds.zw).r;
	// A torn edge instead of a round one, as of a map still being drawn.
	known = smoothstep(0.25, 0.6, known + (noise(metres * 0.55) - 0.5) * 0.35);
	float wash = 1.0 - grain * (noise(metres * 0.32) * 0.6 + noise(metres * 1.4) * 0.4);
	COLOR = vec4(ink.rgb * wash, ink.a * known);
}
