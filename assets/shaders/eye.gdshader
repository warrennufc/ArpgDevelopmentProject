shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// The mark that keeps the red attack circle off bodies (BodyMark).
stencil_mode write, 1;
// Emberfall eye shading (art, 2026-12-21). The eyes are small spheres in the sockets with the
// iris painted round the forward pole (docs/art/blender/build_body_mh.py, eye_texture). Lit as
// imported they read as flat blue slits close up (QA on #61): the whites go grey-blue under the
// cool ambient, the iris turns saturated navy, nothing marks where the lid meets the eye and the
// wet highlight only shows when the key light happens to line up. This shader adds:
//  - a soft shadow cast by the upper lid and a fainter one along the lower lid (painted on,
//    from the position on the sphere, so the eye sits in the socket instead of on the face),
//  - a greyer, slightly lighter iris and warm off-white whites (no blue cast),
//  - a painted catchlight fixed in view space, so the eye always reads wet and alive.
// UVs: V = 0 at the forward pole of the eye (iris centre), U around the pole. Original work.
// PLACEHOLDER (#118): the narrow, faceted lid opening itself is mesh work (see the issue).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
// angular radius of the iris in V (matches r_iris in eye_texture)
uniform float iris_radius = 0.17;
uniform float iris_saturation = 0.6; // below 1: grey-blue, not navy
uniform float iris_lift = 1.15;
uniform vec3 sclera_tint : source_color = vec3(1.0, 0.97, 0.94);
// U where the sphere's surface points up (measured from the castaway glb: top vertex has U = 0.75)
uniform float up_u = 0.75;
// The eye spheres sit high in the sockets: the lid opening spans about h = -0.5 .. 0.05, so with
// the iris on the forward pole the upper lid cut the iris and it read as a slit. The iris is drawn
// turned down by this angle so it sits in the opening, under the lid, like a resting gaze.
uniform float gaze = 0.2;
// upper lid: height on the eye (-1 bottom .. 1 top) where the lid shadow starts, and its spread;
// the lower lid shadow sits along the bottom edge of the opening
uniform float lid_top = -0.14;
uniform float lid_soft = 0.16;
uniform float lid_dark = 0.55;
uniform float lid_low = -0.36;
uniform float lid_low_soft = 0.14;
uniform float lid_low_dark = 0.25;
// neutral fill so the whites don't take the sky colour of the ambient light
uniform float fill_strength = 0.3;
// painted catchlight: direction in view space, size (cosine) and strength
uniform vec3 catch_dir = vec3(-0.22, -0.05, 0.97);
uniform float catch_size = 0.988;
uniform float catch_soft = 0.008;
uniform vec3 catch_color : source_color = vec3(0.88, 0.92, 1.0);
uniform float catch_strength = 0.8;
uniform float roughness = 0.12;

#include "res://assets/shaders/hero_light.gdshaderinc"

// texture coordinates of the point on the eye seen when the gaze is turned down by `gaze` radians
vec2 gaze_uv(vec2 uv) {
	float th = PI * uv.y;
	float ph = TAU * (uv.x - up_u);
	vec3 p = vec3(sin(th) * sin(ph), sin(th) * cos(ph), cos(th)); // side, up, forward
	vec3 q = vec3(p.x, p.y * cos(gaze) + p.z * sin(gaze), p.z * cos(gaze) - p.y * sin(gaze));
	return vec2(fract(up_u + atan(q.x, q.y) / TAU), acos(clamp(q.z, -1.0, 1.0)) / PI);
}

void fragment() {
	vec2 uv = gaze_uv(UV);
	vec3 c = textureGrad(albedo_tex, uv, dFdx(UV), dFdy(UV)).rgb * albedo_color.rgb;
	float iris = 1.0 - smoothstep(iris_radius - 0.01, iris_radius + 0.012, uv.y);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 ic = clamp(mix(vec3(l), c, iris_saturation) * iris_lift, 0.0, 1.0);
	c = mix(c * sclera_tint, ic, iris);
	// height of this point on the eye, -1 (bottom) .. 1 (top); geometry, not gaze
	float h = sin(PI * UV.y) * cos(TAU * (UV.x - up_u));
	float shade = 1.0 - lid_dark * smoothstep(lid_top, lid_top + lid_soft, h);
	shade *= 1.0 - lid_low_dark * smoothstep(lid_low, lid_low - lid_low_soft, h);
	ALBEDO = c * shade;
	ROUGHNESS = roughness;
	SPECULAR = 0.5;
	float catchlight = smoothstep(catch_size, catch_size + catch_soft, dot(NORMAL, normalize(catch_dir)));
	// the lid shadow also hides the catchlight under the lid
	EMISSION = ALBEDO * fill_strength + catch_color * catchlight * catch_strength * shade;
	// lit with the face, but no edge light: a pale ring round a wet eye would read as a glow
	EMISSION += ALBEDO * hero_key_color * hero_key * hero_light * 0.6;
}
