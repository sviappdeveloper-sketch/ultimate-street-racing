shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Welded mesh on the median barrier. UV in metres.
void fragment() {
	vec2 g = abs(fract(UV / 0.05) - 0.5) * 0.05;
	vec2 aa = fwidth(UV);
	vec2 l = 1.0 - smoothstep(vec2(0.0018), vec2(0.0018) + aa, 0.025 - g);
	float cover = clamp(max(l.x * min(1.0, 0.007 / aa.x), l.y * min(1.0, 0.007 / aa.y)), 0.0, 1.0);
	float rail = max(1.0 - smoothstep(0.03, 0.03 + aa.y, abs(UV.y - 1.47)), 1.0 - smoothstep(0.02, 0.02 + aa.y, abs(UV.y - 0.05)));
	ALBEDO = vec3(0.20, 0.21, 0.21);
	ROUGHNESS = 0.6;
	ALPHA = clamp(max(cover, rail), 0.0, 1.0);
}
