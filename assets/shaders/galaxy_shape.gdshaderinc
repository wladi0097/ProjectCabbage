// THE SURVEY's galaxies (galaxy_spiral: a GALAXY body; galaxy_cluster: one galaxy of a UNIVERSE cluster).
// `galaxy_shape` draws morphology `kind` (GALAXY_KINDS of them, the last is the boss's) on the unit disc `p`:
//   0 grand design  1 barred  2 flocculent  3 elliptical with shells  4 ring  5 edge-on with a dust lane
//   6 irregular  7 whirlpool with a companion  8 tight many-armed  9 sombrero  10 barred ring  11 tidal tail  12 boss
// `seed` (0..1) turns, tilts and winds it, so two of a kind still differ. `px` is one screen pixel in units of
// p: every octave of detail finer than a pixel fades out, so a small galaxy never shimmers and a close one is
// sharp. Everything fades to nothing before the unit circle.

const int GALAXY_BOSS = 12;
const mat2 GALAXY_TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

float galaxy_hash(vec2 p) {
	// Whole numbers: a float hash rounds differently in each inlined copy and tears the noise at cell edges.
	uint n = uint(int(floor(p.x))) * 1597334677u ^ uint(int(floor(p.y))) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n ^= n >> 13u;
	return float(n & 0xffffffu) / 16777215.0;
}

