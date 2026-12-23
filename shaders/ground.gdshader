shader_type spatial;
#include "res://shaders/color.gdshaderinc"
#include "res://shaders/lamps.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness = 0.0;
uniform float lamp_boost = 1.0;
uniform float lamp_on = 1.0;
uniform float snow = 0.0;

varying vec3 v_pos;
varying vec4 v_col;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
}

void fragment() {
	// UV = (distance beyond the road edge + hw signed, s), UV2 = (hw, lamps), COLOR.a = paving
	float n = texture(noise_tex, v_pos.xz / 11.0).g;
	float fine = texture(noise_tex, v_pos.xz / 2.3).b;
	vec3 col = pow(v_col.rgb, vec3(2.2)) * (0.6 + 0.8 * n) * (0.85 + 0.3 * fine);
	float paving = v_col.a;
	vec2 tile = vec2(UV.x, UV.y) / vec2(1.2, 0.8);
	tile.y += mod(floor(tile.x), 2.0) * 0.5;
	vec2 g = abs(fract(tile) - 0.5);
	vec2 f = fwidth(tile);
	float grout = max(smoothstep(0.47 - f.x, 0.47 + f.x, g.x), smoothstep(0.47 - f.y, 0.47 + f.y, g.y));
	col *= 1.0 - grout * 0.45 * paving * clamp(1.0 - max(f.x, f.y) * 2.0, 0.0, 1.0);
	col = mix(col, vec3(0.55, 0.60, 0.70) * (0.8 + 0.4 * fine), snow * smoothstep(0.2, 0.6, n));
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.9, 0.5, paving), mix(0.55, 0.12, paving), wetness);
	ALBEDO *= 1.0 - 0.25 * wetness;
	float pool = lamp_pool(UV.x, UV.y, UV2.x) * UV2.y * lamp_boost * lamp_on;
	EMISSION = col * LAMP_COL * pool * 3.2;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
