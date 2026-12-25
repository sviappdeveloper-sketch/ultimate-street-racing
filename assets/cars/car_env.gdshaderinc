// Cheap analytic environment: dusk sky, sun side and rows of street lights that slide over the body as it moves.
const vec3 SUN = vec3(-0.80, 0.25, 0.50);

vec3 fake_env(vec3 r, vec3 wp) {
	float h = r.y;
	vec3 sky = mix(vec3(1.0, 0.50, 0.32), vec3(0.16, 0.26, 0.72), smoothstep(-0.02, 0.55, h));
	float sd = max(dot(r, normalize(SUN)), 0.0);
	sky += vec3(1.0, 0.55, 0.25) * (pow(sd, 5.0) * 0.8 + pow(sd, 60.0) * 3.0);
	vec3 ground = mix(vec3(0.10, 0.08, 0.13), vec3(0.28, 0.17, 0.16), smoothstep(-0.5, 0.0, h));
	vec3 c = mix(ground, sky, smoothstep(-0.04, 0.05, h));
	// lit windows and shops as a broken band just above the horizon
	float az = atan(r.x, r.z) * 7.0 + (wp.x + wp.z) * 0.05;
	float band = smoothstep(0.02, 0.06, h) * (1.0 - smoothstep(0.16, 0.24, h));
	c += vec3(1.0, 0.72, 0.42) * band * smoothstep(0.1, 0.7, sin(az) * sin(az * 2.3 + 1.0)) * 0.9;
	// overhead lamps: intersect with a plane 7 m up
	if (h > 0.12) {
		vec2 p = wp.xz + r.xz / h * 7.0;
		vec2 g = abs(fract(p / vec2(16.0, 22.0)) - 0.5) * vec2(16.0, 22.0);
		float l = smoothstep(3.2, 1.2, g.x) * smoothstep(4.6, 2.6, g.y);
		c += vec3(1.0, 0.88, 0.72) * l * 1.6 * smoothstep(0.12, 0.35, h);
	}
	return c;
}

// Showroom: a dark studio with long soft boxes overhead and tall light panels at the sides,
// the classic look that draws the body lines as bright stripes.
vec3 studio_env(vec3 r) {
	float h = r.y;
	vec3 c = mix(vec3(0.03, 0.032, 0.04), vec3(0.16, 0.17, 0.2), smoothstep(-0.25, 0.35, h));
	if (h > 0.08) {
		vec2 p = r.xz / h * 4.0;
		float strip = 0.0;
		for (int i = -1; i <= 1; i++) {
			float x = abs(p.x - float(i) * 1.6);
			strip += smoothstep(0.42, 0.18, x) * smoothstep(3.6, 2.6, abs(p.y));
		}
		c += vec3(0.92, 0.96, 1.0) * strip * 2.6;
	}
	float az = atan(r.x, r.z);
	for (int k = 0; k < 4; k++) {
		float a = -2.2 + float(k) * 1.47;
		float d = abs(mod(az - a + 3.14159, 6.28318) - 3.14159);
		float panel = smoothstep(0.16, 0.06, d) * smoothstep(0.6, 0.4, abs(h - 0.1));
		c += mix(vec3(1.0, 0.82, 0.62), vec3(0.7, 0.82, 1.0), float(k % 2)) * panel * 2.4;
	}
	// the glossy floor mirrors a little of the light
	c += vec3(0.5, 0.55, 0.65) * smoothstep(-0.05, -0.3, h) * 0.03;
	return c;
}
