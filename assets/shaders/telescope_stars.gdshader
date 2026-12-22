shader_type sky;
// The universe view's sky: near-black with a cold grain of small round stars, a few brighter. No nebulae.
// Universe sets density (how many fine stars) and brightness per tier: thicker and fainter as the view
// backs out.

uniform float density = 1.0;
uniform float brightness = 1.0;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// One soft round star in some of the cells of a grid of `cells` over the sphere, `size` its radius (radians).
float star(vec3 dir, float cells, float share, float size, float px) {
	vec3 cell = floor(dir * cells);
	if (hash(cell) < 1.0 - share) {
		return 0.0;
	}
	vec3 at = normalize(cell + 0.25 + 0.5 * vec3(hash(cell + 5.1), hash(cell + 9.7), hash(cell + 2.3)));
	// A star reaching over this cell's edge would be cut off there: left out.
	vec3 off = abs(at * cells - cell - 0.5);
	if (max(off.x, max(off.y, off.z)) > 0.5 - (size + px) * cells) {
		return 0.0;
	}
	size *= mix(0.6, 1.25, hash(cell + 7.3));
	return (1.0 - smoothstep(size * 0.35, size + px, distance(dir, at))) * mix(0.35, 1.0, hash(cell + 13.9));
}

void sky() {
	float px = length(fwidth(EYEDIR)) * 0.6;
	vec3 col = vec3(0.012, 0.016, 0.018);
	col += vec3(0.42, 0.46, 0.47) * brightness * star(EYEDIR, 260.0, 0.1 * density, 0.0009, px);
	col += vec3(0.62, 0.66, 0.66) * brightness * star(EYEDIR, 70.0, 0.022, 0.0014, px);
	COLOR = col;
}
