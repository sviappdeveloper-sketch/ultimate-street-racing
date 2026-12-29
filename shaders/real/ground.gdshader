shader_type spatial;
// Verges and hills: grass, dry grass, bare earth on slopes. COLOR.r = gravel, COLOR.g = extra dry.
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dry : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap, repeat_enable;
uniform float dryness = 0.3;
uniform vec3 tint = vec3(1.0);
varying vec3 w;
varying float up;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL.y;
}

void fragment() {
	float m = texture(mask, w.xz / 83.0).g;
	float m2 = texture(mask, w.zx / 310.0 + 0.3).g;
	vec3 g = texture(grass, w.xz / 4.0).rgb;
	vec3 g2 = texture(grass, w.zx / 23.0).rgb;
	vec3 d = texture(dry, w.xz / 5.3).rgb;
	g = mix(g, g2, 0.45) * mix(0.62, 1.12, m);
	float k = clamp(dryness + (m2 - 0.4) * 0.9 + COLOR.g + (0.90 - up) * 1.4, 0.0, 1.0);
	vec3 c = mix(g, d * mix(0.8, 1.15, m), k) * tint;
	vec3 st = texture(stone, w.xz / 1.7).rgb;
	c = mix(c, st * vec3(0.62, 0.56, 0.47) * mix(0.75, 1.1, m), clamp(COLOR.r * 1.3 - g.g * 0.9, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
