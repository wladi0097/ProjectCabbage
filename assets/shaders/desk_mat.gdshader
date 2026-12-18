shader_type spatial;
// The cabbage mat (table_mat): the leather texture set as a plain PBR material, its leather (not the
// metal corner caps) dyed by rank (DeskMat). `sage` is the texture's own average leather colour; the
// leather is scaled per channel from it to the dye, so the grain stays. A promotion soaks dye_to in
// over dye_from as `progress` runs 0 to 1: an uneven front spreads from soak_from (world xz, the
// mat's front-left corner) to the far corner (soak_span m), with a faint sheen on the front.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sage : source_color = vec3(0.1345, 0.1745, 0.1604);
uniform vec3 dye_from : source_color = vec3(0.1345, 0.1745, 0.1604);
uniform vec3 dye_to : source_color = vec3(0.1345, 0.1745, 0.1604);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 soak_from = vec2(-0.45, 1.1);
uniform float soak_span = 2.86;
// The front's width (in soak_span) and how much it brightens the leather mid-soak.
uniform float soft = 0.035;
uniform float sheen = 0.5;

varying vec2 world_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec4 orm = texture(orm_tex, UV);
	float leather = 1.0 - orm.b;
	vec3 base = texture(albedo_tex, UV).rgb;
	float d = distance(world_xz, soak_from) / soak_span
			+ (noise(world_xz * 4.0) - 0.5) * 0.2 + (noise(world_xz * 13.0) - 0.5) * 0.07;
	float edge = mix(-soft - 0.15, 1.0 + soft + 0.15, progress);
	float soaked = 1.0 - smoothstep(edge - soft, edge + soft, d);
	vec3 dye = mix(dye_from, dye_to, soaked);
	float front = (1.0 - smoothstep(0.0, soft * 3.0, abs(d - edge))) * sin(PI * progress) * leather;
	ALBEDO = mix(base, base * dye / sage, leather) * (1.0 + front * sheen);
	METALLIC = orm.b;
	ROUGHNESS = orm.g;
	AO = orm.r;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
