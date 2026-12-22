shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, cull_disabled;
// THE SURVEY: the conversion gauge round a grey body being converted (Planet's Body/Progress): a faint
// track ring, filled clockwise from twelve o'clock in cabbage green up to `progress` (0..1). Faces the
// camera (billboard, keeping the node's scale), so it reads as a circle from any angle.

instance uniform float progress = 0.0;
uniform vec3 fill : source_color = vec3(0.48, 0.75, 0.26);
uniform vec3 track : source_color = vec3(0.62, 0.66, 0.65);
uniform float track_alpha = 0.28;
// The ring's inner and outer radius, as a share of the quad's half size; its band stays within thin..thick
// screen pixels (at 1080p), so zoomed in it is a fine line round the galaxy, never a slab over it.
uniform float inner = 0.84;
uniform float outer = 1.0;
uniform float thin = 3.5;
uniform float thick = 8.0;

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
	float filled = step(turn, progress);
	ALBEDO = mix(track, fill, filled);
	ALPHA = band * mix(track_alpha, 0.95, filled);
}
