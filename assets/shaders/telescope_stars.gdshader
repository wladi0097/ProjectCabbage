shader_type sky;
// The universe view's sky: near-black with a cold grain of stars, a few brighter. No nebulae.

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void sky() {
	vec3 col = vec3(0.012, 0.016, 0.018);
	vec3 cell = floor(EYEDIR * 260.0);
	float h = hash(cell);
	col += vec3(0.3, 0.33, 0.34) * step(0.9975, h) * hash(cell + 7.3);
	vec3 big = floor(EYEDIR * 70.0);
	col += vec3(0.5, 0.53, 0.53) * step(0.999, hash(big));
	COLOR = col;
}
