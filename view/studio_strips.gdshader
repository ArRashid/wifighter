shader_type spatial;
render_mode unshaded, shadows_disabled;
// Light strips, lamp lenses and alarm lamps. Red: colour kind, green: what it is.

uniform float alarm = 0.0;
uniform float flash = 0.0;
uniform float hush = 0.0;

void fragment() {
	vec3 teal = vec3(0.03, 0.66, 0.62);
	vec3 red = vec3(0.95, 0.05, 0.08);
	vec3 gold = vec3(1.0, 0.47, 0.05);
	vec3 white = vec3(0.92, 0.95, 0.92);
	vec3 color = COLOR.r < 0.25 ? teal : (COLOR.r < 0.75 ? gold : white);
	float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
	float power = COLOR.r > 0.25 && COLOR.r < 0.75 ? 0.75 : 1.05;
	if (COLOR.g > 0.8) {
		power = 2.0;
		color = mix(color, vec3(1.0, 0.95, 0.86), 0.5);
	} else if (COLOR.g > 0.4) {
		color = red;
		power = 0.12 + alarm * 2.4 * pulse;
	} else if (COLOR.g > 0.1) {
		color = red;
		power = 1.6;
	} else {
		// A brighter spot runs along the strip.
		power *= 0.62 + 0.55 * smoothstep(0.9, 1.0, sin(UV.x * 12.0 - TIME * 1.7));
		color = mix(color, red, alarm * 0.85);
		power *= mix(1.0, 0.45 + pulse, alarm);
	}
	ALBEDO = color * power * (1.0 + flash) * (1.0 - hush * 0.55);
}
