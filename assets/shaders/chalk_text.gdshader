shader_type spatial;
// Chalk over a Label3D, used as its material_overlay (the label keeps its own font, text and
// modulate). A Label3D draws in the transparent pass, after the screen copy, so the screen texture
// here is the board *without* the text: painting it back at some alpha rubs the chalk away. Painting
// it over bare board changes nothing, so the overlay can cover the whole glyph quad and needs no font
// atlas: any text, any script (CJK, Cyrillic), any colour (the red flush) works as is.
// Grain eats small holes (broken edges and a rough fill), streaks run along the stroke like a chalk
// stick dragged sideways, and a soft smudge dulls patches. Noise sits in the label's own space, so it
// moves with the label (the wiggle) and never swims on screen.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D board : hint_screen_texture, filter_linear;
// One grain cell, in metres on the label.
uniform float grain_size = 0.0013;
// How much of the stroke the grain eats (0 none, about 0.5 half).
uniform float grain : hint_range(0.0, 1.0) = 0.34;
uniform float streaks : hint_range(0.0, 1.0) = 0.4;
uniform float smudge : hint_range(0.0, 1.0) = 0.22;
// Per label (instance_shader_parameters/wear): thin small text wants less wear to stay readable.
instance uniform float wear = 1.0;

varying vec2 pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	pos = VERTEX.xy;
}

void fragment() {
	vec2 g = pos / grain_size;
	float n = noise(g) * 0.55 + noise(g * 2.7 + 13.0) * 0.45;
	// A grain cell under a pixel would flicker: the further away, the softer the cut (it averages out).
	float soft = 0.06 + 0.3 * clamp(length(fwidth(g)) - 0.5, 0.0, 1.0);
	float holes = 1.0 - smoothstep(grain - soft, grain + soft, n);
	float s = noise(vec2(pos.x / (grain_size * 30.0), pos.y / (grain_size * 0.9)));
	float streak = streaks * smoothstep(0.55, 0.95, s);
	float blot = smudge * smoothstep(0.35, 0.85, noise(pos / (grain_size * 22.0) + 41.0));
	ALBEDO = texture(board, SCREEN_UV).rgb;
	ALPHA = clamp((holes + streak + blot) * wear, 0.0, 1.0);
}
