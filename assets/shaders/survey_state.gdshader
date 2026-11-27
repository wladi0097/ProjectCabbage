shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// THE SURVEY: a thin shell over a body (Planet's Body/Globe/State) that shows who holds it.
// owner 0 GREY: nothing; 1 OURS: cabbage green, the only saturated thing; 2 UNAFFILIATED: pale rust-grey
// (#8C7F76, never orange).
// progress 0..1: a green sweep round the vertical axis (fixed in world space, so it reads from above
// and does not spin with the globe).

instance uniform int owner = 0;
instance uniform float progress = 0.0;
uniform vec3 ours : source_color = vec3(0.48, 0.75, 0.26);
uniform vec3 theirs : source_color = vec3(0.549, 0.498, 0.463);
// How solid OURS is face-on (UNIVERSE clusters: a near-solid mid cabbage green, never a pale mint wash).
uniform float ours_alpha = 0.35;

varying vec3 around;

void vertex() {
	around = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float swept = step(atan(around.x, -around.z) / TAU + 0.5, progress);
	vec3 colour = vec3(0.0);
	float alpha = 0.0;
	if (owner == 1 || swept > 0.5) {
		colour = ours;
		alpha = ours_alpha + (0.9 - ours_alpha) * edge;
	} else if (owner == 2) {
		colour = theirs;
		alpha = 0.6 + 0.35 * edge;
	}
	ALBEDO = colour;
	ALPHA = alpha;
}
