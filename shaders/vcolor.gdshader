shader_type spatial;
#include "res://shaders/color.gdshaderinc"
// Merged props: COLOR = sRGB albedo, UV2 = (emission strength, roughness), UV.x = metallic
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c * (1.0 - clamp(UV2.x, 0.0, 1.0));
	ROUGHNESS = UV2.y;
	METALLIC = UV.x;
	EMISSION = c * UV2.x;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
