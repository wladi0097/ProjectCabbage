shader_type canvas_item;
// The telescope's eyepiece while it is in focus: telescope_focus at defocus 0 (no blur, no split, the
// iris wide open) is the picture times its vignette, so this darkens the picture by the same amount
// with a black overlay and never copies the screen. TelescopeView swaps telescope_focus in for the refocus.

void fragment() {
	vec2 view = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 c = (FRAGCOORD.xy - view * 0.5) / view.y;
	float vignette = 1.0 - 0.3 * smoothstep(0.45, 1.0, length(c));  // As telescope_focus.
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - vignette);
}
