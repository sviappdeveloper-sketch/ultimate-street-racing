shader_type spatial;
render_mode unshaded;
#include "res://shaders/color.gdshaderinc"
// UV = (s metres, metres up the profile), COLOR.r = ceiling
varying float v_ceil;
void vertex() {
	v_ceil = COLOR.r;
}
float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
void fragment() {
	float s = UV.x;
	float h = UV.y;
	vec2 t = vec2(s / 0.6, h / 0.45);
		vec2 f = fwidth(t);
	vec2 g = abs(fract(t) - 0.5);
	float fade = clamp(1.0 - max(f.x, f.y) * 1.8, 0.0, 1.0);
	float grout = max(smoothstep(0.46 - f.x, 0.46 + f.x, g.x), smoothstep(0.43 - f.y, 0.43 + f.y, g.y)) * fade;
	float vary = mix(1.0, 0.9 + 0.2 * hash12(floor(t)), fade);
	vec3 base = vec3(0.34, 0.36, 0.37) * vary;
	if (h > 1.0 && h < 1.45) {
		base = vec3(0.02, 0.22, 0.30);
	}
	if (h > 4.4 && h < 4.7) {
		base = vec3(0.45, 0.06, 0.03);
	}
	if (h < 0.9) {
		base = vec3(0.12, 0.115, 0.11);
	}
	base *= 1.0 - grout * 0.4;
	float ds = mod(s, 6.0) - 3.0;
	float light = 0.18 + 0.70 * exp(-ds * ds * 0.55) * smoothstep(0.5, 5.5, h) + 0.16 * smoothstep(3.0, 0.0, h);
	vec3 col = base * light * vec3(1.0, 0.76, 0.48);
	// emergency bays / green exit markers
	float ex = step(mod(s, 48.0), 0.9) * step(1.6, h) * step(h, 2.1);
	col += vec3(0.02, 0.9, 0.35) * ex;
	if (v_ceil > 0.5) {
		float rib = step(mod(s, 6.0), 0.5);
		col = vec3(0.055, 0.050, 0.048) * (1.0 + rib * 1.4) + vec3(0.20, 0.13, 0.07) * exp(-ds * ds * 0.6) * 0.6;
	}
	ALBEDO = col;
	ALBEDO = out_col(ALBEDO);
}
