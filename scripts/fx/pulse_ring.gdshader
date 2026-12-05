shader_type spatial;
// Anel de luz que se expande pelo chão (pulso da mina). `progress` vai de 0 a 1 a cada pulso.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec3 color : source_color = vec3(1.0, 0.12, 0.05);
uniform float progress = 0.0;
uniform float intensity = 1.0;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.14, 0.0, abs(r - progress));
	float fade = (1.0 - progress) * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = color * 2.5;
	ALPHA = clamp(ring * fade * intensity, 0.0, 1.0);
}
