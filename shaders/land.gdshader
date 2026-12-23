shader_type spatial;
#include "res://shaders/color.gdshaderinc"
// Terrain, rock faces and tunnel hills of the data driven tracks.
// COLOR = sRGB albedo, UV = (town lights, lava), UV2.x = rockness.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 bands[5];          // strata colours (sRGB), used where the face is rock
uniform int n_bands = 0;
uniform float town_boost = 1.0;
uniform float wetness = 0.0;
uniform float snow = 0.0;       // weather snow on top of any ground

varying vec3 v_pos;
varying vec3 v_nrm;
varying vec4 v_col;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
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
	float fine = texture(noise_tex, v_pos.xz / 1.9).b;
	float rock = UV2.x;
	vec3 base = v_col.rgb;
	vec2 side = vec2(v_pos.x + v_pos.z, v_pos.y);
	if (n_bands > 0 && rock > 0.05) {
		float warp = (texture(noise_tex, side / vec2(90.0, 40.0)).g - 0.5) * 5.0;
		float y = (v_pos.y + warp) / 3.4;
		int i = int(mod(floor(y) * 3.0 + floor(y / 5.0), float(n_bands)));
		vec3 bc = bands[i] * (0.90 + 0.20 * hash12(vec2(floor(y), 3.0)));
		base = mix(base, bc, rock);
	}
	vec3 col = pow(base, vec3(2.2));
	col *= mix(0.62 + 0.45 * n + 0.28 * m + 0.16 * (fine - 0.5), 1.0, 0.0);
	if (rock > 0.05) {
		// vertical weathering streaks and cracks
		float streak = texture(noise_tex, vec2(side.x / 6.0, side.y / 38.0)).g;
		col *= 1.0 - rock * 0.55 * smoothstep(0.52, 0.30, streak);
		col *= 1.0 - rock * 0.35 * smoothstep(0.90, 0.98, fract(v_pos.y / 3.4 + m * 0.4));
	}
	float up = clamp(v_nrm.y, 0.0, 1.0);
	col = mix(col, vec3(0.60, 0.65, 0.76) * (0.85 + 0.25 * m), snow * smoothstep(0.45, 0.85, up));
	ALBEDO = col * (1.0 - 0.25 * wetness);
	ROUGHNESS = 0.95 - 0.35 * wetness;
	vec3 emit = vec3(0.0);
	if (UV.y > 0.01) {
		// glowing cracks and pools of lava
		float a = texture(noise_tex, v_pos.xz / 41.0 + vec2(0.0, TIME * 0.0015)).g;
		float b = texture(noise_tex, v_pos.xz / 17.0).r;
		float crack = 1.0 - smoothstep(0.0, 0.028, abs(a - 0.52));
		float pool = smoothstep(0.66, 0.76, b) * smoothstep(0.55, 0.70, a);
		float pulse = 0.75 + 0.25 * sin(TIME * 1.3 + a * 40.0);
		emit += (vec3(2.6, 0.45, 0.02) * crack * step(0.45, b) + vec3(3.2, 0.85, 0.05) * pool) * pulse * UV.y * (1.0 - smoothstep(0.55, 0.95, rock));
		ALBEDO *= 1.0 - 0.7 * pool * UV.y;
	}
	if (UV.x > 0.01) {
		// town lights sprinkled on distant ground
		float dist = distance(INV_VIEW_MATRIX[3].xyz, v_pos);
		vec2 c = v_pos.xz / 7.0;
		vec2 cell = floor(c);
		float h = hash12(cell);
		vec2 q = fract(c) - 0.5 - (vec2(hash12(cell + 3.0), hash12(cell + 9.0)) - 0.5) * 0.5;
		float blur = clamp(length(fwidth(c)), 0.0, 1.0);
		float spot = mix(smoothstep(0.2, 0.08, length(q)), 0.09, blur);
		float on = step(h, 0.55 * UV.x * smoothstep(0.34, 0.60, n));
		vec3 lc = hash12(cell + 5.0) > 0.85 ? vec3(0.6, 0.75, 1.0) : vec3(1.0, 0.58, 0.22);
		emit += lc * on * spot * 3.5 * town_boost * smoothstep(90.0, 200.0, dist);
	}
	EMISSION = emit;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
