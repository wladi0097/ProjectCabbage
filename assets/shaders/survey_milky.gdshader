shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY, GALAXY tier: the one great galaxy the whole board lies in (universe.tscn's Milky, a plane just
// under the bodies): two faint grey arms the bodies are strung along, a dim core under CENTRAL FENNELING.
// The arms are the layout's own (tools/survey_layout.py): log spirals in the home view's frame, so the plane
// is projected with that camera here (dist, pitch) and the arms stay under their bodies. Kept dark: counts,
// rings and lanes read over it.

#include "res://assets/shaders/galaxy_shape.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.5, 0.55, 0.56);
uniform float strength = 0.27;
// The home view: its distance to the board, the pitch, px a unit slope (1080p).
uniform float dist = 73.5;
uniform float pitch = 1.0471976;
uniform float focal = 1158.03;
// The spiral in that view's pixels from its middle: centre, half axes, winding, phase.
uniform vec2 centre = vec2(-10.0, 40.0);
uniform vec2 axes = vec2(870.0, 430.0);
uniform float winding = 0.26;
uniform float phase = 2.7;

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float depth = dist - at.y * cos(pitch);
	vec2 e = (vec2(at.x, at.y * sin(pitch)) * focal / depth - centre) / axes;
	float px = max(length(dFdx(e)), length(dFdy(e)));
	float r = max(length(e), 0.02);
	if (r > 1.3) {
		discard;
	}
	float haze = galaxy_cloud(e * 2.4 + 3.0, px * 2.4, 2);
	float dust = galaxy_cloud(e * 7.5 + 20.0, px * 7.5, 4);
	float turn = 2.0 * (atan(e.y, e.x) - phase - log(r) / winding) + haze * 1.5 + dust * 0.9;
	float crest = 0.5 + 0.5 * cos(turn);
	float lane = pow(0.5 + 0.5 * cos(turn + 1.25), 6.0);
	float born = smoothstep(0.1, 0.3, r);
	float disc = exp(-r * 1.15) * (1.0 - smoothstep(0.8, 1.3, r + haze * 0.4));
	float light = disc * (0.12 + born * pow(crest, 3.0) * (0.95 + 2.6 * dust)) * (1.0 - 0.75 * lane * born);
	light += 0.55 * exp(-r * r * 60.0) + 0.3 * exp(-r * 7.0);
	// Its stars, thick along the arms, in board units: round, and a pixel or two big at any zoom.
	float wide = max(length(dFdx(at)), length(dFdy(at)));
	float grain = galaxy_stars(at + 200.0, 0.9, wide, 0.5) + galaxy_stars(at + 300.0, 2.7, wide, 0.5);
	light *= mix(0.45, 1.0, smoothstep(0.02, 0.055, wide));  // Close up the haze thins out behind the bodies.
	light += grain * disc * (0.08 + pow(crest, 2.0) * born) * 2.0;
	ALBEDO = ink;
	ALPHA = clamp(light * strength, 0.0, 0.5);
}
