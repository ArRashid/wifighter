shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;
// Sound that can be seen: bent arcs of light running to the right.

uniform vec3 near_color : source_color = vec3(1.0, 0.85, 0.3);
uniform vec3 far_color : source_color = vec3(1.0, 0.3, 0.05);

void fragment() {
	// The mouth of the cone is at the left edge.
	vec2 p = vec2(UV.x, (UV.y - 0.5) * 1.5);
	float far = length(p);
	float turn = abs(atan(p.y, p.x));
	float shake = 0.012 * sin(turn * 26.0 + TIME * 40.0) + 0.008 * sin(turn * 57.0 - TIME * 61.0);
	float rings = fract((far + shake) * 5.0 - TIME * 5.0);
	float line = smoothstep(0.35, 0.75, rings) * smoothstep(1.0, 0.86, rings);
	float cone = smoothstep(0.72, 0.45, turn);
	float ends = smoothstep(0.12, 0.5, far) * smoothstep(1.0, 0.88, far);
	float front = exp(-pow((far - 0.88 + shake) * 26.0, 2.0));
	float light = (line * 0.75 + 0.13) * ends * cone + front * cone * 1.5;
	ALBEDO = mix(far_color, near_color, clamp(light, 0.0, 1.0)) * light * 1.5;
}
