shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;
// Air behind something quick: bright in front (right), thin at the back.

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform float power = 1.0;

void fragment() {
	float side = abs(UV.y - 0.5) * 2.0;
	float along = UV.x;
	float body = smoothstep(along, along * 0.1, side) * along * along * smoothstep(1.0, 0.86, along);
	float lines = 0.7 + 0.3 * sin(UV.y * 34.0) * sin(along * 11.0 - TIME * 30.0);
	ALBEDO = tint.rgb * body * lines * power;
}
