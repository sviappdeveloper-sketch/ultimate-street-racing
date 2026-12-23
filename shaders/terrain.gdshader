shader_type spatial;
#include "res://shaders/color.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float town_boost = 1.0;

varying vec3 v_pos;
varying vec4 v_col;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float n = texture(noise_tex, v_pos.xz / 57.0).g;
	float m = texture(noise_tex, v_pos.xz / 9.0).g;
	ALBEDO = pow(v_col.rgb, vec3(2.2)) * (0.5 + 0.7 * n + 0.35 * m);
	ROUGHNESS = 0.95;
	// town lights sprinkled on distant ground (UV.x = how urban)
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float dist = distance(cam, v_pos);
	vec2 c = v_pos.xz / 7.0;
	vec2 cell = floor(c);
	float h = hash12(cell);
	vec2 q = fract(c) - 0.5 - (vec2(hash12(cell + 3.0), hash12(cell + 9.0)) - 0.5) * 0.5;
	float blur = clamp(length(fwidth(c)), 0.0, 1.0);
	float dot_ = mix(smoothstep(0.2, 0.08, length(q)), 0.09, blur);
	float cluster = smoothstep(0.34, 0.60, n);
	float on = step(h, 0.55 * UV.x * cluster);
	vec3 lc = hash12(cell + 5.0) > 0.85 ? vec3(0.6, 0.75, 1.0) : vec3(1.0, 0.58, 0.22);
	EMISSION = lc * on * dot_ * 3.5 * town_boost * smoothstep(110.0, 220.0, dist);
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
