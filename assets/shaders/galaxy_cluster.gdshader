shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY, UNIVERSE tier: one galaxy of a cluster (universe_node's Galaxies MultiMesh, laid out by
// galaxy_cluster.gd): a small disc tilted in 3D at its own height, so from the board camera a cluster is
// a swarm of inclined discs at different depths, not a decal. The GALAXY board's look (galaxy_spiral)
// shrunk down: logarithmic arms round a bright core, or a smooth elliptical.
// Per instance (INSTANCE_CUSTOM): r = seed, g = 1 spiral / 0 elliptical, b = brightness.
// Whose it is comes from Planet.show_state (`owner`, `progress`): GREY pale grey-white; OURS cabbage
// green (the one saturated colour); UNAFFILIATED pale rust-grey (#8C7F76). `progress` sweeps the green
// round the cluster's vertical axis in world space, like survey_state.

instance uniform int owner = 0;
instance uniform float progress = 0.0;
uniform vec3 core_ink : source_color = vec3(0.88, 0.9, 0.89);
uniform vec3 arm_ink : source_color = vec3(0.66, 0.7, 0.7);
uniform vec3 ours : source_color = vec3(0.48, 0.75, 0.26);
uniform vec3 ours_core : source_color = vec3(0.72, 0.9, 0.5);
uniform vec3 theirs : source_color = vec3(0.549, 0.498, 0.463);

varying vec4 custom;
varying vec3 around;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	custom = INSTANCE_CUSTOM;
	// Where this fragment sits round the cluster's centre (the MultiMesh node), in world space.
	around = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
}

void fragment() {
	float seed = custom.r;
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float core = exp(-r * r * 22.0);
	float light;
	if (custom.g > 0.5) {
		float a = atan(p.y, p.x);
		float arms = seed > 0.55 ? 3.0 : 2.0;
		float wind = mix(2.2, 3.2, fract(seed * 7.3));
		float phase = arms * (a + wind * log(max(r, 0.03))) + seed * 40.0;
		float arm = pow(0.5 + 0.5 * cos(phase + 0.6 * noise(p * 4.0 + seed * 9.0)), 2.5);
		float grain = 0.6 + 0.4 * noise(p * 14.0 + seed * 31.0);
		float fade = smoothstep(1.0, 0.3, r) * smoothstep(0.05, 0.2, r);
		light = arm * grain * fade * 0.85 + core + exp(-r * r * 5.0) * 0.18;
	} else {
		light = exp(-r * r * 5.5) * 0.8 + core * 0.5;
	}
	light *= custom.b;
	bool green = owner == 1 || step(atan(around.x, -around.z) / TAU + 0.5, progress) > 0.5;
	vec3 body = mix(arm_ink, core_ink, clamp(core * 1.5, 0.0, 1.0));
	if (green) {
		body = mix(ours, ours_core, clamp(core * 1.5, 0.0, 1.0));
	} else if (owner == 2) {
		body = mix(theirs, core_ink * 0.9, clamp(core, 0.0, 1.0));
	}
	ALBEDO = body;
	ALPHA = clamp(light, 0.0, 1.0);
}
