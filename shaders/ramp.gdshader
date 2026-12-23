shader_type spatial;
#include "res://shaders/color.gdshaderinc"
// Show ramp. Deck: UV = (-1..1 across, metres along). Wall: UV.x = 2 - height. Lip face: UV.x >= 3.
// UV2 = (length, roll direction); COLOR.g = 1 for roll ramps.
varying float v_roll;

void vertex() {
	v_roll = COLOR.g;
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float len = UV2.x;
	vec3 accent = mix(vec3(1.0, 0.20, 0.004), vec3(0.45, 0.015, 1.0), step(0.5, v_roll));
	vec3 col;
	vec3 emit;
	float rough = 0.35;
	if (x <= 1.02) {
		float fy = fwidth(y);
		// steel plates
		float seam = step(0.96, fract(y / 1.75));
		col = vec3(0.035, 0.037, 0.05) * (1.0 - seam * 0.6);
		float skew = x * UV2.y * 0.9;
		float t = fract((y + abs(x) * 1.7 + skew) / 3.2);
		float aw = max(fy / 3.2, 0.01);
		float chev = smoothstep(0.0, aw, t) * (1.0 - smoothstep(0.46 - aw, 0.46 + aw, t)) * step(abs(x), 0.78);
		float run = pow(0.5 + 0.5 * sin((y / len) * 9.0 - TIME * 9.0), 4.0);
		col = mix(col, accent * 0.5, chev);
		emit = accent * chev * (0.55 + 1.6 * run) * (1.0 - 0.3 * step(0.5, v_roll));
		// hazard edges
		float edge = step(0.82, abs(x));
		float hz = step(0.5, fract((y + abs(x) * 2.0) / 1.3));
		vec3 ec = mix(vec3(0.012), vec3(0.85, 0.55, 0.01), hz);
		col = mix(col, ec, edge);
		emit = mix(emit, ec * 0.45, edge);
		float rail = step(abs(abs(x) - 0.81), 0.022);
		emit += vec3(0.8, 0.9, 1.0) * rail * 1.4;
		float lip = smoothstep(len - 0.7 - fy, len - 0.7 + fy, y);
		col = mix(col, vec3(0.7), lip);
		emit = mix(emit, accent * 1.6 + vec3(0.25), lip);
	} else if (x < 2.6) {
		float h = 2.0 - x;
		float hz = step(0.5, fract((y + h * 1.4) / 1.4));
		col = vec3(0.05, 0.052, 0.07);
		emit = accent * hz * 0.22 * step(h, 0.9);
		emit += accent * step(0.06, h) * step(h, 0.13) * 2.2;
		rough = 0.5;
	} else {
		float hz = step(0.5, fract(y * 3.0 + (x - 3.0) * 3.0));
		col = mix(vec3(0.012), vec3(0.6, 0.38, 0.01), hz);
		emit = col * 0.5;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.3;
	EMISSION = emit;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
