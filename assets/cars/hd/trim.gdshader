shader_type spatial;
// Everything on the detailed car that is not paint, glass or a lamp. COLOR = sqrt(albedo), roughness; UV = metal, grain; UV2 = baked shade.
render_mode cull_back;
#include "res://assets/cars/car_env.gdshaderinc"
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap;
varying vec3 wpos;
varying vec3 lpos;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lpos = VERTEX;
}

void fragment() {
	vec3 col = COLOR.rgb * COLOR.rgb;
	float ao = UV2.x < -0.5 ? 1.0 : texture(ao_tex, UV2).r;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float ndv = clamp(-dot(v, n), 0.0, 1.0);
	float metal = UV.x;
	float rough = COLOR.a;
	if (UV.y > 0.5) {
		float g = h2(floor(lpos.xz * 700.0) + floor(lpos.yy * 700.0));
		col *= 0.75 + 0.5 * g;          // leather and cloth grain
	}
	float calm = 1.0 - 0.8 * smoothstep(0.2, 0.9, length(fwidth(n)));
	vec3 f0 = mix(vec3(0.04), col, metal);
	vec3 fr = f0 + (max(vec3(1.0 - rough), f0) - f0) * pow(1.0 - ndv, 5.0);
	vec3 r = reflect(v, n);
	vec3 e = car_env_mix > 0.5 ? real_env(r, wpos, rough * 7.0) : fake_env(r, wpos) * 0.6;
	ALBEDO = col * (1.0 - metal * 0.85) * mix(0.35, 1.0, ao);
	METALLIC = 0.0;
	ROUGHNESS = max(rough, 0.12);
	SPECULAR = 0.4;
	AO = ao;
	EMISSION = e * fr * ao * (1.0 - rough * 0.35) * calm;
}
