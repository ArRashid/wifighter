shader_type spatial;
// The people of the Dandi March: one mesh, one draw call. Every point follows up to four bones,
// whose movements come from a picture: bones along x (three pixels each), time along y, a walk above a run.
render_mode cull_disabled, specular_disabled;

const float FRAMES = 32.0;
const float ROWS = 66.0;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D moves : filter_linear, repeat_disable;
// Of every person: place along and across the way, step in the cycle, how far it can be seen (0 to 1).
uniform vec4 people[10];
uniform float run = 0.0;
uniform float wind = 0.0;
uniform vec3 haze : source_color = vec3(1.0, 0.86, 0.62);
varying float seen;

mat4 bone(float column, float row) {
	float wide = 1.0 / float(textureSize(moves, 0).x);
	float x = (column * 3.0 + 0.5) * wide;
	return mat4(textureLod(moves, vec2(x, row), 0.0), textureLod(moves, vec2(x + wide, row), 0.0),
			textureLod(moves, vec2(x + 2.0 * wide, row), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

mat4 body(vec4 bones, vec4 weights, float gait, float at) {
	float row = (gait * (FRAMES + 1.0) + at * FRAMES + 0.5) / ROWS;
	mat4 all = bone(bones.x, row) * weights.x;
	if (weights.y > 0.004) all += bone(bones.y, row) * weights.y;
	if (weights.z > 0.004) all += bone(bones.z, row) * weights.z;
	if (weights.w > 0.004) all += bone(bones.w, row) * weights.w;
	return all;
}

void vertex() {
	vec4 me = people[int(CUSTOM2.x * 255.0 + 0.5)];
	seen = me.w;
	float at = fract(me.z);
	vec4 bones = floor(CUSTOM0 * 255.0 + 0.5);
	vec4 weights = CUSTOM1 / dot(CUSTOM1, vec4(1.0));
	mat4 all = run < 0.99 ? body(bones, weights, 0.0, at) : body(bones, weights, 1.0, at);
	if (run > 0.01 && run < 0.99) all = all * (1.0 - run) + body(bones, weights, 1.0, at) * run;
	// The table holds rows, so the point stands on the left.
	vec3 place = (vec4(VERTEX, 1.0) * all).xyz;
	vec3 normal = normalize((vec4(NORMAL, 0.0) * all).xyz);
	float loose = CUSTOM2.z;
	if (CUSTOM2.y > 0.002) {
		float wave = loose * 7.0 - wind * 11.0;
		place += normal * sin(wave) * 0.075 * loose;
		place.y -= loose * loose * 0.06;
		normal = normalize(normal + vec3(cos(wave) * 0.55 * loose, 0.0, 0.0));
	} else {
		float flap = sin(wind * 13.0 + me.z * 6.3 + place.y * 5.0 + place.z * 9.0);
		place.x -= loose * loose * (0.02 + 0.045 * run + 0.014 * flap);
		place.z += loose * loose * 0.010 * flap;
	}
	VERTEX = place + vec3(me.x, 0.0, me.y);
	NORMAL = normal;
}

void fragment() {
	if (seen < 0.99) {
		// Coming and going: a fine grid of holes that closes, no sorting and no blending.
		vec2 spot = floor(FRAGCOORD.xy);
		if (fract(52.9829189 * fract(dot(spot, vec2(0.06711056, 0.00583715)))) >= seen) discard;
	}
	vec3 color = texture(picture, UV).rgb;
	// White cloth under the strong lamps of the studio keeps its folds.
	ALBEDO = pow(color, vec3(1.35)) * 0.82;
	ROUGHNESS = 1.0;
	float away = 1.0 - seen;
	EMISSION = haze * away * away * 0.9 + color * 0.05;
}
