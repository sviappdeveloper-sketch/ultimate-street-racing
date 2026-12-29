shader_type spatial;
// Apartment walls: UV in modules (3.4 x 3 m), alpha of the picture = glass. COLOR = plaster tint.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://assets/cars/car_env.gdshaderinc"
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV);
	float glass = smoothstep(0.3, 0.8, t.a);
	ALBEDO = t.rgb * mix(COLOR.rgb, vec3(0.6), glass);
	ROUGHNESS = mix(0.9, 0.12, glass);
	SPECULAR = mix(0.2, 0.5, glass);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(w - CAMERA_POSITION_WORLD);
	EMISSION = real_env(reflect(v, n), w, 3.5) * glass * (0.06 + 0.5 * pow(1.0 - abs(dot(v, n)), 4.0));
}
