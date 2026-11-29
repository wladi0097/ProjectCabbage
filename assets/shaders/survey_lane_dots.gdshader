shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY's dotted board lanes (SurveyLanes.strips: one zero-width strip per lane, NORMAL its level
// side, UV.x the distance along it, UV.y -1 / +1 for the two edges). The strip is widened here to `dot_px`
// screen pixels and dotted every `gap_px` pixels, both measured at the fragment's own depth, so the lanes
// stay fine dotted lines at every zoom instead of growing into big squares as the camera closes in.

uniform vec4 ink : source_color = vec4(0.55, 0.6, 0.6, 0.22);
uniform float dot_px = 2.0;
uniform float gap_px = 7.0;

// Scene units per screen pixel at this vertex's depth.
varying float per_px;

void vertex() {
	float depth = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.01);
	per_px = 2.0 * depth / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	VERTEX += NORMAL * UV.y * dot_px * 0.5 * per_px;
}

void fragment() {
	float along = UV.x / (per_px * gap_px);
	if (fract(along) > dot_px / gap_px) {
		discard;
	}
	ALBEDO = ink.rgb;
	ALPHA = ink.a;
}
