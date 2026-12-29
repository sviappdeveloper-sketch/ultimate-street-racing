shader_type spatial;
// Tyre wall, tyre tread, brake disc and number plate of the detailed car.
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float rough = 0.6;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float glow = 0.0;

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 c = texture(albedo_tex, uv).rgb * tint.rgb;
	float ao = UV2.x < -0.5 ? 1.0 : texture(ao_tex, UV2).r;
	ALBEDO = c * mix(0.4, 1.0, ao);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = rough;
	METALLIC = metal;
	AO = ao;
	EMISSION = c * glow;
}
