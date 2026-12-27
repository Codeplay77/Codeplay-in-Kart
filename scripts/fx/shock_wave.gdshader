shader_type spatial;
// Onda de choque: no chão, frente fina e brilhante com raios correndo atrás; com `wall`, a cortina
// de energia que sobe da frente. `progress` vai de 0 a 1.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform vec3 color : source_color = vec3(0.55, 0.12, 1.0);
uniform float progress = 0.0;
uniform bool wall = false;

varying vec3 opos;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Ruído que fecha a volta: x repete a cada `wrap` células.
float noise(vec2 p, float wrap) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, wrap);
	float x1 = mod(i.x + 1.0, wrap);
	return mix(mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), f.x),
			mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), f.x), f.y);
}

void vertex() {
	opos = VERTEX;
}

void fragment() {
	float turn = atan(opos.z, opos.x) / 6.2831853 + 0.5;
	float life = 1.0 - progress * progress;
	float light;
	if (wall) {
		float h = opos.y + 0.5; // cilindro de altura 1
		float tongue = noise(vec2(turn * 48.0, h * 2.0 - TIME * 7.0), 48.0);
		light = smoothstep(h * 1.1, h * 1.1 + 0.35, tongue * 0.6 + 0.45) * (1.0 - h);
	} else {
		float r = length(UV - 0.5) * 2.0 / max(progress, 0.02); // 1 = frente da onda
		float front = smoothstep(0.9, 0.98, r) * (1.0 - smoothstep(0.985, 1.0, r));
		float trail = smoothstep(0.35, 1.0, r) * step(r, 1.0);
		float n = noise(vec2(turn * 36.0, r * 5.0 - TIME * 6.0), 36.0);
		float bolt = pow(1.0 - abs(n * 2.0 - 1.0), 10.0);
		light = front * 1.4 + trail * (0.28 + bolt * 1.1);
	}
	ALBEDO = mix(color, vec3(1.0, 0.85, 1.0), clamp(light - 0.35, 0.0, 1.0)) * (1.2 + light * 1.6);
	ALPHA = clamp(light * life, 0.0, 1.0);
}
