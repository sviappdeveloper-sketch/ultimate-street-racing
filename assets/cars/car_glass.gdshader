shader_type spatial;
// cabin glass: tinted and see-through head on, mirror-like at grazing angles, so the driver shows
render_mode blend_mix, depth_draw_never, cull_back;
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
	float f = 0.07 + 0.93 * pow(1.0 - ndv, 3.0);
	vec3 refl = fake_env(reflect(v, n), wpos) * f * 0.55 * calm;
	float a = clamp(0.30 + f * 0.9, 0.0, 0.96);
	if (car_env_mix > 0.5) {
		refl *= 1.5;
	}
	ALBEDO = vec3(0.012, 0.016, 0.026);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	EMISSION = refl / a;
	ALPHA = a;
}
