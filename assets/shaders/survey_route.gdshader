shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY's standing OVERFLOW routes (SurveyLanes.arrows: UV.y the distance from the source in shaft
// widths, so every route flows at the same on-screen pace). UV2.x lights the whole arrow (hover, the
// lesson's blink). Soft dashes of our ink stream source to target forever, driven by TIME alone
// (SurveyInput.flow_ink: keep `spacing` and `hz` equal to its FLOW_SPACING and FLOW_HZ). hz * 3600 is
// whole, so TIME's hourly rollover lands on the same phase and never jumps.

uniform vec4 ink : source_color = vec4(0.82, 0.86, 0.84, 0.32);
uniform vec4 lit_ink : source_color = vec4(0.76, 0.9, 0.68, 0.9);
// Dash spacing (shaft widths), dashes passing a point a second, and how bright a dash gets (0..1).
uniform float spacing = 8.0;
uniform float hz = 1.25;
uniform float flow = 0.5;

void fragment() {
	float phase = fract(UV.y / spacing - TIME * hz);
	float dash = pow(0.5 - 0.5 * cos(6.28318531 * phase), 3.0);
	float lit = max(UV2.x, flow * dash);
	ALBEDO = mix(ink.rgb, lit_ink.rgb, lit);
	ALPHA = mix(ink.a, lit_ink.a, lit);
}
