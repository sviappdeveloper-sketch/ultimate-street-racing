shader_type spatial;
#include "res://assets/cars/car_env.gdshaderinc"
uniform vec3 paint : source_color = vec3(0.02, 0.3, 1.0);
uniform vec3 paint2 : source_color = vec3(0.9, 0.9, 0.92);   // stripe colour
uniform int stripe = 0;          // 0 none, 1 twin, 2 offset, 3 side sweep, 4 nose chevrons, 5 two tone
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float gloss = 1.0;
uniform float studio = 0.0;     // 1 in the garage studio
varying vec3 wpos;
varying vec3 lpos;
varying vec3 lnrm;

float h3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float band(float v, float c, float w) {
	float aa = fwidth(v) + 0.0005;
	return 1.0 - smoothstep(w - aa, w + aa, abs(v - c));
}

float stripes(vec3 p, vec3 n) {
	if (stripe == 1) {
		return max(band(abs(p.x), 0.175, 0.095), band(abs(p.x), 0.31, 0.018));
	} else if (stripe == 2) {
		return max(band(p.x, -0.45, 0.155), band(p.x, -0.21, 0.022));
	} else if (stripe == 3) {
		float side = smoothstep(0.35, 0.6, abs(n.x));
		float v = p.y - (0.46 + (p.z + 2.3) * 0.065);
		return max(band(v, 0.0, 0.075), band(v, 0.125, 0.020)) * side;
	} else if (stripe == 4) {
		float v = -p.z - abs(p.x) * 0.95;
		return max(band(v, 0.95, 0.14), band(v, 0.55, 0.07)) * step(p.z, 0.0);
	} else if (stripe == 5) {
		float aa = fwidth(p.y) + 0.0005;
		float low = 1.0 - smoothstep(0.43 - aa, 0.43 + aa, p.y);
		float roof = smoothstep(1.0 - aa, 1.0 + aa, p.y + p.z * 0.02);
		return max(max(low, roof), band(p.y, 0.475, 0.012));
	}
	return 0.0;
}

