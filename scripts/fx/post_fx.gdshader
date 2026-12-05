shader_type canvas_item;
// Pós-processamento leve de tela cheia: vinheta, aberração cromática nas bordas e
// desfoque radial que cresce com o turbo/velocidade (o centro da imagem fica nítido).
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float boost = 0.0;
uniform float speed = 0.0;
uniform float vignette = 0.3;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float r2 = dot(d * vec2(1.0, 0.8), d * vec2(1.0, 0.8));
	float amt = boost * 0.6 + speed * 0.12;
	// O desfoque só aparece longe do centro: o kart e a pista à frente continuam nítidos.
	float mask = smoothstep(0.04, 0.3, r2);
	float ca = (0.0008 + amt * 0.0016) * r2 * 4.0;
	vec3 col;
	if (amt < 0.01) {
		col = vec3(texture(screen_tex, uv - d * ca).r, texture(screen_tex, uv).g, texture(screen_tex, uv + d * ca).b);
	} else {
		col = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float s = 1.0 - amt * 0.05 * mask * float(i) / 7.0;
			vec2 suv = 0.5 + d * s;
			col += vec3(texture(screen_tex, suv - d * ca).r, texture(screen_tex, suv).g, texture(screen_tex, suv + d * ca).b);
		}
		col /= 8.0;
	}
	float v = smoothstep(0.12, 0.62, r2);
	col *= 1.0 - v * (vignette + boost * 0.1);
	COLOR = vec4(col, 1.0);
}
