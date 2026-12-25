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

vec3 main_screen(vec2 uv) {
	vec2 at = (uv - vec2(0.5, 0.42)) * vec2(2.7, 1.0);
	float far = length(at);
	float turn = atan(at.y, at.x);
	vec3 color = mix(vec3(0.25, 0.012, 0.03), vec3(0.035, 0.03, 0.12), smoothstep(0.1, 1.25, far));
	float rays = smoothstep(0.35, 0.65, sin(turn * 9.0 + TIME * 0.16));
	color *= 0.82 + 0.3 * rays * smoothstep(0.15, 0.9, far);
	// A turning globe of dots.
	float r = far / 0.46;
	if (r < 1.0) {
		vec3 ball = vec3(at / 0.46, sqrt(1.0 - r * r));
		vec2 map = vec2(atan(ball.x, ball.z) + TIME * 0.22, asin(ball.y)) * 7.0;
		vec2 dots = abs(fract(map) - 0.5);
		float land = step(0.05, sin(map.x * 0.42 + 1.3 * sin(map.y * 0.7)) * cos(map.y * 0.35 + 0.6));
		color += vec3(0.16, 0.03, 0.045) * land * smoothstep(0.42, 0.2, length(dots)) * ball.z;
		color += vec3(0.2, 0.04, 0.06) * smoothstep(0.75, 1.0, r);
	}
	vec2 logo = words((uv - vec2(0.08, 0.05)) / vec2(0.84, 0.56), vec4(0.0, 0.0, 1.0, 0.25));
	color = mix(color, vec3(0.01, 0.0, 0.03), logo.g * 0.6);
	color = mix(color, vec3(0.86, 0.87, 0.92), logo.r);
	// The headline slides in on a red band.
	float slide = 1.0 - exp(-headline_age * 7.0);
	if (uv.y > 0.68 && uv.y < 0.9) {
		float y = (uv.y - 0.68) / 0.22;
		vec3 band = mix(vec3(0.48, 0.015, 0.04), vec3(0.3, 0.0, 0.022), y);
		band += vec3(0.25, 0.1, 0.1) * smoothstep(0.03, 0.0, abs(fract(uv.x * 0.7 - TIME * 0.13 + y * 0.05) - 0.5) - 0.02) * 0.5;
		color = mix(color, band, step(uv.x, slide));
		vec2 line = words(vec2((uv.x - 0.04) / 0.92 + (1.0 - slide) * 0.6, y), vec4(0.0, 0.25 + headline * 0.0625, 1.0, 0.0625));
		color = mix(color, vec3(0.95, 0.93, 0.88), line.r * slide);
	}
	color += vec3(0.8, 0.6, 0.2) * smoothstep(0.012, 0.004, abs(uv.y - 0.675)) * 0.5;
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
		color = mix(vec3(0.03, 0.045, 0.13), vec3(0.42, 0.015, 0.04), speaks) * (1.15 - 0.4 * y);
		vec2 frame = vec2(mod(number - 1.0, 2.0) * 0.5, 0.75 + floor((number - 1.0) / 2.0) * 0.0625);
		color = mix(color, vec3(0.8, 0.82, 0.86), words(vec2((uv.x - 0.06) / 0.88, y), vec4(frame, 0.5, 0.0625)).r);
	}
	vec2 edge = min(uv, 1.0 - uv) * vec2(1.2, 1.0);
	float line = smoothstep(0.022, 0.012, min(edge.x, edge.y));
	return mix(color, mix(vec3(0.09, 0.14, 0.32), vec3(0.75, 0.04, 0.07), speaks), line);
}

void fragment() {
	vec3 color;
	if (screen < 0.5) {
		color = main_screen(UV);
	} else if (screen < 6.5) {
		color = guest(UV, screen);
	} else {
		vec2 logo = words((UV - vec2(0.1, 0.06)) / vec2(0.8, 1.2), vec4(0.0, 0.0, 1.0, 0.25));
		color = mix(vec3(0.16, 0.012, 0.03), vec3(0.03, 0.03, 0.09), abs(UV.x - 0.5) * 2.0);
		color = mix(color, vec3(0.5, 0.5, 0.56), logo.r * step(UV.y, 0.84));
	}
	float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
	color = mix(color, dot(color, vec3(0.4, 0.4, 0.2)) * vec3(1.7, 0.2, 0.22) + vec3(0.05, 0.0, 0.0), alarm * 0.45 * pulse);
	color += flash * vec3(0.5, 0.42, 0.4);
	ALBEDO = color * power * (1.0 - hush * (screen < 0.5 ? 0.15 : 0.5));
}
