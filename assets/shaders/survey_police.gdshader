shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY: the company police ships (Universe's `Police`, ship_police.svg). The light bar's lamps are keyed
// pure red and pure blue in the texture; they light in turn, BLINK times a second, each ship on its own beat,
// in muted inks (calm, never a disco): the one off sits dark.

uniform sampler2D ship : source_color, filter_linear_mipmap;
uniform vec3 red : source_color = vec3(0.86, 0.32, 0.29);
uniform vec3 blue : source_color = vec3(0.36, 0.52, 0.9);
uniform vec3 off : source_color = vec3(0.3, 0.32, 0.35);
uniform float blink = 1.1;

varying float phase;

void vertex() {
	phase = fract(float(INSTANCE_ID) * 0.37);
}

void fragment() {
	vec4 t = texture(ship, UV);
	float r = clamp(t.r - max(t.g, t.b) * 1.5, 0.0, 1.0) * 1.6;
	float b = clamp(t.b - max(t.r, t.g) * 1.5, 0.0, 1.0) * 1.6;
	float on = step(0.5, fract(TIME * blink + phase));
	vec3 colour = t.rgb;
	colour = mix(colour, mix(off, red, 1.0 - on), clamp(r, 0.0, 1.0));
	colour = mix(colour, mix(off, blue, on), clamp(b, 0.0, 1.0));
	ALBEDO = colour;
	ALPHA = t.a;
}
