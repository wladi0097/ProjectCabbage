shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY: the company police ships (Universe's `Police`, ship_police.svg). The light bar's lamps are keyed
// pure red and pure blue in the texture; they light in turn, BLINK times a second, each ship on its own beat,
// in muted inks (calm, never a disco): the one off sits dark, the one lit throws a soft pool of its colour
// round the ship, so a patrol is seen from the home view. The ship fills the middle `hull` of the quad.

uniform sampler2D ship : source_color, filter_linear_mipmap;
uniform vec3 red : source_color = vec3(0.95, 0.3, 0.26);
uniform vec3 blue : source_color = vec3(0.34, 0.54, 1.0);
uniform vec3 off : source_color = vec3(0.3, 0.32, 0.35);
uniform float blink = 1.1;
uniform vec2 hull = vec2(0.4, 0.67);
uniform float pool = 0.45;

varying float phase;

void vertex() {
	phase = fract(float(INSTANCE_ID) * 0.37);
}

void fragment() {
	vec2 at = (UV - 0.5) / hull + 0.5;
	vec4 t = texture(ship, clamp(at, 0.0, 1.0));
	t.a *= step(abs(at.x - 0.5), 0.5) * step(abs(at.y - 0.5), 0.5);
	float r = clamp(t.r - max(t.g, t.b) * 1.5, 0.0, 1.0) * 1.6;
	float b = clamp(t.b - max(t.r, t.g) * 1.5, 0.0, 1.0) * 1.6;
	// A lamp swells and fades over its half of the beat instead of snapping.
	float beat = sin((TIME * blink + phase) * TAU);
	float red_on = smoothstep(0.0, 0.5, -beat);
	float blue_on = smoothstep(0.0, 0.5, beat);
	vec3 colour = t.rgb;
	colour = mix(colour, mix(off, red * 1.25, red_on), clamp(r, 0.0, 1.0));
	colour = mix(colour, mix(off, blue * 1.25, blue_on), clamp(b, 0.0, 1.0));
	float d = length((UV - vec2(0.5, 0.5)) * 2.0);
	float glow = pool * exp(-d * d * 4.5) * (1.0 - smoothstep(0.7, 1.0, d)) * max(red_on, blue_on);
	float all = t.a + glow * (1.0 - t.a);
	ALBEDO = mix(mix(red, blue, step(0.0, beat)), colour, t.a / max(all, 0.001));
	ALPHA = all;
}
