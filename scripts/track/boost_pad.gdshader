shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;
// PlaneMesh: UV.y cresce para +Z local e a pista anda para -Z, então a ponta das setas fica em UV.y menor.

uniform vec4 color_a : source_color = vec4(1.0, 0.55, 0.05, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.95, 0.3, 1.0);
uniform float speed = 1.6;
uniform float glow = 3.4;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float y = fract(uv.y * 3.0 + TIME * speed);
	float x = abs(uv.x - 0.5);
	float chevron = step(fract(y - x * 1.2), 0.45);
	float border = step(0.44, x);
	vec3 c = mix(color_a.rgb, color_b.rgb, chevron);
	c = mix(c, vec3(0.05), border * 0.85);
	// Onda de brilho correndo pela faixa e brilho pulsando nas bordas.
	float sweep = smoothstep(0.55, 0.0, abs(fract(uv.y * 1.2 + TIME * 0.9) - 0.5));
	float pulse = 0.5 + 0.5 * sin(TIME * 7.0 - uv.y * 9.0);
	float edge = border * (0.35 + 0.65 * pulse);
	// Brilhos cintilando sobre as setas.
	vec2 cell = floor(uv * vec2(14.0, 20.0));
	float twinkle = step(0.93, hash(cell + floor(TIME * 6.0))) * chevron;
	float lum = mix(1.0, glow, chevron * (1.0 - border)) * (1.0 + sweep * 0.5);
	ALBEDO = c * lum + c * edge * 1.8 + vec3(twinkle) * 2.0;
	ALPHA = 1.0;
}
