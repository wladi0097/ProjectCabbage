shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// THE SURVEY, UNIVERSE tier: a soft glowing volume on a sphere, brightest through its middle and fading
// to nothing at the silhouette, so it reads as a lit ball of light from any angle (never a flat disc).
// Three uses in universe_node: the cluster's faint halo (Mesh, grey), its green heart once ours (State,
// state_layer on: `owner`/`progress` from Planet.show_state), and each galaxy's bulge (Bulges MultiMesh).
// GREY pale grey; OURS cabbage green; UNAFFILIATED pale rust-grey (#8C7F76). `progress` sweeps the green
// round the vertical axis in world space, clockwise from the top like its gauge.

uniform bool state_layer = false;
instance uniform int owner = 0;
instance uniform float progress = 0.0;
uniform vec3 grey : source_color = vec3(0.72, 0.75, 0.75);
uniform vec3 ours : source_color = vec3(0.48, 0.75, 0.26);
uniform vec3 theirs : source_color = vec3(0.549, 0.498, 0.463);
// Alpha face-on, and how fast it falls off toward the rim (higher: a tighter, smaller-looking glow).
uniform float strength = 0.15;
uniform float falloff = 2.0;

varying vec3 around;

void vertex() {
	around = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
}

void fragment() {
	float face = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), falloff);
	bool green = owner == 1 || step(fract(atan(around.x, -around.z) / TAU + 1.0), progress) > 0.5;
	vec3 colour = grey;
	float alpha = strength * face;
	if (green) {
		colour = ours;
	} else if (owner == 2) {
		colour = theirs;
	} else if (state_layer) {
		alpha = 0.0;
	}
	ALBEDO = colour;
	ALPHA = alpha;
}
