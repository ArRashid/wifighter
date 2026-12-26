shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Polished floor. The set's reflection is a small blurred picture placed where the ray would
// meet the back wall; the fighters' comes from a small mirrored camera.

uniform sampler2D light_map : source_color, filter_linear, repeat_disable;
uniform sampler2D backdrop : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
uniform float use_mirror = 0.0;
uniform float alarm = 0.0;
uniform float flash = 0.0;
uniform float hush = 0.0;
/// The part of the backdrop picture: left, width, height and distance in metres.
uniform vec4 backdrop_place = vec4(-14.0, 28.0, 7.0, -6.6);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line(float value, float width, float soft) {
	return 1.0 - smoothstep(width, width + soft, abs(value));
}

void fragment() {
	vec2 at = place.xz - vec2(0.0, -0.4);
	float far = length(at * vec2(0.62, 1.0));
	float soft = 0.004 + length(place - CAMERA_POSITION_WORLD) * 0.0016;
	// Tiles, a darker ring and two thin inlaid lines.
	vec2 tile = abs(fract(vec2(at.x, at.y) / vec2(1.6, 1.6) + 0.5) - 0.5) * 1.6;
	float seam = 1.0 - smoothstep(0.004, 0.004 + soft * 1.6, min(tile.x, tile.y));
	vec3 stone = vec3(0.07, 0.064, 0.104);
	stone = mix(stone, vec3(0.028, 0.036, 0.056), smoothstep(3.0, 3.0 + soft, far));
	stone = mix(stone, vec3(0.056, 0.05, 0.086), smoothstep(3.7, 3.7 + soft, far));
	stone *= 1.0 - seam * 0.35;
	float inlay = line(far - 3.0, 0.018, soft) + line(far - 3.7, 0.012, soft);
	// Twelve marks make the ring a clock.
	float hour = abs(fract(atan(at.y, at.x * 0.62) * 1.909859 + 0.5) - 0.5);
	float mark = (1.0 - smoothstep(0.022, 0.03 + soft, hour)) * step(abs(far - 3.35), 0.24);
	vec3 light = texture(light_map, UV).rgb * 2.0;
	// Soft contact shadows of the people at the cameras.
	vec2 man = (vec2(abs(place.x), place.z) - vec2(6.6, -3.15)) / vec2(0.55, 0.4);
	light *= 1.0 - 0.6 * exp(-dot(man, man));

	vec3 view = normalize(place - CAMERA_POSITION_WORLD);
	vec3 ray = vec3(view.x, -view.y, view.z);
	float way = (backdrop_place.w - place.z) / min(ray.z, -0.05);
	vec3 meets = place + ray * max(way, 0.0);
	vec2 wall = vec2((meets.x - backdrop_place.x) / backdrop_place.y, 1.0 - meets.y / backdrop_place.z);
	vec3 glare = textureLod(backdrop, wall, 1.0 + clamp(way * 0.13, 0.0, 2.2)).rgb;
	float shine = mix(0.22, 0.8, pow(1.0 - clamp(ray.y, 0.0, 1.0), 4.0)) * (1.0 - seam * 0.6);
	glare *= 1.0 + flash * 0.8;
	glare = mix(glare, dot(glare, vec3(0.4)) * vec3(1.7, 0.3, 0.35), alarm * 0.5);
	if (use_mirror > 0.5) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
		// More blur further from the feet, mostly along the ray.
		float spread = 0.6 + clamp(place.z, 0.0, 4.0) * 0.9;
		vec4 body = vec4(0.0);
		for (int k = 0; k < 6; k++) {
			float step_k = float(k) - 2.5;
			body += texture(mirror, uv + vec2((float(k & 1) - 0.5) * 0.0024, step_k * 0.0021) * spread);
		}
		body /= 6.0;
		glare = glare * (1.0 - body.a) + body.rgb * 0.75;
	}
	ALBEDO = stone;
	vec3 glow = mix(vec3(0.02, 0.62, 0.58), vec3(0.9, 0.05, 0.08), alarm) * inlay * 0.4;
	glow += mix(vec3(0.9, 0.42, 0.04), vec3(0.9, 0.05, 0.08), alarm) * mark * 0.3;
	// Two spots of light sweep over the stage, out of step.
	vec2 spot = vec2(sin(TIME * 0.37) * 5.0, -0.9 + 0.5 * sin(TIME * 0.51));
	vec2 other = vec2(sin(TIME * 0.29 + 2.4) * 5.5, -1.3 + 0.5 * cos(TIME * 0.43));
	glow += stone * (vec3(0.1, 1.5, 1.4) * exp(-dot((place.xz - spot) * vec2(0.9, 1.6), (place.xz - spot) * vec2(0.9, 1.6)))
			+ vec3(1.7, 0.9, 0.25) * exp(-dot((place.xz - other) * vec2(0.9, 1.6), (place.xz - other) * vec2(0.9, 1.6)))) * (1.0 - alarm * 0.7);
	EMISSION = (stone * light * 0.4 * (1.0 - hush * 0.35) + glare * shine + glow);
}

void light() {
	// Only the key light arrives here; it draws the fighters' shadows.
	DIFFUSE_LIGHT += ATTENUATION * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * LIGHT_COLOR / PI;
}
