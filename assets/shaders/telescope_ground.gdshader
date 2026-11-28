shader_type spatial;
// The launch site's turf: a grey-sage field in a slow patchwork of darker and drier ground (world
// space, so the clumps on it share the same patches), worn bare in a ring round the pad. The field
// plane rolls in low swells, the same surface as LaunchSite.ground_height (keep the two in step):
// flat at `flats` (x, z, radius; set by LaunchSite) and behind flat_z, normals from the slope.

uniform vec3 turf_dark : source_color = vec3(0.19, 0.22, 0.19);
uniform vec3 turf : source_color = vec3(0.3, 0.33, 0.28);
uniform vec3 turf_dry : source_color = vec3(0.38, 0.39, 0.33);
uniform vec3 worn : source_color = vec3(0.3, 0.3, 0.28);
uniform vec3 pad = vec3(0.0);
uniform float worn_radius = 4.5;
uniform float swell = 0.32;
uniform float flat_z = -7.5;
uniform vec3 flats[6];

varying vec3 world;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Value noise. The grass shader samples the same at 0.12 for its patches, so leave it as is.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Smoother: quintic value noise, three octaves turned against each other so no grid shows.
float fbm(vec2 p) {
	const mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float sum = 0.0;
	float amp = 0.5;
	for (int k = 0; k < 3; k++) {
		vec2 i = floor(p);
		vec2 f = fract(p);
		f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
		sum += amp * mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
				mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
		p = turn * p * 2.03 + 17.0;
		amp *= 0.5;
	}
	return sum / 0.875;
}

float height(vec2 w) {
	float h = sin(0.19 * w.x + 0.11 * w.y) * 0.5 + sin(-0.13 * w.x + 0.27 * w.y + 1.7) * 0.3
			+ sin(0.47 * w.x + 0.31 * w.y + 0.6) * 0.14 + sin(-0.83 * w.x + 0.71 * w.y + 2.1) * 0.06;
	float keep = smoothstep(flat_z - 3.0, flat_z, w.y);
	for (int k = 0; k < 6; k++) {
		keep *= smoothstep(flats[k].z, flats[k].z + 2.5, length(w - flats[k].xy));
	}
	return h * swell * keep;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = height(world.xz);
	float e = 0.25;
	float hx = height(world.xz + vec2(e, 0.0)) - height(world.xz - vec2(e, 0.0));
	float hz = height(world.xz + vec2(0.0, e)) - height(world.xz - vec2(0.0, e));
	VERTEX.y += h;
	world.y += h;
	NORMAL = normalize(vec3(-hx, 2.0 * e, -hz));
}

void fragment() {
	vec2 w = world.xz;
	float big = vnoise(w * 0.12);
	float mid = fbm(w * 0.5 + 3.0);
	float fine = fbm(w * 2.2);
	vec3 col = mix(turf_dark, turf, smoothstep(0.2, 0.7, big * 0.7 + mid * 0.3));
	col = mix(col, turf_dry, smoothstep(0.62, 0.85, big) * 0.8);
	col *= 0.88 + fine * 0.2;
	float r = length(w - pad.xz);
	float bare = 1.0 - smoothstep(worn_radius * 0.6, worn_radius, r + (mid - 0.5) * 1.5);
	col = mix(col, worn * (0.92 + fine * 0.16), bare * 0.8);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
}
