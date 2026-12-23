shader_type spatial;
#include "res://shaders/color.gdshaderinc"

uniform sampler2D atlas : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float energy = 0.9;

void fragment() {
	vec4 t = texture(atlas, UV);
	t.rgb = tex_lin(t.rgb);
	ALBEDO = t.rgb * 0.35;
	ROUGHNESS = 0.45;
	EMISSION = t.rgb * energy;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
