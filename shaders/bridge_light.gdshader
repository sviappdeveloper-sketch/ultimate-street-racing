shader_type spatial;
render_mode unshaded;
#include "res://shaders/color.gdshaderinc"
// Colour-cycling LED beads; UV2.x = phase along the bridge, COLOR = base mix.
uniform float energy = 2.4;
void fragment() {
	float w = 0.5 + 0.5 * sin(UV2.x * 6.2831 + TIME * 0.7);
	vec3 a = vec3(0.10, 0.32, 1.0);
	vec3 b = vec3(0.90, 0.08, 0.75);
	vec3 c = mix(a, b, w);
	ALBEDO = mix(c, vec3(1.0, 0.75, 0.45), COLOR.r) * energy;
	ALBEDO = out_col(ALBEDO);
}
