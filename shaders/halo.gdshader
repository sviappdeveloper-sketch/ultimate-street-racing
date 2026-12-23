shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
#include "res://shaders/color.gdshaderinc"
// Glow pool under a nitro canister.
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float pulse = 0.8 + 0.2 * sin(TIME * 5.0);
	float ring = smoothstep(0.12, 0.0, abs(d - 0.62 * pulse));
	float a = (pow(max(1.0 - d, 0.0), 2.0) * 0.75 + ring * 0.5);
	ALBEDO = vec3(0.03, 0.55, 0.9) * a;
	ALBEDO = out_col(ALBEDO);
}
