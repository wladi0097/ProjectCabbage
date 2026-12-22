shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY, UNIVERSE tier: one galaxy of a cluster (universe_node's Galaxies MultiMesh, laid out by
// galaxy_cluster.gd): a small disc tilted in 3D at its own height, so from the board camera a cluster is
// a swarm of inclined discs at different depths, not a decal. Every kind GALAXY's bodies have (galaxy_shape).
// Per instance (INSTANCE_CUSTOM): r = seed, g = kind, b = brightness.
// Whose it is comes from Planet.show_state (`owner`, `progress`): GREY pale grey-white; OURS cabbage
// green (the one saturated colour); UNAFFILIATED pale rust-grey (#8C7F76). `progress` sweeps the green
// round the cluster's vertical axis in world space, clockwise from the top like its gauge.

#include "res://assets/shaders/galaxy_shape.gdshaderinc"

instance uniform int owner = 0;
instance uniform float progress = 0.0;
uniform vec3 core_ink : source_color = vec3(0.82, 0.85, 0.84);
uniform vec3 arm_ink : source_color = vec3(0.56, 0.6, 0.605);
uniform vec3 ours : source_color = vec3(0.48, 0.75, 0.26);
uniform vec3 ours_core : source_color = vec3(0.78, 0.92, 0.6);
uniform vec3 theirs : source_color = vec3(0.6, 0.5, 0.44);

varying vec4 custom;
varying vec3 around;

void vertex() {
	custom = INSTANCE_CUSTOM;
	// Where this fragment sits round the cluster's centre (the MultiMesh node), in world space.
	around = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float px = max(length(dFdx(p)), length(dFdy(p)));
	if (dot(p, p) > 1.0) {
		discard;
	}
	vec2 g = galaxy_shape(p, int(custom.g + 0.5), custom.r, px, TIME);
	float light = g.x * custom.b;
	float glow = smoothstep(0.35, 1.7, light);
	bool green = owner == 1 || step(fract(atan(around.x, -around.z) / TAU + 1.0), progress) > 0.5;
	ALBEDO = green ? mix(ours, ours_core, glow) : mix(owner == 2 ? theirs : arm_ink, core_ink, glow);
	ALPHA = 1.0 - exp(-light * 1.7);
}
