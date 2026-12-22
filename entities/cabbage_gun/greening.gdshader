shader_type canvas_item;
// The chapter 5 colour flip over the 3D view: saturation goes up and everything tints toward cabbage
// green as `amount` goes 0 -> 1 (at 0 the screen is untouched). Only green may gain saturation: what a
// pixel has of red or blue over its green goes first, all over the screen (all of it by half way), or
// the wood and the wall tiles turn amber before they turn green. The green seeps out from the mat (`centre`,
// in screen UV) toward the edges: a pixel `d` from it greens once amount passes d / reach, over a
// soft `edge`; at amount 1 the whole screen is green, the same as a uniform flip.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float saturation = 1.2;
uniform vec3 green : source_color = vec3(0.45, 0.8, 0.28);
uniform float tint = 0.45;
uniform vec2 centre = vec2(0.65, 0.55);
uniform float edge = 0.15;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	// Aspect-true distance, scaled so the farthest corner is 1.
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 far = max(centre, 1.0 - centre) * aspect;
	float d = length((SCREEN_UV - centre) * aspect) / length(far);
	// Spread over (1 + edge) so the edge has cleared the far corner exactly at amount 1.
	// Greening.local_amount is the same sum (its rule test).
	float local = clamp((amount * (1.0 + edge) - d) / edge, 0.0, 1.0) * amount;
	// Greening.flip is the same sum from here (its rule test).
	c = mix(c, min(c, vec3(c.g)), min(2.0 * amount, 1.0));
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 sat = max(mix(vec3(l), c, 1.0 + saturation * local), 0.0);
	vec3 g = green / dot(green, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(sat * mix(vec3(1.0), g, tint * local), 1.0);
}
