shader_type spatial;
// Many small opaque materials in one draw call: COLOR.rgb = sqrt(linear albedo), COLOR.a = emission / 3, UV2 = roughness, metallic
void fragment() {
	vec3 c = COLOR.rgb * COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	SPECULAR = 0.35;
	EMISSION = c / max(max(c.r, max(c.g, c.b)), 0.02) * COLOR.a * 3.0;
}
