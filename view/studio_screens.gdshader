shader_type spatial;
render_mode unshaded, shadows_disabled;
// All screens in one mesh. COLOR.r * 8: 0 main screen, 1 to 6 guests, 7 front of the desk.

uniform sampler2D guests : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D text : filter_linear_mipmap, repeat_disable;
uniform float power = 0.62;
uniform float alarm = 0.0;
uniform float flash = 0.0;
uniform float hush = 0.0;
/// Runs faster while the guests are excited.
uniform float guest_clock = 0.0;
uniform float headline = 0.0;
uniform float headline_age = 10.0;
uniform float loudest = 1.0;

varying flat float screen;

void vertex() {
	screen = floor(COLOR.r * 8.0 + 0.5);
}

vec2 words(vec2 at, vec4 frame) {
	vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
	return textureLod(text, frame.xy + clamp(at, 0.0, 1.0) * frame.zw, 0.0).rg * inside.x * inside.y;
}

vec3 cell(vec2 at, float number) {
	vec2 place = vec2(mod(number, 8.0), floor(number / 8.0));
	return textureLod(guests, (place + clamp(at, 0.012, 0.988)) / 8.0, 0.0).rgb;
}

const vec3 TEAL = vec3(0.02, 0.52, 0.5);
const vec3 GOLD = vec3(1.0, 0.5, 0.05);

/// The sign of KAL TAK: white letters, second colour gold.
vec3 sign_on(vec3 color, vec2 at, float bright) {
	vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
	vec3 ink = textureLod(text, clamp(at, 0.0, 1.0) * vec2(1.0, 0.25), 0.0).rgb * inside.x * inside.y;
	color = mix(color, vec3(0.0, 0.02, 0.03), ink.g * 0.6);
	color = mix(color, vec3(0.88, 0.9, 0.9) * bright, ink.r);
	return mix(color, GOLD * bright, ink.b);
}

vec3 main_screen(vec2 uv) {
	vec2 at = (uv - vec2(0.5, 0.42)) * vec2(2.7, 1.0);
	float far = length(at);
	float turn = atan(at.y, at.x);
	vec3 color = mix(vec3(0.015, 0.16, 0.17), vec3(0.05, 0.012, 0.09), smoothstep(0.1, 1.3, far));
	// Two wide ribbons of light flow through the picture.
	float wave = at.y + 0.16 * sin(at.x * 1.7 + TIME * 0.45) + 0.07 * sin(at.x * 3.9 - TIME * 0.7);
	color += vec3(0.0, 0.2, 0.19) * smoothstep(0.3, 0.0, abs(wave + 0.2)) * (0.6 + 0.4 * sin(at.x * 2.2 - TIME * 0.9));
	wave = at.y - 0.2 * sin(at.x * 1.2 - TIME * 0.33 + 1.0);
	color += vec3(0.13, 0.02, 0.17) * smoothstep(0.22, 0.0, abs(wave - 0.28));
	// The dial of a clock turns slowly behind the sign, its hand runs ahead.
	float marks = abs(fract((turn + TIME * 0.06) * 1.909859 * 5.0) - 0.5);
	float hours = abs(fract((turn + TIME * 0.06) * 1.909859) - 0.5);
	color += TEAL * 0.4 * smoothstep(0.16, 0.06, marks) * step(abs(far - 0.86), 0.035);
	color += GOLD * 0.3 * smoothstep(0.05, 0.02, hours) * step(abs(far - 0.84), 0.075);
	color += TEAL * 0.3 * smoothstep(0.012, 0.004, abs(far - 0.93));
	float hand = mod(turn - TIME * 0.5, 6.283185) / 6.283185;
	color += TEAL * 0.35 * pow(hand, 9.0) * smoothstep(0.93, 0.9, far) * smoothstep(0.1, 0.8, far);
	// Small squares rise like news coming in.
	vec2 grid = vec2(at.x * 9.0, at.y * 9.0 + TIME * 0.35);
	vec2 box = abs(fract(grid) - 0.5);
	float chance = fract(sin(dot(floor(grid), vec2(12.99, 78.23))) * 43758.5);
	color += TEAL * 0.22 * step(max(box.x, box.y), 0.09 + chance * 0.1) * step(0.8, chance);
	color = sign_on(color, (uv - vec2(0.08, 0.05)) / vec2(0.84, 0.56), 1.0);
	// The headline slides in on a golden band.
	float slide = 1.0 - exp(-headline_age * 7.0);
	if (uv.y > 0.68 && uv.y < 0.9) {
		float y = (uv.y - 0.68) / 0.22;
		vec3 band = mix(vec3(0.95, 0.5, 0.05), vec3(0.72, 0.29, 0.015), y);
		band += vec3(0.3, 0.22, 0.1) * smoothstep(0.03, 0.0, abs(fract(uv.x * 0.7 - TIME * 0.13 + y * 0.05) - 0.5) - 0.02) * 0.5;
		color = mix(color, band, step(uv.x, slide));
		vec2 line = words(vec2((uv.x - 0.04) / 0.92 + (1.0 - slide) * 0.6, y), vec4(0.0, 0.25 + headline * 0.0625, 1.0, 0.0625));
		color = mix(color, vec3(0.035, 0.012, 0.05), line.r * slide);
	}
	color += vec3(0.1, 0.75, 0.7) * smoothstep(0.012, 0.004, abs(uv.y - 0.675)) * 0.6;
	// LIVE with its blinking dot.
	vec2 live = words((uv - vec2(0.875, 0.05)) / vec2(0.1, 0.1), vec4(0.0, 0.9375, 0.25, 0.0625));
	color = mix(color, vec3(0.9), live.r);
	color += vec3(0.9, 0.02, 0.05) * step(length((uv - vec2(0.868, 0.1)) * vec2(2.7, 1.0)), 0.025) * step(0.4, fract(TIME * 0.8));
	return color;
}

