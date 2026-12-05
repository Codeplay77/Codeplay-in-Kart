shader_type spatial;
// Vulcão do horizonte: cor pelos vértices; o alfa do vértice marca os veios de lava que brilham.
render_mode cull_disabled;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	EMISSION = vec3(1.0, 0.3, 0.04) * COLOR.a * 3.5;
}
