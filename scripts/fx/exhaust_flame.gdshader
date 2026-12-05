shader_type spatial;
// Chama do turbo: cone aditivo preso ao escapamento. t = 0 no bocal, 1 na ponta.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float height = 1.0; // altura do CylinderMesh
uniform float energy = 1.7;
uniform float scroll = 9.0;

varying float t;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	t = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
	// Ondula a chama pra fora conforme se afasta do bocal.
	float w = noise(vec3(VERTEX.xz * 6.0, VERTEX.y * 4.0 - TIME * scroll)) - 0.5;
	VERTEX.xz *= 1.0 + w * 0.8 * t;
}

void fragment() {
	float n = noise(vec3(UV.x * 8.0, t * 5.0 - TIME * scroll, TIME * 2.0));
	n = 0.6 * n + 0.4 * noise(vec3(UV.x * 17.0, t * 11.0 - TIME * scroll * 1.6, 3.0));
	// Borda do cone some, centro fica forte; a ponta se rasga com o ruído.
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float body = smoothstep(1.0, 0.25, t + n * 0.45);
	vec3 col = mix(vec3(1.0, 0.85, 0.45), vec3(1.0, 0.5, 0.06), smoothstep(0.0, 0.2, t));
	col = mix(col, vec3(0.9, 0.15, 0.02), smoothstep(0.35, 0.9, t));
	float flick = 0.85 + 0.15 * sin(TIME * 41.0 + n * 6.0);
	ALBEDO = col * energy * flick * body * edge;
}
