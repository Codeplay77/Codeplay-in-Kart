shader_type spatial;
// Faísca em risco: o quad se estica no eixo Y da partícula (alinhado à velocidade) e gira em volta dele para a câmera.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D dot_tex : source_color, filter_linear;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 side = normalize(cross(axis, to_cam) + vec3(1e-5)) * length(MODEL_MATRIX[0].xyz);
	vec3 world = origin + side * VERTEX.x + axis * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	ALBEDO = COLOR.rgb * texture(dot_tex, UV).a * COLOR.a * 1.6;
}
