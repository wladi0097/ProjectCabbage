shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
// A hovered body in the telescope: a thin pale rim around it, like a survey mark.

uniform vec3 rim : source_color = vec3(0.75, 0.8, 0.78);

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = rim * f * 1.4;
}
