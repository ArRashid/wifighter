shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// A shell of pressed air: bright where one looks along it, with rings that run outwards. Its axis is z, its edge is at UV.y = 0.

uniform vec4 tint : source_color = vec4(0.62, 0.86, 1.0, 1.0);
uniform float power = 1.0;
uniform float ticks = 0.0;

varying float rim;

void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.7);
	float far = UV.y;
	float rings = 0.5 + 0.5 * sin(far * 34.0 - ticks * 0.9);
	float border = smoothstep(0.80, 0.97, far) * smoothstep(1.0, 0.985, far);
	float light = edge * (0.55 + 0.45 * rings) + border * 0.9 + 0.05 * rings;
	ALBEDO = tint.rgb * light * power;
}
