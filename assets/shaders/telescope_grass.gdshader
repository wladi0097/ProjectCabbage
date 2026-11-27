shader_type spatial;
render_mode cull_disabled;
// The launch site's grass clumps: grey-sage (the cabbage stays the only green that counts), darker at
// the root, tinted by a slow patchwork across the field, the blades bowing in gusts that roll over it.
// Normals lean to the sky so a clump shades as one soft tuft, not a fan of facets.

uniform vec3 root : source_color = vec3(0.17, 0.2, 0.17);
uniform vec3 tip : source_color = vec3(0.4, 0.44, 0.37);
uniform vec3 dry : source_color = vec3(0.47, 0.47, 0.4);
uniform float sway = 0.16;

varying float up;
varying float patch;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	up = clamp(VERTEX.y / 0.45, 0.0, 1.0);
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	patch = vnoise(w.xz * 0.12) * 0.7 + hash(w.xz) * 0.3;
	float gust = sin(w.x * 0.25 + w.z * 0.12 + TIME * 1.4) * 0.5 + 0.5;
	gust = gust * gust + sin(w.x * 1.1 + w.z * 0.7 + TIME * 3.3) * 0.12;
	float bend = gust * sway * up * up;
	VERTEX.x += bend;
	VERTEX.z += bend * 0.35;
	VERTEX.y -= bend * 0.35 * up;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}

void fragment() {
	vec3 top = mix(tip, dry, smoothstep(0.55, 0.9, patch));
	ALBEDO = mix(root, top, smoothstep(0.0, 1.0, up) * (0.75 + patch * 0.35));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.15) * up;
}
