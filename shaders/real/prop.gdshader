shader_type spatial;
// Galvanised steel, plastic and painted parts. COLOR = albedo, UV2 = metal, roughness.
#include "res://assets/cars/car_env.gdshaderinc"
varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float spot = fract(sin(dot(floor(w * 14.0), vec3(12.9, 78.2, 37.7))) * 43758.5);
	ALBEDO = COLOR.rgb * mix(1.0, 0.9 + 0.2 * spot, UV2.x);
	ROUGHNESS = UV2.y;
	SPECULAR = 0.4;
	if (UV2.x > 0.01) {
		vec3 r = reflect(normalize(w - CAMERA_POSITION_WORLD), n);
		ALBEDO *= 1.0 - UV2.x * 0.55;
		EMISSION = real_env(r, w, 5.0) * COLOR.rgb * UV2.x * 0.42;
	}
}
