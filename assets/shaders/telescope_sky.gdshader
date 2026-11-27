shader_type sky;
// The launch site's sky: a low overcast of layered grey-sage cloud banks drifting off the sea, a
// pale sun smothered behind them, and a haze band at the horizon that matches the fog exactly, so
// the sea dissolves into it with no line.

uniform vec3 zenith : source_color = vec3(0.31, 0.35, 0.34);
uniform vec3 haze : source_color = vec3(0.58, 0.61, 0.59);
uniform vec3 cloud_lit : source_color = vec3(0.64, 0.67, 0.65);
uniform vec3 cloud_dark : source_color = vec3(0.29, 0.33, 0.32);
uniform vec3 sun_glow : source_color = vec3(0.86, 0.86, 0.8);
uniform float drift = 0.006;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 col = mix(haze, zenith, pow(smoothstep(0.0, 0.6, up), 0.8));
	// sun: low behind the clouds, a wide soft bloom and a faint disc
	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-0.35, 0.25, -0.9));
	float s = max(dot(d, sun_dir), 0.0);
	float bloom = pow(s, 14.0) * 0.35 + pow(s, 90.0) * 0.35;
	if (!AT_CUBEMAP_PASS && d.y > -0.02) {
		// clouds on a flat ceiling: banks stretched along the horizon, two layers drifting
		vec2 uv = d.xz / (up + 0.06);
		uv.x *= 0.6;
		vec2 wind = vec2(TIME * drift, TIME * drift * 0.3);
		float low = fbm(uv * 0.55 + wind * 1.6);
		float high = fbm(uv * 1.3 - wind + vec2(4.0, 1.0));
		float bank = smoothstep(0.42, 0.62, low);
		float wisp = smoothstep(0.45, 0.8, high) * 0.5;
		float cover = clamp(bank + wisp * (1.0 - bank), 0.0, 1.0);
		// underside shading: thick parts darker, edges lit, a pale rim near the sun
		float thick = smoothstep(0.5, 0.75, low + high * 0.15);
		vec3 cl = mix(cloud_lit, cloud_dark, thick * 0.85);
		cl += sun_glow * pow(s, 6.0) * (1.0 - thick) * 0.35;
		// clouds thin out into the haze at the horizon
		float fade = smoothstep(0.0, 0.16, up);
		col = mix(col, cl, cover * fade * 0.92);
		bloom *= 1.0 - cover * 0.75;
	}
	col += sun_glow * bloom;
	// below the horizon: the haze (the sea plane covers it anyway)
	col = mix(col, haze, smoothstep(0.0, -0.05, d.y));
	COLOR = col;
}
