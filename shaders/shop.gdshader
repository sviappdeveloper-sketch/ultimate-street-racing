shader_type spatial;
#include "res://shaders/color.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float energy = 1.7;

void fragment() {
	vec4 t = texture(atlas, UV);
	t.rgb = tex_lin(t.rgb);
	ALBEDO = t.rgb * (1.0 - t.a * 0.7);
	ROUGHNESS = 0.6;
	EMISSION = t.rgb * t.a * energy + t.rgb * 0.08;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
