shader_type spatial;
// Asfalto: quebra a repetição da textura, faixa de borracha no meio e poeira perto das zebras.
// UV.x vai de 0 (borda esquerda) a u_width (borda direita); UV.y acompanha a pista.

uniform sampler2D road_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.82, 0.82, 0.86);
uniform vec3 edge_dust : source_color = vec3(0.55, 0.45, 0.32);
uniform float u_width = 2.0;
uniform float normal_depth = 1.0;
uniform float rubber = 0.22; // quanto a faixa do traçado escurece
uniform float grain_soften = 0.0; // 0..1: aproxima a textura da sua cor média (asfalto muito granulado)
uniform float roughness_mul = 1.0; // < 1 deixa o asfalto mais "molhado" (noite)

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// Segunda amostra girada 90° e em outra escala: a grade da repetição some.
	vec2 uv2 = vec2(UV.y, UV.x) * 0.37 + vec2(0.21, 0.53);
	float macro = vnoise(world_pos.xz * 0.025);
	float patches = vnoise(world_pos.xz * 0.12 + 7.0);
	vec3 alb = mix(texture(road_albedo, UV).rgb, texture(road_albedo, uv2).rgb, 0.35);
	alb = mix(alb, textureLod(road_albedo, UV, 7.0).rgb, grain_soften) * tint;
	alb *= mix(0.86, 1.08, macro);

	float across = clamp(UV.x / u_width, 0.0, 1.0);
	// Borracha: faixa central gasta, mais escura e lisa, em manchas ao longo da pista.
	float line = (1.0 - smoothstep(0.08, 0.2, abs(across - 0.5))) * mix(0.45, 1.0, patches);
	alb *= 1.0 - rubber * line;
	// Poeira do tema acumulada junto às zebras.
	float side = min(across, 1.0 - across) + (vnoise(world_pos.xz * 0.7) - 0.5) * 0.04;
	float dust = 1.0 - smoothstep(0.0, 0.09, side);
	alb = mix(alb, edge_dust, dust * 0.4);

	vec3 arm = texture(road_arm, UV).rgb;
	ALBEDO = alb;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = clamp(arm.g * roughness_mul * (1.0 - 0.18 * line) + dust * 0.15, 0.05, 1.0);
	METALLIC = 0.0;
	NORMAL_MAP = mix(texture(road_normal, UV).rgb, texture(road_normal, uv2).rgb, 0.35);
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - 0.4 * line);
}
