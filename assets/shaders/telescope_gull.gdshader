shader_type spatial;
render_mode cull_disabled;
// A gull far off the cliff: the wings flap (more at the tips), each bird on its own beat by position.

uniform float flap = 0.22;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float beat = TIME * 5.5 + o.x * 0.7 + o.z * 0.3;
	float glide = smoothstep(-0.2, 0.6, sin(TIME * 0.6 + o.x));
	VERTEX.y += sin(beat) * flap * abs(VERTEX.x) * (1.0 - glide * 0.85);
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 1.0;
}
