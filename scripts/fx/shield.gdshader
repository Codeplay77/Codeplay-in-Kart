shader_type spatial;
// Escudo de energia: domo com favos, borda acesa e uma faixa de luz que sobe. Some perto do chão.
render_mode unshaded, blend_mix, cull_back, depth_draw_never;

uniform vec3 color : source_color = vec3(0.12, 0.5, 1.0);

varying float height; // -1 (embaixo) a 1 (topo)

// Distância até a borda do favo mais próximo (0 = na borda).
float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p + s * 0.5, s) - s * 0.5;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return 0.5 - max(g.x, dot(g, s * 0.5));
}

void vertex() {
	height = normalize(VERTEX).y;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - facing, 2.5);
	// Favos no espaço da câmera: não se espremem no polo da esfera, que a câmera vê de cima.
	float cell = 1.0 - smoothstep(0.02, 0.09, hex_edge(NORMAL.xy * (1.0 + 0.5 * fres) * 4.5));
	float band = smoothstep(0.8, 1.0, sin(height * 3.0 - TIME * 4.0));
	float light = fres * 1.5 + cell * (0.07 + 0.8 * fres + 0.4 * band) + band * 0.06;
	ALBEDO = mix(color, vec3(0.75, 0.95, 1.0), clamp(light * 0.6, 0.0, 1.0)) * (1.0 + light);
	ALPHA = clamp(0.03 + light * 0.75, 0.0, 0.9) * smoothstep(-0.75, -0.1, height);
}
