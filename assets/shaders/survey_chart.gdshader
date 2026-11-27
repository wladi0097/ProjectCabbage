shader_type canvas_item;
// THE SURVEY sheet's ground: a cold star chart on deep slate. A faint plotting grid, a sparse dim star
// field and a few faint orbit arcs round a point off the left edge. Never saturated (the cabbage green
// on the tree is the only colour).

uniform vec4 deep : source_color = vec4(0.055, 0.067, 0.078, 1.0);
uniform vec4 slate : source_color = vec4(0.10, 0.12, 0.135, 1.0);
uniform vec4 ink : source_color = vec4(0.62, 0.68, 0.72, 1.0);
// Grid spacing in px, and the alpha of its lines (every fifth line a little stronger).
uniform float grid = 48.0;
uniform float grid_alpha = 0.05;
uniform float star_alpha = 0.55;
uniform float arc_alpha = 0.06;
// Where the arcs centre, as a share of the screen, and their spacing in px.
uniform vec2 arc_centre = vec2(-0.15, 1.1);
uniform float arc_step = 210.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float line(float d, float width) {
	return 1.0 - smoothstep(0.0, width, d);
}

void fragment() {
	vec2 px = FRAGCOORD.xy;  // Screen px: the chart stays put while the sheet slides over it.
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	// A slow vertical fall-off, lighter at the top like a lit drafting table.
	vec3 col = mix(slate.rgb, deep.rgb, smoothstep(0.0, 1.0, UV.y));
	// Plotting grid.
	vec2 g = abs(fract(px / grid + 0.5) - 0.5) * grid;
	vec2 major = abs(fract(px / (grid * 5.0) + 0.5) - 0.5) * grid * 5.0;
	float grid_ink = max(line(g.x, 1.0), line(g.y, 1.0)) * grid_alpha
			+ max(line(major.x, 1.2), line(major.y, 1.2)) * grid_alpha;
	col = mix(col, ink.rgb, grid_ink);
	// Orbit arcs round a point off the sheet.
	float r = length(px - arc_centre * size);
	float ring = abs(fract(r / arc_step + 0.5) - 0.5) * arc_step;
	col = mix(col, ink.rgb, line(ring, 1.2) * arc_alpha);
	// Sparse stars: one cell in ~40 holds a small dim dot.
	vec2 cell = floor(px / 9.0);
	float h = hash(cell);
	if (h > 0.975) {
		vec2 at = (cell + vec2(hash(cell + 3.1), hash(cell + 7.7))) * 9.0;
		float d = length(px - at);
		col = mix(col, ink.rgb, line(d, 1.3) * star_alpha * (0.3 + 0.7 * hash(cell + 1.9)));
	}
	COLOR = vec4(col, 1.0);
}
