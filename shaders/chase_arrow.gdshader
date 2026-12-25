shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/color.gdshaderinc"
// Road-works arrow board: yellow chevrons that light up one after another in the way to go.
// UV: 0..1 over one chevron, the chevron points to +UV.x. UV2.x = its place in the sweep, UV2.y = phase.
uniform float count = 5.0;
void fragment() {
	float d = abs(UV.y - 0.5);
	float centre = 0.22 + (0.5 - d) * 0.95;
	float mask = step(abs(UV.x - centre), 0.15) * step(d, 0.44);
	float t = fract(TIME * 1.25 + UV2.y);
	float lit = step(UV2.x, t * (count + 2.0) - 1.0) * step(t, 0.86);
	vec3 on = vec3(3.2, 2.1, 0.12);
	vec3 off = vec3(0.10, 0.07, 0.01);
	vec3 board = vec3(0.012, 0.012, 0.016);
	ALBEDO = out_col(mix(board, mix(off, on, lit), mask));
}
