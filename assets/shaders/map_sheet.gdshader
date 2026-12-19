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
// The print stays alive, quietly (MapSheet.alive_mask, built by tools/make_map_alive.gd from the art):
// R open sea; G river water, 1 on its centre line and 0 at its banks; B how far along its river (one
// flow cycle, growing towards the coast), or in a ship's lane the ship's heading; A a ship's lane and
// hull, with how far it steams. The sea's engraved wave hatching drifts under slow swell bands, the
// rivers' water runs to the coast in short engraved strokes and the freighters steam ahead along their
// lanes with a wake astern, fading out at the lane's end and in again where they are printed.
// Only the paper-light print takes the hatching and the flow: lettering and ink stay as printed.
uniform sampler2D alive_mask : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D alive_phase : hint_default_black, filter_nearest, repeat_disable;
// How dark the sea's wave hatching, the river's running dashes and a ship's wake print at most (0..1).
uniform float sea_ink = 0.55;
uniform float river_ink = 0.55;
uniform float wake_ink = 0.5;
// How much the swell bands lighten and darken the sea (0..1).
uniform float swell = 0.12;
// Flow cycles per second along a river (a cycle is 36 px of art).
uniform float river_speed = 0.45;
// How far a ship steams at most ahead from where it is printed (tools/make_map_alive.gd SHIP_LANE:
// each ship's own reach is in its lane's A), how fast (art px per second; a pass takes at least 8 s) and
// how far it rocks across its lane (art px).
uniform float ship_lane = 120.0;
uniform float ship_speed = 8.0;
uniform float ship_sway = 1.5;

const vec2 ART = vec2(3200.0, 1800.0);

// How much the hatching and the flow print over this print colour: paper only, never the ink.
float paper_light(vec3 c) {
	return smoothstep(0.55, 0.72, dot(c, vec3(0.299, 0.587, 0.114)));
}

// The flow's place along the river at `uv`: B read between its four nearest texels, each taken next to
// the first across the cycle's wrap and weighted by how much river it holds, so the dashes glide.
float river_phase(vec2 uv) {
	vec2 size = vec2(textureSize(alive_phase, 0));
	vec2 f = uv * size - 0.5;
	ivec2 i = ivec2(floor(f));
	vec2 w = fract(f);
	vec2 t00 = texelFetch(alive_phase, i, 0).gb;
	vec2 t10 = texelFetch(alive_phase, i + ivec2(1, 0), 0).gb;
	vec2 t01 = texelFetch(alive_phase, i + ivec2(0, 1), 0).gb;
	vec2 t11 = texelFetch(alive_phase, i + ivec2(1, 1), 0).gb;
	float ref = t00.x > 0.0 ? t00.y : (t10.x > 0.0 ? t10.y : (t01.x > 0.0 ? t01.y : t11.y));
	vec4 wt = vec4((1.0 - w.x) * (1.0 - w.y) * t00.x, w.x * (1.0 - w.y) * t10.x, (1.0 - w.x) * w.y * t01.x, w.x * w.y * t11.x) + 1e-5;
	vec4 v = vec4(t00.y, t10.y, t01.y, t11.y);
	v -= round(v - ref);
	return dot(wt, v) / dot(wt, vec4(1.0));
}

