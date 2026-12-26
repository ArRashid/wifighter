shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;
// A line of lightning: white in the middle, blue light around it.

uniform vec3 heart : source_color = vec3(0.92, 0.97, 1.0);
uniform vec3 halo : source_color = vec3(0.22, 0.48, 1.0);

void fragment() {
	float side = abs(UV.x - 0.5) * 2.0;
	float core = smoothstep(0.42, 0.18, side);
	float around = pow(1.0 - side, 2.0);
	ALBEDO = heart * core * 2.2 + halo * around * 1.5;
}
