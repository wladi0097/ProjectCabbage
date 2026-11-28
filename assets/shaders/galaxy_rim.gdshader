shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A hovered GALAXY node (galaxy_node's flat quad): the thin pale survey ring telescope_rim draws round
// a globe, drawn here as a circle on the quad, since a flat quad has no edge to catch. Planet lays it on the
// State quad too, so a held node's ring reads twice as bright.

uniform vec3 rim : source_color = vec3(0.75, 0.8, 0.78);
uniform float radius = 0.86;
uniform float width = 0.03;

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	ALBEDO = rim * smoothstep(width, 0.0, abs(r - radius)) * 0.8;
}
