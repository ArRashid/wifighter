shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Warm light with slow broad rays behind somebody who admires himself. Always faces the camera.

uniform float light = 1.0;
uniform float turn = 0.0;

void vertex() {
	vec3 middle = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	POSITION = PROJECTION_MATRIX * vec4(middle + vec3(VERTEX.xy * length(MODEL_MATRIX[1].xyz), 0.0), 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p);
	float way = atan(p.y, p.x) + turn;
	float rays = smoothstep(-0.2, 0.9, sin(way * 14.0)) * 0.6 + smoothstep(0.0, 1.0, sin(way * 9.0 - turn * 3.0)) * 0.4;
	float body = smoothstep(1.0, 0.15, far);
	ALBEDO = mix(vec3(1.0, 0.50, 0.12), vec3(1.0, 0.84, 0.45), body) * body * (0.20 + 0.45 * rays) * light;
}
