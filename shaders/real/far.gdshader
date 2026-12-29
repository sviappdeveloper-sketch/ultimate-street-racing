shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Distant hills around the map. UV.x = metres along, UV.y = height above the foot; COLOR.a = haze, COLOR.r = town.
uniform vec3 haze = vec3(0.70, 0.75, 0.82);
uniform vec3 hill = vec3(0.13, 0.17, 0.09);

float h1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float n1(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec3 c = hill * mix(0.65, 1.35, n1(UV / vec2(60.0, 26.0))) * mix(0.75, 1.2, n1(UV / vec2(11.0, 7.0)));
	if (COLOR.r > 0.01) {
		// white and beige houses with tiled roofs climbing the slope
		for (int k = 0; k < 2; k++) {
			vec2 cell = vec2(27.0, 17.0) * (1.0 - float(k) * 0.35);
			vec2 p = UV / cell + vec2(float(k) * 3.7, 0.0);
			p.x += floor(p.y) * 0.43;
			vec2 i = floor(p);
			vec2 f = fract(p);
			float r = h1(i + float(k) * 17.0);
			if (r < COLOR.r) {
				float hh = 0.45 + 0.5 * h1(i + 5.0);
				float wd = 0.28 + 0.18 * h1(i + 9.0);
				if (abs(f.x - 0.5) < wd && f.y < hh) {
					vec3 wall = mix(vec3(0.80, 0.77, 0.70), vec3(0.72, 0.60, 0.48), h1(i + 2.0)) * (f.x < 0.5 ? 0.72 : 1.0);
					vec2 q = fract(vec2(f.x * cell.x / 3.4, f.y * cell.y / 3.0));
					wall *= 1.0 - 0.45 * step(0.3, q.x) * step(q.x, 0.7) * step(0.35, q.y) * step(q.y, 0.8);
					c = f.y > hh - 0.10 ? vec3(0.42, 0.18, 0.11) : wall;
				}
			}
		}
	}
	ALBEDO = mix(c, haze, COLOR.a);
}
