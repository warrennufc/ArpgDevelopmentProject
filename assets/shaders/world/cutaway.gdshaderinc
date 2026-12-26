// Emberfall camera-side cutaway (World & Levels). Trees, bushes and limbs
// between the game camera and the hero dither away so the fight view stays
// readable. The hero is the camera's look-at point, focus_distance along the
// view (isometric_camera.gd distance; the level generator copies it in and a
// test keeps the two equal). The cut is an ellipse in screen-plane metres
// around the hero, only for surfaces nearer the camera than the hero; shadow
// passes keep the whole tree, so its dapple still falls on the floor.
// Measured by tools/world/levels/foliage_cover.gd. Original work.

uniform float focus_distance = 40.0;
uniform vec2 cutaway_radius = vec2(15.0, 10.5);
uniform float cutaway_soft = 3.0;
uniform float cutaway_strength : hint_range(0.0, 1.0) = 0.9;

float cutaway_bayer4(vec2 frag) {
	ivec2 p = ivec2(mod(frag, 4.0));
	int i = p.x + p.y * 4;
	const float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

// 0 = keep, 1 = fully cut. weight lets a caller keep part of a mesh (a trunk's
// foot) solid.
float cutaway_shaped(vec3 world, vec3 cam_pos, vec3 _cam_dir, mat4 inv_view, vec2 radius) {
	// Taken from the view matrix: CAMERA_DIRECTION_WORLD points back at the viewer in
	// Forward+, which cut everything round the hero, behind as well as in front.
	vec3 cam_dir = -normalize(inv_view[2].xyz);
	vec3 d = world - (cam_pos + cam_dir * focus_distance);
	vec2 s = vec2(dot(d, inv_view[0].xyz), dot(d, inv_view[1].xyz));
	float e = length(s / radius);
	float inside = 1.0 - smoothstep(1.0, 1.0 + cutaway_soft / radius.y, e);
	float near_cam = 1.0 - smoothstep(-2.5, -0.5, dot(d, cam_dir));
	return inside * near_cam * cutaway_strength;
}

float cutaway_amount(vec3 world, vec3 cam_pos, vec3 cam_dir, mat4 inv_view) {
	return cutaway_shaped(world, cam_pos, cam_dir, inv_view, cutaway_radius);
}
