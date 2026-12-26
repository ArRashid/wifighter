shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, cull_disabled, shadows_disabled;
// Where a blow lands. One flat piece for everything: a star, rings, a slash of the leg or a jet upward.

uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.15);
uniform float age = 0.0; // 0 to 1
uniform float seed = 0.0;
/// 0 light, 1 kick, 2 launch, 3 heavy, 4 block, 5 counter. As HitFlash.Kind.
uniform int kind = 0;
uniform float way = 1.0;

float ring(float far, float at, float thin) {
	float off = (far - at) * thin;
	return exp(-off * off);
}

float star(vec2 p, float rays, float sharp, float size) {
	float ray = pow(abs(sin(atan(p.y, p.x) * rays + seed)), sharp);
	float reach = size * (0.35 + 0.65 * ray);
	float far = length(p);
	return smoothstep(reach, reach * 0.25, far) + 1.5 * exp(-far * far * 24.0 / size);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= way;
	float far = length(p);
	float fade = 1.0 - age;
	float open = sqrt(age);
	float light;
	if (kind == 0) {
		light = star(p, 2.0, 10.0, mix(0.4, 0.85, open));
	} else if (kind == 1) {
		// The leg draws a crescent through the star.
		vec2 c = p + vec2(0.55, -0.1);
		float bow = ring(length(c), 0.72, 9.0) * smoothstep(1.5, 0.2, abs(atan(c.y, c.x) - mix(-0.7, 0.35, open)));
		light = star(p, 3.0, 9.0, mix(0.35, 0.75, open)) + bow * 1.1;
	} else if (kind == 2) {
		float jet = exp(-abs(p.x) * mix(7.0, 16.0, age)) * smoothstep(-0.55, 0.0, p.y * -1.0) * smoothstep(1.0, 0.1, abs(p.y));
		float lines = pow(abs(sin(p.x * 26.0 + seed)), 6.0) * smoothstep(0.55, 0.1, abs(p.x)) * smoothstep(1.0, 0.0, abs(-p.y - open * 0.7));
		light = star(p, 2.5, 12.0, mix(0.35, 0.7, open)) + jet * 1.2 + lines * 0.8;
	} else if (kind == 3) {
		light = star(p, 4.0, 9.0, mix(0.4, 0.95, open)) + 0.5 * star(p, 6.5, 14.0, mix(0.3, 0.8, open)) + ring(far, mix(0.15, 0.92, open), 17.0) * 0.6;
	} else if (kind == 4) {
		// A shield with six corners.
		float turn = mod(atan(p.y, p.x), 1.0471976) - 0.5235988;
		float edge = far * cos(turn) * 1.12;
		float at = mix(0.4, 0.8, open);
		light = ring(edge, at, 13.0) + 0.45 * ring(edge, at * 0.62, 16.0) + 0.22 * smoothstep(at, 0.0, edge);
	} else {
		light = star(p, 2.0, 16.0, mix(0.5, 0.98, open)) + ring(far, mix(0.2, 0.85, open), 12.0) + ring(far, mix(0.85, 0.3, open), 16.0) * 0.7;
	}
	light *= fade * fade * smoothstep(1.0, 0.8, far);
	ALBEDO = mix(tint, vec3(1.0), clamp(light - 0.7, 0.0, 1.0)) * light * 1.7;
}
