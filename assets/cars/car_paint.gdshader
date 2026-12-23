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
	float lum = dot(paint, vec3(0.299, 0.587, 0.114));
	// metallic base: darker at grazing angles; pale paints are held back so that highlights still have room
	vec3 base = paint * mix(0.60, 1.10, ndv) * mix(1.0, 0.66, smoothstep(0.35, 0.8, lum));
	// panels that mirror the road are darker than panels that mirror the sky: this is what gives the shape
	float mirrored_sky = smoothstep(-0.30, 0.22, r.y);
	base *= mix(0.42, 1.0, mirrored_sky);
	// a thin bright horizon line that runs along the flanks, strongest on dark paint
	float line = exp(-pow((r.y - 0.10) / 0.035, 2.0));
	vec3 coat = e * (0.035 + 0.30 * pow(1.0 - ndv, 3.0)) * mix(0.55, 1.0, mirrored_sky)
		+ vec3(0.75, 0.80, 1.0) * line * mix(0.14, 0.05, smoothstep(0.0, 0.6, lum));
	float up = n.y * 0.5 + 0.5;
	vec3 amb = mix(vec3(0.20, 0.15, 0.20), vec3(0.55, 0.60, 0.95), up);
	ALBEDO = base * 0.72;
	METALLIC = 0.0;
	ROUGHNESS = 0.42;
	SPECULAR = 0.2;
	// neutral mid paints (grey) need their own lift or they read as black in the dusk
	base += paint * 0.9 * smoothstep(0.025, 0.06, lum) * (1.0 - smoothstep(0.10, 0.2, lum));
	ALBEDO = base * 0.72;
	EMISSION = base * amb * 0.07 + paint * e * 0.20 * mix(0.5, 1.0, mirrored_sky) + (e * f * 0.4 + coat) * gloss;
}
