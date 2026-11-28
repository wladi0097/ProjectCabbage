shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY, GALAXY tier: a small spiral galaxy on a flat quad lying in the board plane (galaxy_node).
// The look comes from the node itself: its board position seeds the arm count (2 or 3), winding and
// phase, so the 16 nodes differ with no per-node setup; the globe's spin turns it slowly.
// Body (state_layer off): a cold grey core glow and faint logarithmic arms with dusty grain.
// State (state_layer on, Planet's State shell, `owner`/`progress` from Planet.show_state): OURS, cabbage
// green crawling out along the arms like leaf veins; UNAFFILIATED, pale rust-grey (#8C7F76) with
// broken arms; `progress` sweeps the green round the vertical axis in world space, like survey_state.

uniform bool state_layer = false;
instance uniform int owner = 0;
instance uniform float progress = 0.0;
uniform vec3 core_ink : source_color = vec3(0.6, 0.63, 0.62);
uniform vec3 arm_ink : source_color = vec3(0.46, 0.49, 0.49);
uniform vec3 ours : source_color = vec3(0.48, 0.75, 0.26);
uniform vec3 theirs : source_color = vec3(0.549, 0.498, 0.463);
// The empty board behind, painted into an UNAFFILIATED galaxy's arm gaps to break them.
uniform vec3 void_ink : source_color = vec3(0.05, 0.055, 0.058);
uniform float brightness = 0.8;

varying vec3 around;

float hash(vec2 p) {
	// No sin: a sin hash loses precision on the GPU and prints square steps into the grain.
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
	around = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
}

void fragment() {
	float seed = hash(floor(MODEL_MATRIX[3].xz * 10.0) + 0.37);
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float arms = seed > 0.5 ? 3.0 : 2.0;
	float wind = mix(2.2, 3.4, fract(seed * 7.3));
	// Logarithmic spiral: constant angle between arm and radius.
	float phase = arms * (a + wind * log(max(r, 0.02))) + seed * 40.0;
	float wobble = 0.6 * noise(p * 5.0 + seed * 9.0);
	float arm = pow(0.5 + 0.5 * cos(phase + wobble), 3.0);
	float grain = 0.55 + 0.45 * noise(p * 22.0 + seed * 31.0) * noise(p * 9.0 - seed * 13.0) * 2.0;
	float fade = smoothstep(0.95, 0.35, r);
	float arm_mask = arm * grain * fade * smoothstep(0.08, 0.25, r);
	float core = exp(-r * r * 26.0);
	float halo = exp(-r * r * 5.0) * 0.18;
	if (!state_layer) {
		ALBEDO = mix(arm_ink, core_ink, clamp(core * 1.4, 0.0, 1.0)) * brightness;
		ALPHA = clamp(arm_mask * 0.75 + core * 0.8 + halo * fade, 0.0, 1.0);
	} else if (owner == 1 || step(atan(around.x, -around.z) / TAU + 0.5, progress) > 0.5) {
		// The crawl: brightening pulses running outward along the arms, fine vein filaments between.
		float crawl = 0.7 + 0.3 * sin(log(max(r, 0.02)) * 9.0 - TIME * 1.2 + seed * 6.0);
		float vein = pow(0.5 + 0.5 * cos(phase * 3.0 + wobble * 4.0), 12.0) * fade * 0.5;
		ALBEDO = ours;
		ALPHA = clamp((arm_mask * crawl + vein * arm) * 0.9 + core * 0.75 + halo * fade * 0.25, 0.0, 1.0);
	} else if (owner == 2) {
		// Broken arms: three clean radial cuts across every arm (turning with the galaxy), painted back to
		// the empty board; the rest rust-grey.
		float t = fract(a / TAU * 3.0 + seed);
		float gap = (1.0 - smoothstep(0.0, 0.03, abs(t - 0.5) - 0.05)) * smoothstep(0.2, 0.3, r);
		float smooth_arm = arm * fade * smoothstep(0.08, 0.25, r);
		ALBEDO = mix(theirs, void_ink, gap);
		ALPHA = clamp(mix(arm_mask * 1.6, smooth_arm, gap) + core + halo * fade * 0.6, 0.0, 1.0);
	} else {
		ALPHA = 0.0;
	}
}
