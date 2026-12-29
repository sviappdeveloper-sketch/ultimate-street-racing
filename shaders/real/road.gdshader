shader_type spatial;
// Motorway surface. UV = metres across, metres along; UV2.x = 1 on the other carriageway.
uniform sampler2D road_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_m : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 lanes = vec4(-8.3, 3.72, 6.58, 0.0);   // yellow line, lane width, right line
uniform float warm = 1.0;
varying float dist;

float line(float x, float at, float w) {
	float aa = fwidth(x) * 0.8 + 0.002;
	return (1.0 - smoothstep(w - aa, w + aa, abs(x - at))) * min(1.0, w / aa);
}

void vertex() {
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float x = UV.x;
	float s = UV.y;
	vec3 a = texture(road_d, vec2(x, s) / 3.2).rgb;
	vec3 b = texture(road_d, vec2(s, -x) / 7.7 + 0.37).rgb;
	vec3 m = texture(road_m, vec2(x / 16.0 + 0.1, s / 32.0)).rgb;
	float big = texture(road_m, vec2(x / 70.0, s / 210.0)).g;
	vec3 c = mix(a, b, 0.35) * mix(0.72, 1.12, big) * mix(1.06, 0.86, m.g);
	c *= vec3(0.52, 0.54, 0.58);
	// wheel tracks are polished a little lighter, the middle of the lane is darker with oil
	float ln = fract((x - lanes.x) / lanes.y);
	float inside = step(lanes.x, x) * step(x, lanes.z);
	float track = exp(-pow((abs(ln - 0.5) - 0.24) / 0.085, 2.0));
	c *= 1.0 + inside * (track * 0.16 - exp(-pow((ln - 0.5) / 0.10, 2.0)) * 0.12);
	c = mix(c, vec3(0.012), m.b * 0.62 * inside);
	c = mix(c, vec3(0.010), m.r * 0.80);
	// paint
	float worn = 0.70 + 0.30 * smoothstep(0.03, 0.12, a.g) - m.r * 0.5;
	float seg = fract(s / 12.0);
	float dash = smoothstep(0.0, 0.004, seg) * (1.0 - smoothstep(0.335, 0.339, seg));
	float mid = 0.0;
	for (int i = 1; i < 4; i++) {
		mid += line(x, lanes.x + lanes.y * float(i), 0.075);
	}
	float white = clamp(mid * dash + line(x, lanes.z, 0.10), 0.0, 1.0) * worn;
	float yellow = line(x, lanes.x, 0.10) * worn;
	float far = smoothstep(40.0, 220.0, dist);
	c = mix(c, vec3(0.78, 0.78, 0.74), white * mix(0.92, 0.75, far));
	c = mix(c, vec3(0.80, 0.44, 0.03), yellow * 0.92);
	// reflecting studs beside every second dash
	float st = line(fract(s / 12.0) * 12.0, 8.0, 0.06) * (line(x, lanes.x + lanes.y, 0.05) + line(x, lanes.x + 2.0 * lanes.y, 0.05) + line(x, lanes.x + 3.0 * lanes.y, 0.05));
	c = mix(c, vec3(0.75), st * (1.0 - far));
	// dust at the kerbs
	float dust = smoothstep(lanes.z + 0.8, lanes.z + 3.2, x) + smoothstep(lanes.x - 0.2, lanes.x - 1.1, x);
	c = mix(c, vec3(0.20, 0.175, 0.135), clamp(dust, 0.0, 1.0) * (0.18 + 0.35 * m.g));
	ALBEDO = c;
	NORMAL_MAP = texture(road_n, vec2(x, s) / 2.4).rgb;
	NORMAL_MAP_DEPTH = mix(0.9, 0.15, smoothstep(6.0, 60.0, dist));
	ROUGHNESS = mix(0.78, 0.55, max(white, yellow)) - m.b * 0.12;
	SPECULAR = 0.42;
}
