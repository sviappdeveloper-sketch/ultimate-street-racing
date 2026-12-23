// Dusk sky shared by the sky shader and the water reflection (linear colours).
uniform sampler2D sky_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(-0.93, 0.07, -0.36);
uniform vec3 moon_dir = vec3(-0.27, 0.24, -0.93);
uniform float night = 0.0;
uniform float overcast = 0.0;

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
	if (night > 0.5) {
		// deep blue night with a moon
		vec3 nc = mix(vec3(0.050, 0.085, 0.210), vec3(0.012, 0.028, 0.105), smoothstep(0.0, 0.25, h));
		nc = mix(nc, vec3(0.002, 0.005, 0.028), smoothstep(0.22, 0.85, h));
		// town glow on the horizon
		nc += vec3(0.10, 0.045, 0.05) * exp(-h * 14.0);
		vec3 md = normalize(moon_dir);
		float m = max(dot(d, md), 0.0);
		vec3 tx = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
		vec2 q = vec2(dot(d, tx), dot(d, cross(tx, md))) / 0.034;
		float disc = smoothstep(1.0, 0.9, length(q)) * step(0.9, m);
		float maria = texture(sky_noise, q * 0.07 + 0.4).g;
		float ncl = cl * 0.8;
		nc += (vec3(0.10, 0.16, 0.34) * pow(m, 120.0) + vec3(0.20, 0.28, 0.45) * pow(m, 1500.0)) * (1.0 - ncl * 0.5);
		nc = mix(nc, mix(vec3(0.012, 0.022, 0.060), vec3(0.075, 0.12, 0.25), pow(m, 6.0) + n2 * 0.25), ncl);
		nc = mix(nc, vec3(1.7, 1.85, 2.1) * (0.65 + 0.5 * maria), disc * (1.0 - ncl * 0.6));
		vec3 cell2 = floor(d * 190.0);
		float s2 = step(0.9993, sky_hash(cell2)) * smoothstep(0.08, 0.4, h) * (1.0 - ncl);
		nc += vec3(0.5, 0.58, 0.75) * s2 * (0.3 + sky_hash(cell2 + 3.0)) + vec3(0.12) * st * (1.0 - cl) * step(0.28, h);
		c = nc;
	}
	if (overcast > 0.5) {
		float n3 = texture(sky_noise, cuv * vec2(0.035, 0.05) + 0.17).r;
		float deck = smoothstep(0.30, 0.72, n * 0.6 + n3 * 0.4);
		vec3 lo = mix(vec3(0.26, 0.23, 0.29) + vec3(0.22, 0.07, 0.0) * t2 * (1.0 - night), vec3(0.070, 0.085, 0.145), night);
		vec3 hi = mix(vec3(0.085, 0.095, 0.150), vec3(0.008, 0.012, 0.030), night);
		vec3 oc = mix(lo, hi, smoothstep(0.02, 0.55, h));
		c = oc * mix(0.70, 1.30, deck * smoothstep(0.0, 0.10, h) + 0.25 * (1.0 - smoothstep(0.0, 0.10, h)));
	}
	if (d.y < 0.0) {
		c = mix(c, mix(vec3(0.05, 0.045, 0.075), vec3(0.012, 0.018, 0.045), night), smoothstep(0.0, -0.08, d.y));
	}
	return c;
}
