shader_type spatial;
// Núcleo de plasma da Orbe: ruído 3D fluindo em espaço de objeto, veios elétricos e borda (fresnel).
// Sem iluminação: as cores passam de 1.0 (HDR) para alimentar o bloom do WorldEnvironment.
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 core_color : source_color = vec3(0.45, 1.0, 1.0);
uniform vec3 mid_color : source_color = vec3(0.1, 1.0, 0.85);
uniform vec3 edge_color : source_color = vec3(0.0, 0.3, 1.0);
uniform float energy = 1.5;
uniform float flow_speed = 2.2;

varying vec3 opos;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += vnoise(p) * a;
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	opos = VERTEX;
	// A superfície "ferve" levemente.
	VERTEX += NORMAL * (vnoise(VERTEX * 8.0 + TIME * 3.0) - 0.5) * 0.06;
}

void fragment() {
	vec3 p = opos * 5.0;
	float t = TIME * flow_speed;
	float n1 = fbm(p + vec3(0.0, t, t * 0.4));
	float n2 = fbm(p * 1.6 - vec3(t * 0.6, 0.0, t) + n1 * 1.5);
	float veins = pow(1.0 - abs(n2 * 2.0 - 1.0), 4.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 base = mix(edge_color, mid_color, smoothstep(0.25, 0.75, n1));
	vec3 col = base * (0.55 + fres * 1.4) + core_color * veins * 0.8;
	float pulse = 0.9 + 0.1 * sin(TIME * 14.0);
	ALBEDO = col * energy * pulse;
}
