shader_type sky;
// Partly cloudy photographed sky (upper half as sqrt(c / 8)), milky towards the horizon.
uniform sampler2D sky_tex : filter_linear, repeat_enable, hint_default_black;
uniform float yaw = 0.0;
uniform vec3 haze = vec3(0.80, 0.84, 0.90);
uniform vec3 ground = vec3(0.16, 0.17, 0.13);
uniform float power = 1.0;

void sky() {
	vec3 d = EYEDIR;
	float az = atan(d.x, -d.z) + yaw;
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec2 uv = vec2(az / TAU + 0.5, (0.5 - max(el, 0.0) / PI) / 0.515625);
	vec3 c = textureLod(sky_tex, uv, 0.0).rgb;
	c = c * c * 8.0;
	float l = dot(c, vec3(0.3, 0.5, 0.2));
	c = mix(vec3(l), c, 0.72) * vec3(1.06, 1.0, 0.95);      // a softer, warmer afternoon
	c = pow(c, vec3(1.08)) * 0.92 + 0.03;
	c = mix(haze, c, smoothstep(-0.02, 0.30, d.y));
	c = mix(ground, c, smoothstep(-0.10, -0.01, d.y));
	COLOR = c * power;
}
