shader_type spatial;
// Concrete, roofs, bark, signs: one picture times the vertex colour.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rough = 0.85;
uniform float glow = 0.0;

void fragment() {
	vec3 c = texture(tex, UV).rgb * COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	EMISSION = c * glow;
}
