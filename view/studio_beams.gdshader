shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Beams of the lamps: flat pieces, because the camera always looks the same way.

uniform float power = 0.1;
uniform float alarm = 0.0;
uniform float flash = 0.0;
uniform float hush = 0.0;

void vertex() {
	// The far end swings a little.
	VERTEX.x += (1.0 - UV.y) * sin(TIME * 0.5 + COLOR.r * 40.0) * (0.35 + 0.5 * hush);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = UV.y;
	vec3 color = COLOR.g < 0.25 ? vec3(0.35, 0.5, 1.0) : vec3(0.85, 0.9, 1.0);
	color = mix(color, vec3(1.0, 0.12, 0.12), alarm * 0.8);
	ALBEDO = color * across * across * pow(along, 1.7) * power * (1.0 + flash * 2.0 + hush * 1.6);
}
