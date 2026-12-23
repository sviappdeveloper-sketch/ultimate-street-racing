shader_type spatial;
#include "res://assets/cars/car_env.gdshaderinc"
uniform vec3 paint : source_color = vec3(0.02, 0.3, 1.0);
uniform float gloss = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, n);
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float f = 0.05 + 0.95 * pow(1.0 - ndv, 6.0);
	vec3 e = fake_env(r, wpos);
	// metallic base: darker at grazing angles, plus a softened tinted reflection
	vec3 base = paint * mix(0.65, 1.15, ndv);
	float up = n.y * 0.5 + 0.5;
	vec3 amb = mix(vec3(0.20, 0.15, 0.20), vec3(0.55, 0.60, 0.95), up);
	ALBEDO = base * 0.72;
	METALLIC = 0.0;
	ROUGHNESS = 0.42;
	SPECULAR = 0.2;
	EMISSION = base * amb * 0.12 + paint * e * 0.30 + e * f * gloss * 0.5;
}
