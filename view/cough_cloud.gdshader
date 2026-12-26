shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Balls of a cloud: soft, lumpy, light from above, each turning on its own.

uniform float ticks = 0.0;
uniform float seen = 1.0;
uniform float spread = 1.0;
uniform vec3 light : source_color = vec3(0.86, 0.95, 0.48);
uniform vec3 dark : source_color = vec3(0.27, 0.40, 0.10);

varying flat vec4 own;

void vertex() {
	own = INSTANCE_CUSTOM;
	vec3 place = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 heart = NODE_POSITION_WORLD;
	float t = ticks * 0.045 + own.x * 6.28;
	place = heart + (place - heart) * spread + vec3(cos(t), sin(t * 1.3), sin(t)) * 0.05 * spread;
	float size = length(MODEL_MATRIX[1].xyz) * (1.0 + 0.10 * sin(t * 2.1)) * (0.45 + 0.55 * spread);
	float turn = (own.y - 0.5) * ticks * 0.05 + own.y * 6.28;
	vec2 p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	POSITION = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(place, 1.0)).xyz + vec3(p * size, 0.0), 1.0);
}

void fragment() {
	vec2 p = UV - 0.5;
	float around = atan(p.y, p.x);
	float far = length(p) * 2.0;
	// Lumps at the edge, curls inside.
	float lumps = 0.10 * sin(around * 5.0 + own.x * 20.0) + 0.06 * sin(around * 9.0 - own.y * 30.0 + ticks * 0.03);
	float body = smoothstep(1.0, 0.25, far + lumps);
	float curl = 0.5 + 0.5 * sin(far * 9.0 + around * 2.0 + own.x * 12.0 - ticks * 0.06);
	float bright = clamp(own.z * 0.75 + 0.25 * curl + 0.12, 0.0, 1.0);
	ALBEDO = mix(dark, light, bright);
	ALPHA = body * (0.34 + 0.16 * curl) * seen;
}
