shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, cull_disabled;
// THE SURVEY: whose a body is, at a glance (Planet's Body/StateRing): a thin rim round it in `ink`,
// solid (ours green, rivals rust) or broken into `dashes` (grey: nobody's yet). Faces the camera
// (billboard, keeping the node's scale), like the conversion gauge it sits under.

instance uniform vec4 ink : source_color = vec4(0.62, 0.66, 0.65, 0.5);
instance uniform float dashes = 0.0;
// The ring's inner and outer radius, as a share of the quad's half size; its band stays within thin..thick
// screen pixels (at 1080p), so zoomed in it is a fine line round the galaxy, never a slab over it.
uniform float inner = 0.93;
uniform float outer = 1.0;
uniform float thin = 1.6;
uniform float thick = 3.5;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float aa = fwidth(r);
	float px = aa * VIEWPORT_SIZE.y / 1080.0;
	float from = outer - clamp(outer - inner, thin * px, thick * px);
	float band = smoothstep(from - aa, from, r) * (1.0 - smoothstep(outer - aa, outer, r));
	float turn = fract(atan(c.x, -c.y) / TAU + 1.0);
	float gap = dashes > 0.5 ? step(0.5, fract(turn * dashes)) : 1.0;
	ALBEDO = ink.rgb;
	ALPHA = band * gap * ink.a;
}