vec3 alive_print(vec2 uv, float t) {
	vec4 m = texture(alive_mask, uv);
	vec2 px = uv * ART;
	vec3 c;
	float wake = 0.0;
	if (m.a > 0.003) {
		// Ships: the hull (A = 1, its footprint) is read off along the ship's heading, so it steams ahead
		// along its lane from where it is printed to its reach ahead, fading out at the
		// lane's end and in again at its start, and rocks gently across it; where it is printed, the
		// paper beside it shows. Each ship keeps its own beat (from its heading). Astern: two thin wake
		// lines off the hull's sides, fading behind it.
		vec2 size = vec2(textureSize(alive_phase, 0));
		vec4 here = texelFetch(alive_phase, ivec2(uv * size), 0);
		float ang = (here.b - 0.5) * TAU;
		vec2 head = vec2(cos(ang), sin(ang));
		vec2 side = vec2(-head.y, head.x);
		float reach = 8.0 * round(ship_lane / 8.0 * (here.a > 0.75 ? (here.a - 0.8) / 0.2 : (here.a - 0.1) / 0.6));  // whole 8 px
		float run = fract(t / max(reach / ship_speed, 8.0) + here.b * 7.3);
		float show = smoothstep(0.0, 0.2, run) * (1.0 - smoothstep(0.8, 1.0, run));
		vec2 off = head * reach * run + side * ship_sway * sin(t * 1.1 + ang * 3.1);
		vec2 at = uv - off / ART;
		vec3 under;
		if (here.a > 0.75) {  // where the hull is printed: the paper either side of it, off the hull
			vec2 l = uv + side * 15.0 / ART;
			vec2 r = uv - side * 15.0 / ART;
			bool l_hull = texelFetch(alive_phase, ivec2(l * size), 0).a > 0.75;
			bool r_hull = texelFetch(alive_phase, ivec2(r * size), 0).a > 0.75;
			under = l_hull == r_hull ? 0.5 * (texture(sheet_tex, l).rgb + texture(sheet_tex, r).rgb) : texture(sheet_tex, l_hull ? r : l).rgb;
		} else {
			under = texture(sheet_tex, uv).rgb;
		}
		if (texelFetch(alive_phase, ivec2(at * size), 0).a > 0.75) {
			c = mix(under, texture(sheet_tex, at).rgb, show);
		} else {
			c = under;
			for (float k = 3.0; k <= 39.0; k += 3.0) {
				vec2 q = at + head * k / ART;
				vec2 spread = side * (2.0 + 0.12 * k) / ART;
				if (texelFetch(alive_phase, ivec2(q * size), 0).a > 0.75
						&& (texelFetch(alive_phase, ivec2((q + spread) * size), 0).a < 0.75
						|| texelFetch(alive_phase, ivec2((q - spread) * size), 0).a < 0.75)) {
					wake = max(wake, 1.0 - k / 42.0);
				}
			}
			wake *= show;
		}	} else {
		c = texture(sheet_tex, uv).rgb;
	}
	float paper = paper_light(c);
	// Sea: broken wave strokes, an engraver's hatching, lying wavy and drifting, gathered into slow
	// swell bands that roll across the sheet.
	if (m.r > 0.003) {
		vec2 drift = px + vec2(t * 20.0, 4.0 * sin(t * 0.7));
		float wave = drift.y + 6.0 * sin(drift.x * 0.012 + t * 0.5) + 3.0 * sin(drift.x * 0.033 - t * 0.8);
		float line = smoothstep(0.6, 0.9, 1.0 - abs(fract(wave / 24.0) - 0.5) * 2.0);
		float broken = smoothstep(0.42, 0.58, texture(grain_tex, drift * vec2(0.0011, 0.0042)).r);
		float band = sin(dot(px, vec2(0.0115, 0.0042)) - t * 0.8) * 0.5 + 0.5;
		float hatch = line * broken * mix(0.45, 1.0, band);
		c *= 1.0 - m.r * paper * (sea_ink * hatch + swell * (band - 0.5));
	}
	c *= 1.0 - paper * wake_ink * wake;
	// Rivers: little engraved dashes down the middle of the water, running to the coast.
	if (m.g > 0.003) {
		float along = fract(river_phase(uv) - t * river_speed);
		// One short engraved stroke per cycle down the middle of the water, soft at both ends.
		float dash = smoothstep(0.0, 0.06, along) * (1.0 - smoothstep(0.34, 0.42, along)) * (1.0 - smoothstep(0.14, 0.26, 1.0 - m.g));
		// The water's own faint print sits near paper_light's edge: a lower one keeps the stroke solid.
		float water = smoothstep(0.3, 0.45, dot(c, vec3(0.299, 0.587, 0.114)));
		c *= 1.0 - water * river_ink * dash;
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
