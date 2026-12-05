shader_type spatial;
// Halo aditivo em volta de esferas/objetos brilhantes (orbe, minas): mais forte na borda.
render_mode unshaded, blend_add, cull_back, depth_draw_never;

uniform vec3 color : source_color = vec3(0.1, 1.0, 0.9);
uniform float energy = 1.3;
uniform float power = 3.2;
uniform float flicker = 0.15;

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	float flick = 1.0 - flicker + flicker * sin(TIME * 23.0);
	ALBEDO = color * energy * flick;
	ALPHA = f;
}
