// Dusk sky shared by the sky shader and the water reflection (linear colours).
uniform sampler2D sky_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(-0.93, 0.07, -0.36);

float sky_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.17, 0.23));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 sky_color(vec3 d) {
	float h = clamp(d.y, 0.0, 1.0);
	vec3 sd = normalize(sun_dir);
	vec2 fd = normalize(d.xz + vec2(1e-5));
	float toward = max(dot(fd, normalize(sd.xz)), 0.0);
	float t2 = toward * toward;
	vec3 horizon = mix(vec3(0.42, 0.17, 0.22), vec3(1.55, 0.50, 0.09), t2);
	vec3 low = mix(vec3(0.17, 0.13, 0.33), vec3(0.62, 0.22, 0.22), t2);
	vec3 mid = vec3(0.045, 0.085, 0.27);
	vec3 top = vec3(0.006, 0.014, 0.065);
	vec3 c = mix(horizon, low, smoothstep(0.0, 0.11, h));
	c = mix(c, mid, smoothstep(0.08, 0.30, h));
	c = mix(c, top, smoothstep(0.27, 0.80, h));
	float sdot = max(dot(d, sd), 0.0);
	c += vec3(1.6, 0.7, 0.2) * pow(sdot, 60.0) + vec3(3.0, 1.6, 0.6) * pow(sdot, 900.0);
	// clouds
	vec2 cuv = d.xz / (h + 0.16);
	float n = texture(sky_noise, cuv * vec2(0.055, 0.11)).g * 0.55 + texture(sky_noise, cuv * vec2(0.14, 0.23) + 0.31).r * 0.45;
	float cl = smoothstep(0.47, 0.72, n) * smoothstep(0.015, 0.10, h) * (1.0 - smoothstep(0.45, 0.85, h));
	float n2 = texture(sky_noise, cuv * vec2(0.14, 0.27) + 0.012 * sd.xz).g;
	vec3 lit = mix(vec3(0.55, 0.19, 0.24), vec3(1.7, 0.62, 0.16), t2) * (1.0 - smoothstep(0.1, 0.5, h) * 0.7);
	vec3 dark = vec3(0.055, 0.045, 0.12);
	c = mix(c, mix(dark, lit, smoothstep(0.35, 0.75, n2)), cl * 0.85);
	// a few stars
	vec3 cell = floor(d * 260.0);
	float st = step(0.998, sky_hash(cell));
	c += vec3(0.55, 0.6, 0.75) * st * smoothstep(0.28, 0.6, h) * (1.0 - cl) * sky_hash(cell + 7.0);
	if (d.y < 0.0) {
		c = mix(c, vec3(0.05, 0.045, 0.075), smoothstep(0.0, -0.08, d.y));
	}
	return c;
}
