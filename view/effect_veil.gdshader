shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Between the fighters and the studio: darkness with speed lines behind a Super, and the hard
// black and white picture of a knock-out. Shown for a moment only.

/// Metres before the camera.
uniform float far = 3.0;
/// Where the lines come from, as a part of the picture.
uniform vec2 middle = vec2(0.5, 0.5);
uniform float wide = 1.78;
uniform float dark = 0.0;
uniform float lines = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.7, 0.3);
/// 1: white paper with black strokes, 2: the other way round.
uniform float impact = 0.0;
uniform float beat = 0.0;

void vertex() {
	vec4 deep = PROJECTION_MATRIX * vec4(0.0, 0.0, -far, 1.0);
	POSITION = vec4(VERTEX.xy * 2.0, deep.z / deep.w, 1.0);
}

void fragment() {
	vec2 at = (SCREEN_UV - middle) * vec2(wide, 1.0);
	float away = length(at);
	float turn = atan(at.y, at.x) * 14.0;
	float piece = floor(turn);
	float chance = fract(sin(piece * 91.7 + floor(beat) * 17.3) * 4375.5);
	float across = abs(fract(turn) - 0.5) * 2.0;
	float begin = 0.22 + chance * 0.45;
	float stroke = smoothstep(0.75, 0.25, across / clamp((away - begin) * 2.2, 0.02, 1.0)) * smoothstep(begin, begin + 0.12, away) * step(0.52, chance);
	if (impact > 0.5) {
		float ink = impact < 1.5 ? stroke : 1.0 - stroke;
		ALBEDO = mix(vec3(1.0, 0.97, 0.9), vec3(0.02, 0.0, 0.03), ink);
		ALPHA = 1.0;
	} else {
		float veil = dark * smoothstep(0.05, 0.75, away + 0.25);
		ALBEDO = tint * stroke * lines / max(veil + stroke * lines, 0.001);
		ALPHA = clamp(veil + stroke * lines, 0.0, 1.0);
	}
}
