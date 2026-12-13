shader_type spatial;
// "Returned goods": laid over a refused cabbage for a moment after the street throws it back (its
// material_overlay, set only then). Mixes it `returned` (per instance) of OVERLAY toward the mat's
// cold grey, lit like the cabbage under it, so batching of the shared cabbage looks is never broken.
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

instance uniform float returned : hint_range(0.0, 1.0) = 0.0;
uniform vec3 grey : source_color = vec3(0.42, 0.45, 0.43);
uniform float mix_share = 0.25;

void fragment() {
	ALBEDO = grey;
	ROUGHNESS = 1.0;
	ALPHA = mix_share * returned;
}
