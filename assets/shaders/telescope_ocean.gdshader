shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// The sea off the launch site: slate swells rolling in, darker in the troughs, catching the haze at a
// low angle, broken whitecaps, and foam where it meets rock (read from the depth buffer).

uniform vec3 deep : source_color = vec3(0.06, 0.08, 0.08);
uniform vec3 shallow : source_color = vec3(0.18, 0.22, 0.23);
uniform vec3 sky_tint : source_color = vec3(0.42, 0.46, 0.44);
uniform vec3 foam : source_color = vec3(0.78, 0.8, 0.78);
uniform float foam_reach = 2.2;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

varying vec3 world;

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

// Long swells rolling in toward the shore (+z), plus a cross chop.
float swell(vec2 w, float t) {
	return sin(w.y * 0.09 + w.x * 0.015 + t * 0.6) * 0.55
		+ sin(w.y * 0.16 - w.x * 0.05 + t * 0.95) * 0.3
		+ sin(w.x * 0.21 + w.y * 0.12 + t * 1.4) * 0.12
		+ sin((w.x - w.y) * 0.45 + t * 2.1) * 0.05;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += swell(world.xz, TIME);
}

void fragment() {
	float t = TIME;
	vec2 w = world.xz;
	float e = 0.6;
	float h = swell(w, t);
	vec3 n = normalize(vec3(swell(w - vec2(e, 0.0), t) - swell(w + vec2(e, 0.0), t), 2.0 * e,
			swell(w - vec2(0.0, e), t) - swell(w + vec2(0.0, e), t)));
	// fine ripples, fading with distance so the far sea goes calm and glassy
	float dist = length(world - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(40.0, 260.0, dist);
	vec2 rp = w * 0.9 + vec2(t * 0.4, t * 0.7);
	n.xz += (vec2(vnoise(rp), vnoise(rp + 17.0)) - 0.5) * 0.35 * near;
	n = normalize(n);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	vec3 col = mix(deep, shallow, smoothstep(-0.6, 0.8, h));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, sky_tint, fres * 0.45);

	// whitecaps on the crests, broken by noise
	float cap = smoothstep(0.62, 0.85, h + (vnoise(w * 0.35 + t * 0.2) - 0.5) * 0.5) * near;
	// shore foam: how far the rock behind is below the water surface
	float scene = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float rock_depth = -p.z / p.w;
	float gap = rock_depth + VERTEX.z;
	float band = 1.0 - smoothstep(0.0, foam_reach, gap);
	float lace = vnoise(w * 0.8 + vec2(0.0, t * 0.5));
	float shore = band * smoothstep(0.25, 0.7, lace + band * 0.6);
	float f = max(cap * 0.7, shore);
	ALBEDO = mix(col, foam, f);
	ROUGHNESS = mix(0.22, 0.9, f);
	SPECULAR = 0.3;
	ALPHA = 1.0;
}
