// Where rain stands on Act 3's paving (World & Levels). The ground (town_ground
// .gdshaderinc) and the mirror laid over it (town_mirror.gdshader) both ask here, so a
// puddle and what shows in it have one shape. Needs coast_common.gdshaderinc. `wear` is
// the ground's UV2.y, `baked` the wetness in COLOR.a. Original work.

// How worn a way is at a spot, 0 to 1, with its bitten edge.
float way_worn(float wear, vec2 p, float big, float bite, float small, float way_dry) {
	// Here and there the green has crept back in over it.
	float crept = 0.8 * smoothstep(0.66, 0.78, noise(p * 0.33 + 71.0) * 0.8 + bite * 0.2) * way_dry;
	crept *= 1.0 - smoothstep(1.0, 1.12, -wear);  // never where the layout asks for paler
	return smoothstep(0.3, 0.52, -wear - crept + (big - 0.5) * 0.35 + (bite - 0.5) * 0.5 + (small - 0.5) * 0.3);
}

// How much paler than plain chippings the layout asks for.
float way_limed(float wear) {
	return 1.0 + max(-wear - 1.0, 0.0);
}

float hollow_at(vec2 p, float small, float shed, float limed) {
	return fbm(p * 0.17 + 51.0) - (0.09 + 0.4 * (limed - 1.0)) * shed + (small - 0.5) * 0.08;
}

// The generator lays water where it will have a lamp to show: wetness over 0.62. The
// street's own dips and humps break it into several pools with ragged shores.
float gathered(float baked, vec2 p) {
	float dips = noise(p * 0.95 + 19.0) * 0.65 + noise(p * 2.3 + 3.0) * 0.35;
	return smoothstep(0.625, 0.69, baked) * (0.02 + 0.46 * smoothstep(0.22, 0.72, dips));
}

float standing(float hollow, float level, float baked, float up) {
	float puddle = smoothstep(level, level + 0.03, hollow) * smoothstep(0.35, 0.6, baked);
	// Water lies level: none on the ditch's banks.
	return puddle * (1.0 - smoothstep(0.7, 0.85, baked)) * smoothstep(0.93, 0.97, up);
}