vec3 guest(vec2 uv, float number) {
	float talks = 1.0 - step(0.35, hush);
	float time = guest_clock * (1.0 + 0.07 * number) + number * 2.7;
	float base = (number - 1.0) * 10.0;
	vec2 at = vec2(uv.x * 0.98 + 0.01, uv.y / 0.84);
	float now = mod(floor(time), 8.0);
	vec3 loud = mix(cell(at, base + now), cell(at, base + mod(now + 1.0, 8.0)), smoothstep(0.35, 1.0, fract(time)));
	vec3 quiet = cell(at, base + (fract(TIME * 0.4 + number * 0.31) > 0.93 ? 9.0 : 8.0));
	vec3 color = mix(quiet, loud, talks);
	color = mix(vec3(dot(color, vec3(0.3, 0.55, 0.15))), color, 0.72) * vec3(0.86, 0.9, 1.0) * 0.8;
	float speaks = step(abs(loudest - number), 0.1) * talks;
	if (uv.y > 0.84) {
		float y = (uv.y - 0.84) / 0.16;
		color = mix(vec3(0.015, 0.075, 0.085), vec3(0.62, 0.27, 0.02), speaks) * (1.15 - 0.4 * y);
		vec2 frame = vec2(mod(number - 1.0, 2.0) * 0.5, 0.75 + floor((number - 1.0) / 2.0) * 0.0625);
		color = mix(color, vec3(0.8, 0.82, 0.86), words(vec2((uv.x - 0.06) / 0.88, y), vec4(frame, 0.5, 0.0625)).r);
	}
	vec2 edge = min(uv, 1.0 - uv) * vec2(1.2, 1.0);
	float line = smoothstep(0.022, 0.012, min(edge.x, edge.y));
	return mix(color, mix(vec3(0.03, 0.22, 0.23), vec3(0.95, 0.46, 0.04), speaks), line);
}

void fragment() {
	vec3 color;
	if (screen < 0.5) {
		color = main_screen(UV);
	} else if (screen < 6.5) {
		color = guest(UV, screen);
	} else {
		color = mix(vec3(0.01, 0.13, 0.14), vec3(0.045, 0.015, 0.08), abs(UV.x - 0.5) * 2.0);
		color += vec3(0.0, 0.16, 0.15) * smoothstep(0.12, 0.0, abs(fract(UV.x * 0.5 + UV.y * 0.12 - TIME * 0.09) - 0.5));
		// Without the Hindi line, which would be too small here.
		color = UV.y < 0.88 ? sign_on(color, (UV - vec2(0.08, 0.14)) / vec2(0.84, 1.12), 0.6) : color;
	}
	float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
	color = mix(color, dot(color, vec3(0.4, 0.4, 0.2)) * vec3(1.7, 0.2, 0.22) + vec3(0.05, 0.0, 0.0), alarm * 0.45 * pulse);
	color += flash * vec3(0.5, 0.42, 0.4);
	ALBEDO = color * power * (1.0 - hush * (screen < 0.5 ? 0.15 : 0.5));
}
