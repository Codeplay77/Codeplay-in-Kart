shader_type spatial;
// Caixa de item: vidro holográfico com arestas brilhantes, faixa de varredura e cor que muda com o tempo.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform float energy = 2.2;

varying vec3 opos;

void vertex() {
	opos = VERTEX / 0.5; // cubo de lado 1 -> -1..1
}

void fragment() {
	vec3 a = abs(opos);
	float near_edge = step(0.9, a.x) + step(0.9, a.y) + step(0.9, a.z);
	float edge = step(1.5, near_edge); // perto de dois eixos ao mesmo tempo = aresta
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	float band = smoothstep(0.82, 1.0, sin(opos.y * 3.0 - TIME * 2.6) * 0.5 + 0.5);
	// Paleta cíclica (azul -> ciano -> magenta -> amarelo).
	vec3 hue = 0.5 + 0.5 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + TIME * 0.12 + opos.y * 0.08));
	hue = mix(hue, vec3(0.25, 0.65, 1.0), 0.45);
	ALBEDO = hue * energy * (0.35 + edge * 1.6 + fres * 1.1 + band * 0.7);
	ALPHA = clamp(0.14 + fres * 0.5 + edge * 0.8 + band * 0.22, 0.0, 0.95);
}
