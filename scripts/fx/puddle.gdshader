shader_type spatial;
// Mancha na pista. `shape` traz o relevo da borda em RG, a distância até a borda em B e, em A,
// o desenho interno (redemoinhos no líquido, rachaduras no gelo).
render_mode blend_mix, cull_back, depth_draw_never;

uniform sampler2D shape : filter_linear_mipmap, repeat_disable;
uniform int kind = 0; // 0 óleo, 1 água, 2 gelo

void fragment() {
	vec4 s = texture(shape, UV);
	float inside = smoothstep(0.02, 0.07, s.b);
	float rim = 1.0 - smoothstep(0.05, 0.3, s.b);
	vec2 bump = s.rg * 2.0 - 1.0;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	if (kind == 0) {
		// Película furta-cor: as faixas seguem o redemoinho e mudam com o ângulo de visão.
		float film = s.a * 2.6 + min(s.b, 0.3) * 1.2 + fres * 0.8 + TIME * 0.05;
		vec3 hue = 0.5 + 0.5 * cos(6.2831853 * (film + vec3(0.0, 0.33, 0.67)));
		hue = mix(vec3(0.42, 0.3, 0.62), hue, 0.45); // puxa para o violeta: óleo, não arco-íris
		float vein = pow(1.0 - abs(sin(s.a * 11.0 + min(s.b, 0.3) * 6.0)), 1.6);
		float sheen = vein * 0.4 * smoothstep(0.1, 0.35, s.b) + (1.0 - smoothstep(0.04, 0.13, s.b)) * 0.75;
		ALBEDO = mix(vec3(0.006, 0.005, 0.01), hue * 0.45, sheen);
		EMISSION = hue * 0.7 * sheen;
		ROUGHNESS = 0.4; // mais liso que isso, o sol baixo estoura em branco
		SPECULAR = 0.12;
		ALPHA = inside * 0.97;
	} else if (kind == 1) {
		vec2 w = UV * 34.0;
		bump += 0.22 * vec2(sin(w.x + s.a * 9.0 + TIME * 2.3), cos(w.y - s.a * 9.0 + TIME * 1.9));
		float caustic = pow(1.0 - abs(sin(s.a * 14.0 + TIME * 1.4)), 5.0);
		ALBEDO = mix(vec3(0.01, 0.12, 0.24), vec3(0.16, 0.55, 0.72), rim * rim * 0.8 + caustic * 0.3);
		EMISSION = vec3(0.1, 0.4, 0.5) * (caustic * 0.2 + rim * rim * 0.2);
		ROUGHNESS = 0.04;
		SPECULAR = 0.7;
		ALPHA = inside * (0.7 + 0.2 * rim);
	} else {
		float crack = s.a;
		bump += (crack - 0.5) * 0.15;
		ALBEDO = mix(vec3(0.08, 0.36, 0.62), vec3(0.8, 0.93, 1.0), clamp(rim * rim * 0.9 + crack * 0.8, 0.0, 1.0));
		EMISSION = vec3(0.05, 0.18, 0.28) * (0.2 + crack * 0.5);
		ROUGHNESS = mix(0.07, 0.5, clamp(rim + crack, 0.0, 1.0));
		SPECULAR = 0.7;
		ALPHA = inside * 0.95;
	}
	NORMAL_MAP = vec3(bump * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
}
