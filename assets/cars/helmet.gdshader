shader_type spatial;
// helmet shell with six own paint designs; the mesh origin is the head centre, -z is the face
uniform vec3 base : source_color = vec3(0.85, 0.86, 0.9);
uniform vec3 accent : source_color = vec3(0.85, 0.08, 0.05);
uniform int style = 0;
varying vec3 p;

void vertex() {
	p = VERTEX;
}

float band(float v, float c, float w) {
	float aa = fwidth(v) + 0.0004;
	return 1.0 - smoothstep(w - aa, w + aa, abs(v - c));
}

void fragment() {
	vec3 q = p / 0.14;      // roughly the unit sphere
	float m = 0.0;
	if (style == 0) {          // centre stripe with pinlines
		m = max(band(q.x, 0.0, 0.17), band(abs(q.x), 0.29, 0.03));
		m *= step(0.0, q.y + 0.1);
	} else if (style == 1) {   // swept side flashes
		float v = q.y - 0.05 + q.z * 0.45;
		m = max(band(v, 0.0, 0.16), band(v, 0.30, 0.05)) * step(0.4, abs(q.x));
	} else if (style == 2) {   // chequered crown band
		float a = atan(q.x, -q.z) * 5.0;
		float k = step(0.0, sin(a * 3.14159 / 1.6)) ;
		float r = step(0.62, q.y);
		float row = band(q.y, 0.62, 0.09) * k + band(q.y, 0.80, 0.09) * (1.0 - k);
		m = max(row, r * step(0.9, q.y));
	} else if (style == 3) {   // falcon chevrons over the brow
		float v = q.y - abs(q.x) * 0.75;
		m = max(band(v, 0.58, 0.09), band(v, 0.30, 0.05)) * step(q.z, 0.35);
		m = max(m, band(v, -0.55, 0.07) * step(0.2, q.z));
	} else if (style == 4) {   // two tone: dark lower half, split by a thin line
		float v = q.y + q.z * 0.28 + 0.08;
		m = max(1.0 - smoothstep(-0.02, 0.02, v), band(v, 0.13, 0.035));
	} else {                   // lightning down each side
		float zig = abs(fract(q.z * 1.6) - 0.5) * 0.45;
		m = band(q.y - zig + 0.02, 0.0, 0.10) * step(0.45, abs(q.x));
		m = max(m, band(abs(q.x), 0.12, 0.045) * step(0.3, q.y));
	}
	ALBEDO = mix(base, accent, clamp(m, 0.0, 1.0));
	METALLIC = 0.35;
	ROUGHNESS = 0.22;
	CLEARCOAT = 0.8;
	CLEARCOAT_ROUGHNESS = 0.05;
	EMISSION = ALBEDO * 0.07;
}
