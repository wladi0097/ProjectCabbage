shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY's standing OVERFLOW routes (SurveyLanes.arrows: UV.x 0 at the source to 1 at the point).
// UV2.x lights the whole arrow (hover, the lesson's blink), UV2.y is a send's progress 0..1 (-1: none):
// a soft band of our ink glides from source to target, fading in and out, so hires are seen streaming.

uniform vec4 ink : source_color = vec4(0.82, 0.86, 0.84, 0.32);
uniform vec4 lit_ink : source_color = vec4(0.76, 0.9, 0.68, 0.9);
// The band's half width along the arrow (share of its length) and the glow it leaves on the whole arrow.
uniform float band = 0.16;
uniform float wash = 0.25;

void fragment() {
	float head = UV2.y;
	float env = head < 0.0 ? 0.0 : sin(3.14159265 * clamp(head, 0.0, 1.0));
	float d = (UV.x - head) / band;
	float lit = max(UV2.x, env * max(exp(-d * d), wash));
	ALBEDO = mix(ink.rgb, lit_ink.rgb, lit);
	ALPHA = mix(ink.a, lit_ink.a, lit);
}
