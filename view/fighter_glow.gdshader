shader_type spatial;
// Power: light that runs up the body, strongest at its edges. Drawn over the normal material.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.62, 0.12);

varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float wave = 0.65 + 0.35 * sin(height * 16.0 - TIME * 14.0);
	ALBEDO = color * edge * wave * (1.5 + 0.35 * sin(TIME * 22.0));
}
