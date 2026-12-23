// Dusk sky shared by the sky shader and the water reflection (linear colours).
uniform sampler2D sky_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(-0.93, 0.07, -0.36);
uniform vec3 moon_dir = vec3(-0.27, 0.24, -0.93);
uniform float night = 0.0;
uniform float overcast = 0.0;

uniform vec3 hor_a = vec3(0.42, 0.17, 0.22);
uniform vec3 hor_b = vec3(1.55, 0.50, 0.09);
uniform vec3 low_a = vec3(0.17, 0.13, 0.33);
uniform vec3 low_b = vec3(0.62, 0.22, 0.22);
uniform vec3 mid_col = vec3(0.045, 0.085, 0.27);
uniform vec3 top_col = vec3(0.006, 0.014, 0.065);
uniform vec3 sun_glow = vec3(1.6, 0.7, 0.2);
uniform vec3 sun_core = vec3(3.0, 1.6, 0.6);
uniform vec3 lit_a = vec3(0.55, 0.19, 0.24);
uniform vec3 lit_b = vec3(1.7, 0.62, 0.16);
uniform vec3 cloud_dark = vec3(0.055, 0.045, 0.12);
uniform vec3 ground_col = vec3(0.05, 0.045, 0.075);
uniform float stars = 1.0;
uniform float cloud_bias = 0.0;
uniform vec3 night_lo = vec3(0.050, 0.085, 0.210);
uniform vec3 night_mid = vec3(0.012, 0.028, 0.105);
uniform vec3 night_top = vec3(0.002, 0.005, 0.028);
uniform vec3 town_glow = vec3(0.10, 0.045, 0.05);
uniform vec3 oc_lo = vec3(0.26, 0.23, 0.29);
uniform vec3 oc_hi = vec3(0.085, 0.095, 0.150);
uniform vec3 oc_warm = vec3(0.22, 0.07, 0.0);
uniform float aurora = 0.0;

float sky_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.17, 0.23));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

vec3 sky_color(vec3 d, float now) {
	float h = clamp(d.y, 0.0, 1.0);
	vec3 sd = normalize(sun_dir);
	vec2 fd = normalize(d.xz + vec2(1e-5));
	float toward = max(dot(fd, normalize(sd.xz)), 0.0);
	float t2 = toward * toward;
	vec3 horizon = mix(hor_a, hor_b, t2);
	vec3 low = mix(low_a, low_b, t2);
	vec3 mid = mid_col;
	vec3 top = top_col;
	vec3 c = mix(horizon, low, smoothstep(0.0, 0.11, h));
	c = mix(c, mid, smoothstep(0.08, 0.30, h));
	c = mix(c, top, smoothstep(0.27, 0.80, h));
	float sdot = max(dot(d, sd), 0.0);
	c += sun_glow * pow(sdot, 60.0) + sun_core * pow(sdot, 900.0);
	// clouds
	vec2 cuv = d.xz / (h + 0.16);
	float n = texture(sky_noise, cuv * vec2(0.055, 0.11)).g * 0.55 + texture(sky_noise, cuv * vec2(0.14, 0.23) + 0.31).r * 0.45;
	float cl = smoothstep(0.47 + cloud_bias, 0.72 + cloud_bias, n) * smoothstep(0.015, 0.10, h) * (1.0 - smoothstep(0.45, 0.85, h));
	float n2 = texture(sky_noise, cuv * vec2(0.14, 0.27) + 0.012 * sd.xz).g;
	vec3 lit = mix(lit_a, lit_b, t2) * (1.0 - smoothstep(0.1, 0.5, h) * 0.7);
	vec3 dark = cloud_dark;
	c = mix(c, mix(dark, lit, smoothstep(0.35, 0.75, n2)), cl * 0.85);
	// a few stars
	vec3 cell = floor(d * 260.0);
	float st = step(0.998, sky_hash(cell));
	c += vec3(0.55, 0.6, 0.75) * st * smoothstep(0.28, 0.6, h) * (1.0 - cl) * sky_hash(cell + 7.0) * stars;
	if (night > 0.5) {
		// deep blue night with a moon
		vec3 nc = mix(night_lo, night_mid, smoothstep(0.0, 0.25, h));
		nc = mix(nc, night_top, smoothstep(0.22, 0.85, h));
		// town glow on the horizon
		nc += town_glow * exp(-h * 14.0);
		if (aurora > 0.0) {
			// slow curtains of light: bright lower hem, long soft rays upwards
			float az = atan(d.x, d.z);
			float t = now * 0.035;
			float w = texture(sky_noise, vec2(az * 0.22 + t * 0.4, 0.31)).g;
			float w2 = texture(sky_noise, vec2(az * 0.55 - t, 0.67)).r;
			float rays = texture(sky_noise, vec2(az * 3.1 + t * 2.0, h * 0.25)).g;
			vec3 au = vec3(0.0);
			for (int i = 0; i < 2; i++) {
				float base = 0.07 + 0.17 * float(i) + (w - 0.5) * 0.34 + (w2 - 0.5) * 0.13 * float(1 - i * 2);
				float up = h - base;
				float band = smoothstep(-0.015, 0.012, up) * exp(-max(up, 0.0) * (i == 0 ? 9.0 : 6.0));
				vec3 cc = mix(vec3(0.08, 0.95, 0.42), vec3(0.45, 0.16, 0.85), smoothstep(0.02, 0.22, up));
				au += cc * band * (0.25 + 1.3 * smoothstep(0.35, 0.75, rays)) * (i == 0 ? 0.85 : 0.5) * smoothstep(0.25, 0.6, w2 + w * 0.3);
			}
			nc += au * aurora * (0.55 + 0.45 * smoothstep(0.3, 0.7, texture(sky_noise, vec2(atan(d.x, d.z) * 0.16 + now * 0.006, 0.13)).r));
		}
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
		vec3 lo = mix(oc_lo + oc_warm * t2 * (1.0 - night), vec3(0.070, 0.085, 0.145), night);
		vec3 hi = mix(oc_hi, vec3(0.008, 0.012, 0.030), night);
		vec3 oc = mix(lo, hi, smoothstep(0.02, 0.55, h));
		c = oc * mix(0.70, 1.30, deck * smoothstep(0.0, 0.10, h) + 0.25 * (1.0 - smoothstep(0.0, 0.10, h)));
	}
	if (d.y < 0.0) {
		c = mix(c, mix(ground_col, vec3(0.012, 0.018, 0.045), night), smoothstep(0.0, -0.08, d.y));
	}
	return c;
}
