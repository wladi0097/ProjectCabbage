// A stink line off a rotten cabbage: one wavy strand drawn on a camera-facing particle quad (as the
// particle billboard of StandardMaterial3D, keeping scale). The wave travels up the strand and
// swings wider toward its top; the strand grows up from its foot, then thins and fades out.
// INSTANCE_CUSTOM.y is the particle's age (0..1), .z its own random phase (the emitter's anim offset).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 fume : source_color = vec4(0.66, 0.66, 0.55, 1.0);
uniform vec4 rim : source_color = vec4(0.2, 0.21, 0.18, 1.0);
uniform float width = 0.075;  // the strand's half width, in quad widths
uniform float edge = 0.045;   // its dark rim's width, in quad widths
uniform float sway = 0.17;    // how far its top swings, in quad widths
uniform float waves = 1.6;    // wave crests along the strand
uniform float speed = 3.5;    // how fast they travel up (rad/s)
uniform float opacity = 0.85;

varying vec2 life;  // age, phase

void vertex() {
	mat4 face = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	life = INSTANCE_CUSTOM.yz;
}

void fragment() {
	float age = life.x;
	float h = 1.0 - UV.y;  // 0 at the foot, 1 at the top
	float bend = sway * (0.25 + 0.75 * h) * sin(h * waves * TAU - TIME * speed + life.y * TAU);
	float d = abs(UV.x - 0.5 - bend) / (1.0 - 0.35 * h);  // thinner toward the top
	float aa = fwidth(d) * 1.2;
	float core = 1.0 - smoothstep(width - aa, width + aa, d);
	float outer = 1.0 - smoothstep(width + edge - aa, width + edge + aa, d);
	// Grows up from its foot over the first third of its life, fades out over the last half.
	float grown = smoothstep(0.0, 0.08, clamp(age * 3.0, 0.0, 1.0) - h + 0.04);
	float ends = smoothstep(0.0, 0.25, h) * smoothstep(1.0, 0.75, h);
	float fade = 1.0 - smoothstep(0.45, 0.85, age);
	ALBEDO = mix(rim.rgb, fume.rgb, core);
	ALPHA = outer * grown * ends * fade * opacity;
}
