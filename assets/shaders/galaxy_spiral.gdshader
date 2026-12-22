shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY, GALAXY tier: one galaxy on a flat quad lying in the board plane (galaxy_node). Which one is the
// body's own `look` (Planet.look, authored so no two neighbours share a kind) and `body_seed` (its index):
// the same galaxy on every run. The disc turns inside its own tilt, the quad itself stands still.
// Body (state_layer off): cold grey. State (state_layer on, Planet's State shell, `owner`/`progress` from
// Planet.show_state): OURS cabbage green, light pulsing out along the disc; UNAFFILIATED pale rust-grey
// (#8C7F76) cut into broken pieces; `progress` sweeps the green round the vertical axis, clockwise from the top like its gauge.

#include "res://assets/shaders/galaxy_shape.gdshaderinc"

uniform bool state_layer = false;
instance uniform int owner = 0;
instance uniform float progress = 0.0;
instance uniform float look = 0.0;
instance uniform float body_seed = 0.0;
uniform vec3 core_ink : source_color = vec3(0.68, 0.71, 0.7);
uniform vec3 arm_ink : source_color = vec3(0.44, 0.47, 0.475);
uniform vec3 ours : source_color = vec3(0.42, 0.7, 0.22);
uniform vec3 ours_core : source_color = vec3(0.74, 0.9, 0.56);
uniform vec3 theirs : source_color = vec3(0.6, 0.5, 0.44);
// The empty board behind, painted into an UNAFFILIATED galaxy's cuts.
uniform vec3 void_ink : source_color = vec3(0.05, 0.055, 0.058);

varying vec3 around;

void vertex() {
	around = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float px = max(length(dFdx(p)), length(dFdy(p)));
	float swept = step(fract(atan(around.x, -around.z) / TAU + 1.0), progress);
	bool green = owner == 1 || swept > 0.5;
	// The body steps aside where the state shell draws: one galaxy a pixel, and no grey under the green.
	bool held = green || owner == 2;
	if (state_layer != held || dot(p, p) > 1.0) {
		ALPHA = 0.0;
	} else {
		vec2 g = galaxy_shape(p, int(look + 0.5), fract(body_seed * 0.618034 + 0.137), px, TIME);
		float glow = smoothstep(0.35, 1.9, g.x);
		float alpha = 1.0 - exp(-g.x * 1.5);
		if (!state_layer) {
			ALBEDO = mix(arm_ink, core_ink, glow);
			ALPHA = alpha * 0.92;
		} else if (green) {
			float r = length(p);
			ALBEDO = mix(ours, ours_core, glow) * (1.0 + 0.12 * sin(r * 11.0 - TIME * 1.2 + body_seed));
			ALPHA = alpha;
		} else {
			float cut = abs(fract(atan(p.y, p.x) / TAU * 3.0 + body_seed * 0.37) - 0.5);
			float gap = (1.0 - smoothstep(0.05, 0.05 + 0.02 + px, cut)) * smoothstep(0.16, 0.26, length(p));
			ALBEDO = mix(mix(theirs, core_ink, glow * 0.8), void_ink, gap);
			ALPHA = alpha;
		}
	}
}
