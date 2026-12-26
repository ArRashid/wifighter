shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_test_disabled;
// A star of light with four rays that turns slowly. Always faces the camera.

uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform float turn = 0.0;

void vertex() {
	vec3 middle = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	float c = cos(turn);
	float s = sin(turn);
	POSITION = PROJECTION_MATRIX * vec4(middle + vec3(mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * size, 0.0), 1.0);
}

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float rays = max(0.0, 1.0 - p.x) * 0.035 / (p.y + 0.02) * step(p.x, 1.0) + max(0.0, 1.0 - p.y) * 0.035 / (p.x + 0.02);
	float far = length(p);
	float light = clamp(rays * smoothstep(1.0, 0.1, far) + exp(-far * far * 30.0), 0.0, 2.0) - 0.02;
	ALBEDO = tint.rgb * max(light, 0.0) * 1.6;
}
