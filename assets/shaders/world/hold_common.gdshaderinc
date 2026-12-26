// Shared noise and masonry for Dunkeel, the Act 2 hold (World & Levels).
// Original work.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.28 + noise(p * 4.3 + 9.1) * 0.17;
}

float box_edge(vec2 p, vec2 h, float r) {
	vec2 q = abs(p) - h + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Stone laid in wandering courses, stones of uneven length, some split in two.
// x: metres in from the joint, y: stone id (0 to 1), zw: place on its face.
vec4 masonry(vec2 p, float course, float wide) {
	p.y += (noise(p * vec2(0.6, 0.35)) - 0.5) * course * 0.8;
	p += (vec2(noise(p * 6.0), noise(p * 6.0 + 31.0)) - 0.5) * course * 0.3;
	float row = floor(p.y / course);
	float w = wide * (0.7 + 0.7 * hash(vec2(row, 4.1)));
	float x = p.x / w + hash(vec2(row, 1.7)) * 9.0;
	float col = floor(x);
	float j0 = col + (hash(vec2(col, row)) - 0.5) * 0.5;
	float j1 = col + 1.0 + (hash(vec2(col + 1.0, row)) - 0.5) * 0.5;
	if (x < j0) {
		j1 = j0;
		col -= 1.0;
		j0 = col + (hash(vec2(col, row)) - 0.5) * 0.5;
	} else if (x > j1) {
		j0 = j1;
		col += 1.0;
		j1 = col + 1.0 + (hash(vec2(col + 1.0, row)) - 0.5) * 0.5;
	}
	vec2 lo = vec2(j0 * w, row * course);
	vec2 hi = vec2(j1 * w, (row + 1.0) * course);
	vec2 at = vec2(x * w, p.y);
	float id = hash(vec2(col * 1.7, row + 5.0));
	if (id > 0.68) {
		float y = mix(lo.y, hi.y, 0.38 + 0.24 * hash(vec2(col + 3.0, row * 2.3)));
		if (at.y < y) {
			hi.y = y;
		} else {
			lo.y = y;
			id = fract(id * 7.3);
		}
	}
	vec2 half_size = (hi - lo) * 0.5;
	vec2 c = at - (lo + hi) * 0.5;
	return vec4(-box_edge(c, half_size, course * 0.33), id, c / max(half_size, vec2(0.01)));
}
