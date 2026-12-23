shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 2.22;

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.52)) * vec2(aspect, 1.0);
	float r = length(p) / length(vec2(aspect, 1.0) * 0.5);
	float a = atan(p.y, p.x) / 6.28318 + 0.5;
	float cell = floor(a * 140.0);
	float h = fract(sin(cell * 91.345) * 47453.21);
	float thin = 1.0 - abs(fract(a * 140.0) * 2.0 - 1.0);
	float dash = fract(r * 1.3 - TIME * (2.2 + h * 1.6) + h * 7.0);
	float line = step(0.55, h) * smoothstep(0.35, 1.0, thin) * smoothstep(0.0, 0.5, dash) * smoothstep(1.0, 0.85, dash);
	line *= smoothstep(0.42, 0.95, r);
	float vig = smoothstep(0.5, 1.1, r);
	vec3 col = mix(vec3(0.02, 0.02, 0.05), vec3(0.92, 0.95, 1.0), clamp(line * 1.6, 0.0, 1.0));
	COLOR = vec4(col, clamp(vig * 0.5 + line * 0.55, 0.0, 1.0) * intensity);
}
