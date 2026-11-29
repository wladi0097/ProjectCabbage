shader_type canvas_item;
// The telescope's eyepiece over its 3D view: a soft round vignette, and the refocus transition
// (`defocus` 0..1): the picture blurs (screen mipmaps), splits its colours a little and a seven-blade
// iris closes over it, turning as it goes. At 1 the iris is shut.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float defocus : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float lod = defocus * 6.0;
	vec2 split = vec2(defocus * 0.008, 0.0);
	vec3 col = vec3(
		textureLod(screen, SCREEN_UV + split, lod).r,
		textureLod(screen, SCREEN_UV, lod).g,
		textureLod(screen, SCREEN_UV - split, lod).b);
	vec2 view = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 c = (FRAGCOORD.xy - view * 0.5) / view.y;
	float r = length(c);
	// A polygon iris: the distance to its edge along this angle, blades turning as it closes.
	float n = 7.0;
	float sector = TAU / n;
	float a = atan(c.y, c.x) + defocus * 1.6;
	float poly = r * cos(PI / n) / cos(mod(a, sector) - PI / n);
	float open = mix(1.3, -0.02, smoothstep(0.25, 1.0, defocus));
	float iris = 1.0 - smoothstep(open - 0.015, open, poly);
	float vignette = 1.0 - 0.3 * smoothstep(0.45, 1.0, r);  // Light: names near the edges stay readable.
	COLOR = vec4(col * vignette * iris, 1.0);
}
