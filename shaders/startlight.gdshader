shader_type spatial;
render_mode unshaded;
#include "res://shaders/color.gdshaderinc"
// UV2.x = lamp index 0..2. state: 0 off, 1..3 red lamps lit, 4 green.
uniform int state = 0;
void fragment() {
	int idx = int(UV2.x + 0.5);
	vec3 c = vec3(0.05, 0.006, 0.006);
	if (state >= 4) {
		c = vec3(0.08, 2.6, 0.35);
	} else if (idx < state) {
		c = vec3(3.0, 0.05, 0.02);
	}
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = c * (1.15 - d * d * 0.5);
	ALBEDO = out_col(ALBEDO);
}
