shader_type spatial;
render_mode unshaded, shadows_disabled;
// People in the background: painted light from above and a rim from behind, no real lights.

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform float gain = 1.0;
/// Metres the head moves, for people without a skeleton.
uniform float sway = 0.0;
uniform float alarm = 0.0;
uniform float flash = 0.0;
uniform float hush = 0.0;

varying vec3 shade;

void vertex() {
	float beat = TIME * 1.3 + MODEL_MATRIX[3].x;
	VERTEX.x += sin(beat) * sway * VERTEX.y;
	VERTEX.z += sin(beat * 0.7) * sway * 0.6 * VERTEX.y;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 side = normalize(vec3(-sign(MODEL_MATRIX[3].x + 0.01) * 0.35, 0.65, 0.68));
	shade = vec3(1.0, 0.95, 0.88) * (0.22 + 0.68 * pow(clamp(dot(n, side) * 0.5 + 0.5, 0.0, 1.0), 2.0));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float rim = pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 3.0) * clamp(n.y * 0.7 + 0.5, 0.0, 1.0);
	shade += mix(vec3(0.3, 0.45, 0.9), vec3(1.0, 0.1, 0.1), alarm) * rim;
}

void fragment() {
	vec3 color = texture(picture, UV).rgb;
	color = mix(vec3(dot(color, vec3(0.3, 0.55, 0.15))), color, 0.85);
	ALBEDO = color * shade * gain * (1.0 + flash * 0.5) * (1.0 - hush * 0.35);
}
