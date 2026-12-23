shader_type spatial;
#include "res://shaders/color.gdshaderinc"
// Merged props: COLOR = sRGB albedo, UV2 = (emission strength, roughness), UV.x = metallic
uniform float emit_scale = 1.0;   // lower by day, so lamps and windows do not blaze

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float e = UV2.x * emit_scale;
	ALBEDO = c * (1.0 - clamp(e, 0.0, 1.0));
	ROUGHNESS = UV2.y;
	METALLIC = UV.x;
	EMISSION = c * e;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
