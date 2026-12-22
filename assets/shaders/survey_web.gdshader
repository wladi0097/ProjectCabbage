shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// THE SURVEY, UNIVERSE tier: the cosmic web. One soft ragged strand of gas along every lane (SurveyLanes.strips:
// NORMAL the strip's level side, UV.x the distance along it, UV2.x its length, UV.y -1 / +1 the edges), pinched where it runs into a cluster, adding up to a glow where
// many meet and leaving the voids between them black. Kept faint: counts, rings and lanes read over it.

#include "res://assets/shaders/galaxy_shape.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.5, 0.56, 0.57);
uniform float strength = 0.1;
// Half a strand's width (scene units).
uniform float reach = 3.0;

varying vec2 at;

void vertex() {
	VERTEX += NORMAL * UV.y * reach;
	at = VERTEX.xz;
}

void fragment() {
	float px = max(length(dFdx(at)), length(dFdy(at)));
	float haze = galaxy_cloud(at * 0.11 + 40.0, px * 0.11, 3);
	float dust = galaxy_cloud(at * 0.5, px * 0.5, 3);
	float pinch = mix(0.3, 1.0, smoothstep(0.0, 5.0, min(UV.x, UV2.x - UV.x)));
	float off = UV.y / pinch + (haze * 1.3 + dust * 0.35) * (1.0 - UV.y * UV.y);
	float body = exp(-off * off * 7.0) * clamp(0.75 + 1.8 * haze + 1.2 * dust, 0.0, 2.0);
	float thread = exp(-pow(off * 9.0 + dust * 3.0, 2.0)) * 0.9;
	float hem = (1.0 - smoothstep(0.55, 1.0, abs(UV.y))) * smoothstep(0.0, 1.0, min(UV.x, UV2.x - UV.x));
	hem *= mix(0.4, 1.0, smoothstep(0.02, 0.06, px));  // Close up the haze thins out behind the clusters.
	ALBEDO = ink * (body + thread) * hem * strength;
}
