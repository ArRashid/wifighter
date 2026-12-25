shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, cull_disabled, shadows_disabled;
// A short star of light where a blow lands, or a round shield for a block.

uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.15);
uniform float age = 0.0; // 0 to 1
uniform float seed = 0.0;
uniform bool shield = false;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float far = length(p);
	float turn = atan(p.y, p.x);
	float fade = 1.0 - age;
	float light;
	if (shield) {
		float edge = mix(0.35, 0.85, sqrt(age));
		light = exp(-pow((far - edge) * 11.0, 2.0)) + 0.25 * smoothstep(edge, 0.0, far) * fade;
	} else {
		float rays = pow(abs(sin(turn * 4.0 + seed)), 9.0) + 0.7 * pow(abs(sin(turn * 7.0 - seed * 2.3)), 14.0);
		float reach = mix(0.35, 0.95, sqrt(age)) * (0.35 + 0.65 * min(rays, 1.0));
		light = smoothstep(reach, reach * 0.25, far) + 1.6 * exp(-far * far * 22.0);
	}
	light *= fade * fade * smoothstep(1.0, 0.8, far);
	ALBEDO = mix(tint, vec3(1.0), clamp(light - 0.7, 0.0, 1.0)) * light * 1.7;
}
