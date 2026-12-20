// The patience clock's dial (entities/patience_clock/): pale ivory card, twelve bold ticks, and a grey
// band swept clockwise from 12 as the hands-off time runs (`progress` 0..1 of the wait). Once the
// wait is reached (`active` 1) the whole wedge turns the nuclear category's green. UV 0..1 over the
// disc (a QuadMesh), outside the circle discarded. Unshaded at 0.8 so the desk lamp never washes it out.
shader_type spatial;
render_mode unshaded, cull_back;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float active : hint_range(0.0, 1.0) = 0.0;
uniform vec3 card = vec3(0.70, 0.71, 0.66);
uniform vec3 wedge = vec3(0.26, 0.28, 0.27);
uniform vec3 lit = vec3(0.3, 0.78, 0.16);
uniform vec3 ink = vec3(0.08, 0.09, 0.09);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	// Angle clockwise from 12 o'clock, 0..1 (V runs down the quad).
	float a = fract(atan(p.x, -p.y) / 6.2831853 + 1.0);
	float aa = fwidth(r) * 1.5;
	vec3 col = card;
	// A band round the rim, so the hand and the readout keep the pale centre.
	float in_wedge = step(a, progress) * smoothstep(0.6 - aa, 0.6, r) * (1.0 - smoothstep(0.93 - aa, 0.93, r));
	col = mix(col, mix(wedge, lit, active), in_wedge);
	// Twelve ticks round the rim, the quarters longer.
	float tick = abs(fract(a * 12.0 + 0.5) - 0.5) / 12.0 * 6.2831853 * r;  // arc distance to the nearest tick
	float quarter = step(abs(fract(a * 4.0 + 0.5) - 0.5), 0.01);
	float tick_mask = (1.0 - smoothstep(0.035, 0.05, tick)) * step(mix(0.76, 0.62, quarter), r) * (1.0 - step(0.93, r));
	col = mix(col, mix(ink, card, in_wedge), tick_mask);  // pale ticks on the swept band
	// A dark rim line inside the bezel.
	col = mix(col, ink, smoothstep(0.93, 0.95, r));
	// A slow sheen turns round the band once every 6 s (a comet tail behind its head), and the green breathes
	// a little. Brightness only; while still counting the sheen is a faint trace on the grey.
	float tail = pow(1.0 - fract(a - TIME / 6.0), 8.0);
	float breath = 0.5 + 0.5 * sin(TIME * 1.6);
	float glow = in_wedge * (active * (0.2 + 0.06 * breath + 0.3 * tail) + (1.0 - active) * 0.06 * tail);
	ALBEDO = col * 0.8 + col * glow;
}