float galaxy_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(galaxy_hash(i), galaxy_hash(i + vec2(1.0, 0.0)), u.x),
			mix(galaxy_hash(i + vec2(0.0, 1.0)), galaxy_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Cloudy noise about 0 (-0.5..0.5), its octaves turned against each other so no grid shows; an octave comes in
// only once its cells are a few pixels wide, `octaves` at most.
float galaxy_cloud(vec2 p, float px, int octaves) {
	float sum = 0.0;
	float gain = 0.5;
	for (int i = 0; i < octaves; i++) {
		float seen = 1.0 - smoothstep(0.2, 0.5, px);
		if (seen <= 0.0) {
			break;
		}
		sum += gain * seen * (galaxy_noise(p) - 0.5);
		p = GALAXY_TURN * p * 2.03 + 17.3;
		px *= 2.03;
		gain *= 0.6;
	}
	return sum;
}

// Single round stars, one in some of the cells of a grid `freq` to a unit: there only once a cell is wide
// enough on screen to hold one, and never more than a couple of pixels big however close the camera is.
float galaxy_stars(vec2 p, float freq, float px, float share) {
	float seen = 1.0 - smoothstep(0.05, 0.14, px * freq);
	if (seen <= 0.0) {
		return 0.0;
	}
	vec2 cell = floor(p * freq);
	float h = galaxy_hash(cell + 291.0);
	vec2 at = vec2(galaxy_hash(cell + 1067.0), galaxy_hash(cell + 2619.0)) * 0.6 + 0.2;
	float d = length(fract(p * freq) - at);
	float size = min(0.12, 1.25 * px * freq) * mix(0.45, 1.0, galaxy_hash(cell + 3977.0));
	return seen * step(1.0 - share, h) * (1.0 - smoothstep(size * 0.3, size + 0.7 * px * freq, d));
}

// x: light (0 up, about 1 in the arms), y: how much of it is the core (0..1).
vec2 galaxy_shape(vec2 p, int kind, float seed, float px, float time) {
	const float FACE[13] = {0.86, 0.8, 0.9, 0.68, 0.88, 1.0, 1.0, 0.9, 0.42, 0.3, 0.72, 0.84, 0.74};
	const float ARMS[13] = {2.0, 2.0, 5.0, 0.0, 0.0, 0.0, 0.0, 2.0, 4.0, 0.0, 2.0, 1.0, 3.0};
	const float PITCH[13] = {0.36, 0.42, 0.5, 1.0, 1.0, 1.0, 1.0, 0.55, 0.3, 1.0, 0.34, 0.5, 0.3};
	const float SHARP[13] = {3.2, 3.5, 1.6, 1.0, 1.0, 1.0, 1.0, 3.4, 3.0, 1.0, 3.5, 2.6, 4.0};
	const float RAGGED[13] = {1.6, 1.5, 5.5, 0.0, 0.0, 0.0, 0.0, 1.8, 1.4, 0.0, 1.2, 2.2, 1.3};
	const float CORE[13] = {0.13, 0.1, 0.08, 0.2, 0.13, 0.12, 0.08, 0.12, 0.14, 0.2, 0.1, 0.12, 0.15};
	float lean = fract(seed * 7.13) * TAU;
	vec2 s = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * p;
	if (fract(seed * 13.7) > 0.5) {
		s.x = -s.x;
	}
	float face = clamp(FACE[kind] + (fract(seed * 5.3) - 0.5) * 0.14, 0.16, 1.0);
	vec2 q = vec2(s.x, s.y / face);
	float turn = time * 0.035;
	q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
	vec2 far = q * 1.0 + seed * 47.0;
	float dpx = px / face;
	float haze = galaxy_cloud(far * 2.6, dpx * 2.6, 5);
	float dust = galaxy_cloud(far * 7.0 + 5.0, dpx * 7.0, 6);
	float r = length(q);
	float edge = 1.0 - smoothstep(0.6, 0.97, r + haze * 0.3);
	float rc = CORE[kind] * mix(0.85, 1.2, fract(seed * 3.9));
	float round_r = length(vec2(s.x, s.y / mix(face, 1.0, 0.6)));  // A bulge is rounder than its disc.
	float core = exp(-round_r * round_r / (rc * rc)) + 0.4 * exp(-round_r / rc * 1.1);
	float light = 0.0;
	if (kind == 3) {  // Elliptical: smooth, with a few faint shells.
		core = 0.8 * exp(-r * 13.0);
		light = 1.0 * exp(-r * 4.2) + 0.05 * smoothstep(-0.6, 1.0, sin(r * 17.0 + haze * 5.0 + seed * 9.0)) * exp(-r * 1.6);
		light *= 1.0 + 0.35 * dust;
	} else if (kind == 4) {  // Ring: a lone core in a wide, clumped ring.
		float band = (r - 0.66 - haze * 0.07) / 0.1;
		light = exp(-band * band) * (0.75 + 1.5 * dust) + 0.1 * exp(-r * 2.0);
		light += 0.3 * exp(-pow((r - 0.8) / 0.12, 2.0));
	} else if (kind == 5) {  // Edge-on: a thin warped disc, its bulge split by a dark dust lane.
		float z = s.y - 0.09 * s.x * s.x * s.x;
		float long = abs(s.x);
		float grain = galaxy_cloud(vec2(s.x * 9.0, z * 30.0) + seed * 31.0, px * 20.0, 5);
		light = 1.25 * exp(-long * 2.1) * exp(-pow(abs(z) / (0.05 + 0.04 * exp(-long * 4.0)), 1.3)) * (1.0 + 0.9 * grain);
		core = exp(-length(vec2(s.x, z * 1.35)) / rc * 1.3) * 1.3;
		float lane = exp(-pow((z - 0.012 + 0.03 * grain) / 0.022, 2.0)) * (1.0 - smoothstep(0.35, 0.8, long));
		light *= 1.0 - 0.9 * lane;
		core *= 1.0 - 0.85 * lane;
		edge = 1.0 - smoothstep(0.65, 0.98, long);
	} else if (kind == 6) {  // Irregular: a few off-centre clouds of young stars, no order at all.
		vec2 bend = q + vec2(haze, dust) * 0.35;
		float a1 = exp(-dot(bend - vec2(0.2, 0.05), bend - vec2(0.2, 0.05)) * 9.0);
		float a2 = exp(-dot(bend + vec2(0.25, 0.18), bend + vec2(0.25, 0.18)) * 14.0);
		float a3 = exp(-dot(bend - vec2(-0.1, 0.42), bend - vec2(-0.1, 0.42)) * 22.0);
		light = (a1 * 0.75 + a2 * 0.8 + a3 * 0.7) * clamp(0.75 + 2.4 * dust, 0.0, 2.0);
		core = 0.55 * exp(-dot(bend - vec2(0.16, 0.0), bend - vec2(0.16, 0.0)) * 90.0);
	} else if (kind == 9) {  // Sombrero: a great bulge behind the near rim of a dark dust ring.
		float band = (r - 0.7) / 0.17;
		light = 0.5 * exp(-band * band) * (0.8 + 1.6 * dust) + 0.3 * exp(-r * 2.4);
		float halo = length(vec2(s.x, s.y * 1.3));
		core = 0.95 * exp(-halo * halo / 0.03) + 0.55 * exp(-halo * 5.0);
		float lane = exp(-pow((r - 0.72 + haze * 0.05 + dust * 0.05) / 0.09, 2.0)) * smoothstep(-0.02, 0.06, s.y);
		light *= 1.0 - 0.9 * lane;
		core *= 1.0 - 0.9 * lane;
		edge = 1.0 - smoothstep(0.72, 0.98, r + dust * 0.1);
	} else {  // Discs with arms.
		float arms = ARMS[kind];
		float pitch = PITCH[kind] * mix(0.85, 1.2, fract(seed * 11.3));
		float phase = arms * (atan(q.y, q.x) - log(max(r, 0.015)) / pitch) + RAGGED[kind] * (haze + 0.5 * dust);
		float crest = pow(0.5 + 0.5 * cos(phase), SHARP[kind]);
		float spur = pow(0.5 + 0.5 * cos(phase * 2.0 + 1.3), 5.0) * 0.22;
		float lane = pow(0.5 + 0.5 * cos(phase + 1.15), 7.0);
		float start = kind == 1 ? 0.42 : kind == 10 ? 0.3 : 0.1;
		float born = smoothstep(start * 0.6, start * 1.5, r);
		float disc = exp(-r * 1.75);
		light = disc * (0.16 + born * (crest * (1.45 + 1.9 * dust) + spur));
		light *= 1.0 - born * lane * clamp(0.55 + 1.2 * dust, 0.0, 0.9);
		// Knots of young stars on the crests.
		light += born * disc * crest * smoothstep(0.66, 1.0, galaxy_noise(far * 23.0) + dust * 0.7) * 0.4 * (1.0 - smoothstep(0.15, 0.45, dpx * 23.0));
		if (kind == 1 || kind == 10) {
			float bar = exp(-pow(q.x / 0.42, 4.0) - pow(q.y / 0.075, 2.0));
			light += bar * (0.75 + 0.8 * dust);
		}
		if (kind == 10) {
			light = light * 0.55 + exp(-pow((r - 0.44 - haze * 0.04) / 0.055, 2.0)) * (0.7 + 1.2 * dust);
		}
		if (kind == 7) {  // The companion it is pulling apart, at the end of one arm.
			vec2 mate = s - vec2(0.6, 0.48);
			core += 0.75 * exp(-dot(mate, mate) * 130.0);
			light += 0.45 * exp(-dot(mate, mate) * 32.0);
			edge = max(edge, exp(-dot(mate, mate) * 20.0));
		}
		if (kind == 11) {  // One arm flung out into a tail.
			light *= mix(1.0, 0.25, smoothstep(0.2, 0.75, r) * smoothstep(-0.2, 0.7, -q.x));
		}
		if (kind == GALAXY_BOSS) {  // The core of everything: a blazing nucleus, its ring and two cold jets.
			light = light * 1.15 + 0.9 * exp(-pow((r - 0.25) / 0.03, 2.0)) * (0.8 + dust);
			core = core * 1.4 + 0.25 * exp(-round_r * 5.0);
			float beam = abs(s.y);
			core += 0.9 * exp(-pow(s.x / (0.014 + 0.06 * beam), 2.0)) * exp(-beam * 1.8) * smoothstep(0.04, 0.2, beam) * (1.0 - smoothstep(0.25, 0.95, beam)) * (0.9 + dust);
		}
	}
	// Close up the arms break into single stars.
	float grain = galaxy_stars(far, 34.0, dpx, 0.5) + galaxy_stars(far + 9.0, 61.0, dpx, 0.5) * 0.8 + galaxy_stars(far + 4.0, 113.0, dpx, 0.5) * 0.6;
	light += grain * clamp(light * 1.5 + 0.04, 0.0, 0.7);
	edge *= 1.0 - smoothstep(0.92, 1.0, length(p));
	light = max(light, 0.0) * edge;
	core *= mix(edge, 1.0 - smoothstep(0.75, 1.0, length(p)), float(kind == 9 || kind == GALAXY_BOSS));
	return vec2(light + core, clamp(core / max(light + core, 0.001), 0.0, 1.0));
}
