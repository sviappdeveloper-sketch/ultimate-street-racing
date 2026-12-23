shader_type spatial;
#include "res://assets/cars/car_env.gdshaderinc"
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// tiny bevels would sparkle: fade the mirror where the normal turns within a pixel or two
	float calm = 1.0 - 0.85 * smoothstep(0.25, 0.9, length(fwidth(n)));
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.10 + 0.90 * pow(1.0 - ndv, 4.0);
	ALBEDO = vec3(0.012, 0.014, 0.02);
	ROUGHNESS = 0.1;
	SPECULAR = 0.6;
	EMISSION = fake_env(reflect(v, n), wpos) * f * 0.8 * calm;
}