void vertex() {
	if (damage > 0.001) {
		// dents: push panels towards the middle of the car (position only, so seams stay closed)
		float d = smoothstep(0.52, 0.86, vnoise(VERTEX * 3.1)) * damage;
		vec3 to_axis = normalize(vec3(-VERTEX.x, (0.6 - VERTEX.y) * 0.5, -VERTEX.z * 0.12) + vec3(0.0001));
		VERTEX += to_axis * d * 0.085;
	}
	lpos = VERTEX;
	lnrm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 nv = NORMAL;
	float dent = 0.0;
	if (damage > 0.001) {
		dent = smoothstep(0.52, 0.86, vnoise(lpos * 3.1)) * damage;
		vec3 j = vec3(vnoise(lpos * 9.0), vnoise(lpos * 9.0 + 17.0), vnoise(lpos * 9.0 + 41.0)) - 0.5;
		nv = normalize(NORMAL + (VIEW_MATRIX * vec4(j, 0.0)).xyz * dent * 0.6);
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(nv, 0.0)).xyz);
	// tiny bevels would sparkle: fade the mirror where the normal turns within a pixel or two
	float calm = 1.0 - smoothstep(0.12, 0.6, length(fwidth(n)));
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 r = reflect(v, n);
	float ndv = abs(dot(v, n));
	float f = 0.05 + 0.70 * pow(1.0 - ndv, 6.0);
	vec3 e = fake_env(r, wpos);
	if (studio > 0.0) {
		e = mix(e, studio_env(r), studio);
	}
	vec3 col = stripe > 0 ? mix(paint, paint2, stripes(lpos, normalize(lnrm))) : paint;
	float gl = gloss;
	if (damage > 0.001) {
		float grime = smoothstep(0.20, 1.05, vnoise(lpos * 1.6) * 0.35 + vnoise(lpos * 14.0) * 0.35 + 0.30 + (0.55 - lpos.y) * 0.55) * damage;
		float scratch = step(0.80, vnoise(vec3(lpos.x * 4.0, lpos.y * 55.0, lpos.z * 5.0))) * smoothstep(0.55, 0.7, vnoise(lpos * 2.7 + 5.0)) * damage;
		col = mix(col, vec3(0.045, 0.036, 0.028), clamp(grime * 0.95 + dent * 0.35, 0.0, 0.9));
		col = mix(col, vec3(0.42, 0.43, 0.45), scratch * 0.85);
		gl *= 1.0 - clamp(grime + damage * 0.3, 0.0, 0.85);
	}
	if (car_env_mix > 0.5 && studio < 0.5) {
		// daylight: metallic base under a clear coat, lit by the real sun and sky, mirroring the panorama
		float fl = h3(floor(lpos * 900.0));
		float near = 1.0 - smoothstep(2.5, 7.0, length(wpos - CAMERA_POSITION_WORLD));
		vec3 soft = real_env(r, wpos, 4.5);
		float fr = 0.075 + 0.925 * pow(1.0 - ndv, 4.0);
		vec3 deep = col * mix(0.55, 1.0, ndv);
		NORMAL = nv;
		ALBEDO = deep * (0.50 + (fl - 0.5) * 0.16 * near * calm);
		METALLIC = 0.0;
		ROUGHNESS = mix(0.32, 0.7, clamp(1.0 - gl, 0.0, 1.0));
		SPECULAR = 0.55;
		EMISSION = (col * soft * (0.22 + 0.22 * fl * near) + e * fr * gl * 1.35) * mix(0.35, 1.0, calm);
	} else {
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	// metallic base: darker at grazing angles; pale paints are held back so that highlights still have room
	vec3 base = col * mix(0.60, 1.10, ndv) * mix(1.0, 0.66, smoothstep(0.35, 0.8, lum));
	// panels that mirror the road are darker than panels that mirror the sky: this is what gives the shape
	float mirrored_sky = smoothstep(-0.30, 0.22, r.y);
	base *= mix(0.42, 1.0, mirrored_sky);
	// a thin bright horizon line that runs along the flanks, strongest on dark paint
	float line = exp(-pow((r.y - 0.10) / 0.07, 2.0));
	vec3 coat = e * (0.035 + 0.30 * pow(1.0 - ndv, 3.0)) * mix(0.55, 1.0, mirrored_sky)
		+ vec3(0.75, 0.80, 1.0) * line * mix(0.08, 0.03, smoothstep(0.0, 0.6, lum));
	float up = n.y * 0.5 + 0.5;
	vec3 amb = mix(vec3(0.20, 0.15, 0.20), vec3(0.55, 0.60, 0.95), up);
	// neutral mid paints (grey) need their own lift or they read as black in the dusk
	base += col * 0.9 * smoothstep(0.025, 0.06, lum) * (1.0 - smoothstep(0.10, 0.2, lum));
	if (studio > 0.0) {
		// deep lacquer: a dark metallic base with a clear mirror on top, brightest where panels turn away
		float flake = vnoise(lpos * 420.0) * calm;
		vec3 deep = col * mix(0.26, 0.80, pow(ndv, 1.4)) * (0.92 + 0.22 * flake) * mix(0.45, 1.0, mirrored_sky);
		float fr = 0.055 + 0.80 * pow(1.0 - ndv, 4.0);
		NORMAL = nv;
		ALBEDO = mix(base * 0.72, deep, studio);
		METALLIC = 0.0;
		ROUGHNESS = 0.45;
		SPECULAR = 0.2;
		EMISSION = (col * e * 0.36 * mix(0.35, 1.0, ndv) + e * fr * gl) * mix(0.25, 1.0, calm);
	} else {
	NORMAL = nv;
	ALBEDO = base * 0.72;
	METALLIC = 0.0;
	ROUGHNESS = 0.42;
	SPECULAR = 0.2;
	EMISSION = base * amb * 0.07 + col * e * 0.20 * mix(0.5, 1.0, mirrored_sky) + (e * f * 0.4 + coat) * gl * calm;
	}
	}
}
