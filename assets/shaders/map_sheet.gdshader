shader_type spatial;
render_mode cull_disabled;
// A paper map sheet that rolls itself up (entities/map_table/map_sheet.tscn). The mesh is a flat,
// finely cut plane lying in XZ with its top edge at z = 0 and the paper running to z = sheet_length. The
// part beyond the roll line (z > open * sheet_length) is wound round a roll that sits on the desk at the
// roll line: a spiral whose turns lie `pitch` apart round a core of radius `core`, so the roll grows
// thicker as it takes up paper. The printed face ends up inside; the outside shows the plain back:
// paper grain (grain_tex, grain_normal: a tile of `grain_tile` m), the print faintly showing through
// and a little darker towards the roll's ends.
// MapSheet.roll_radius is the same formula for the script.

uniform sampler2D sheet_tex : source_color, filter_linear, repeat_disable;
// 1 lies flat, 0 is all rolled up at the top edge.
uniform float open = 1.0;
uniform float sheet_length = 1.8;
uniform float core = 0.03;
uniform float pitch = 0.008;
// Paper memory: the free edge stands up this much (0..1) once unrolled, until the weights pin it.
uniform float lift = 0.0;
uniform float lift_height = 0.07;
uniform float lift_reach = 0.45;
uniform vec3 back_color : source_color = vec3(0.55, 0.56, 0.52);
uniform sampler2D grain_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float sheet_width = 3.2;
uniform float grain_tile = 0.2;
uniform float grain_strength = 0.24;
// Large, soft unevenness of the paper's tone.
uniform float mottle = 0.1;
uniform float grain_depth = 1.0;
// How much of the print shows through the back (0..1), and how much darker the roll's ends are.
uniform float show_through = 0.12;
uniform float end_shade = 0.3;
// The print stays alive, barely (MapSheet.alive_mask, built by tools/make_map_alive.gd from the art):
// R open sea, G river water, B how far along its river (one flow cycle), A room round a ship hull.
// The sea's engraved wave hatching drifts, the rivers' water runs towards the coast and the ships bob.
// Only the paper-light print moves under the hatching and the flow: lettering and ink stay as printed.
uniform sampler2D alive_mask : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D alive_phase : hint_default_black, filter_nearest, repeat_disable;
// How dark the sea's wave hatching and the river's running streaks print at most (0..1).
uniform float sea_ink = 0.22;
uniform float river_ink = 0.5;
// Flow cycles per second along a river (a cycle is 80 px of art), and how far a ship bobs (art px).
uniform float river_speed = 0.3;
uniform float ship_bob = 3.5;

const vec2 ART = vec2(3200.0, 1800.0);

// How much the hatching and the flow print over this print colour: paper only, never the ink.
float paper_light(vec3 c) {
	return smoothstep(0.55, 0.72, dot(c, vec3(0.299, 0.587, 0.114)));
}

vec3 alive_print(vec2 uv, float t) {
	vec4 m = texture(alive_mask, uv);
	vec2 px = uv * ART;
	// Ships: the print round a hull is read a little off, so the hull drifts in its room; the phase
	// varies so slowly across the sheet that each ship moves whole, out of step with the others.
	vec2 bob = vec2(sin(t * 0.55 + px.x * 0.0031 + px.y * 0.0017), 0.6 * sin(t * 0.83 + px.y * 0.0042 + 1.3));
	vec3 c = texture(sheet_tex, uv - m.a * bob * ship_bob / ART).rgb;
	float paper = paper_light(c);
	// Sea: broken wave strokes, an engraver's hatching, lying a little wavy and drifting very slowly.
	if (m.r > 0.003) {
		vec2 drift = px + vec2(t * 9.0, 6.0 * sin(t * 0.6));
		float wave = drift.y + 5.0 * sin(drift.x * 0.011 + t * 0.09) + 3.0 * sin(drift.x * 0.031 - t * 0.13);
		float line = smoothstep(0.68, 0.9, 1.0 - abs(fract(wave / 30.0) - 0.5) * 2.0);
		float broken = smoothstep(0.44, 0.6, texture(grain_tex, drift * vec2(0.0011, 0.0042) + vec2(t * 0.0021, 0.0)).r);
		float sheen = texture(grain_tex, px * 0.0004 + vec2(-t * 0.0013, t * 0.0007)).r - 0.5;
		c *= 1.0 - m.r * paper * (sea_ink * line * broken - 0.05 * sheen);
	}
	// Rivers: short streaks running along the water towards the coast.
	if (m.g > 0.003) {
		float along = fract(texture(alive_phase, uv).b + t * river_speed);
		float streak = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.3, 0.4, along));
		c *= 1.0 - m.g * paper * river_ink * streak;
	}
	return c;
}

void vertex() {
	float line = clamp(open, 0.0, 1.0) * sheet_length;
	float c = pitch / PI;
	float outer_sq = core * core + c * (sheet_length - line);
	float outer = sqrt(outer_sq);
	float s = VERTEX.z - line;
	float edge = smoothstep(sheet_length - lift_reach, sheet_length, VERTEX.z);
	VERTEX.y += lift * lift_height * edge * edge;
	if (s > 0.0) {
		float radius = sqrt(max(outer_sq - c * s, core * core));
		float angle = 2.0 * (outer - radius) / c;
		VERTEX.z = line + radius * sin(angle);
		VERTEX.y = outer - radius * cos(angle);
		NORMAL = vec3(0.0, cos(angle), -sin(angle));
		BINORMAL = vec3(0.0, sin(angle), cos(angle));
	}
}

void fragment() {
	vec3 print = texture(sheet_tex, UV).rgb;
	if (FRONT_FACING) {
		ALBEDO = alive_print(UV, TIME);
		ROUGHNESS = 0.92;
	} else {
		vec2 paper = UV * vec2(sheet_width, sheet_length) / grain_tile;
		float grain = texture(grain_tex, paper).r - 0.5 + 0.6 * (texture(grain_tex, paper * 5.3 + 0.37).r - 0.5);
		float cloud = texture(grain_tex, paper * 0.13 + 0.71).r - 0.5;
		float ink = 1.0 - dot(print, vec3(0.299, 0.587, 0.114));
		float end = min(UV.x, 1.0 - UV.x) * sheet_width;
		ALBEDO = back_color * (1.0 + grain_strength * grain + mottle * cloud) * (1.0 - show_through * ink)
				* (1.0 - end_shade * (1.0 - smoothstep(0.0, 0.06, end)));
		ROUGHNESS = 0.9 + 0.08 * grain;
		NORMAL_MAP = texture(grain_normal, paper * 2.0).rgb;
		NORMAL_MAP_DEPTH = grain_depth;
	}
	SPECULAR = 0.1;
}
