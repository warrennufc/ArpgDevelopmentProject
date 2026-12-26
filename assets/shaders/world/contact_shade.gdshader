shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// Emberfall contact shade (World & Levels): a soft navy pool of occlusion where
// a prop meets the ground. Screen-space AO all but vanishes at the game's
// orthographic camera, 40 m off, so placed props get this instead: flat quads
// in one MultiMesh per chunk. Original work.

uniform vec3 shade : source_color = vec3(0.045, 0.06, 0.1);
uniform float strength = 0.5;
// Metres nearer the camera, so 1 m terrain facets do not bite into the disc.
uniform float push = 0.16;

void vertex() {
	VERTEX += INV_VIEW_MATRIX[2].xyz * push;
}

void fragment() {
	float r = clamp(length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = shade;
	ALPHA = strength * smoothstep(1.0, 0.25, r);
}
