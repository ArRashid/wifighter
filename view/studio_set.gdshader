shader_type spatial;
render_mode unshaded, shadows_disabled;
// The set: colour and light were computed in Blender, so this costs almost nothing.

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform float gain = 0.68;
uniform float alarm = 0.0;
uniform float flash = 0.0;
uniform float hush = 0.0;

varying float along;

void vertex() {
	along = VERTEX.x + VERTEX.y * 0.6;
}

void fragment() {
	vec3 color = texture(picture, UV).rgb * gain;
	// A soft sheet of light wanders over the wall.
	color *= 1.0 + 0.55 * smoothstep(1.7, 0.0, abs(mod(along - TIME * 1.5, 24.0) - 12.0));
	float grey = dot(color, vec3(0.3, 0.55, 0.15));
	float pulse = 0.6 + 0.4 * sin(TIME * 5.0);
	color = mix(color, grey * vec3(1.6, 0.36, 0.4), alarm * 0.55 * pulse);
	ALBEDO = color * (1.0 + flash * 0.9) * (1.0 - hush * 0.5);
}
