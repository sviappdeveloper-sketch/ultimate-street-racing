shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The guiding ribbon: one unbroken dark band with amber arrows flowing in the driving direction.
// UV = metres along, 0..1 up. UV2.x: 0 = ribbon, 1 = barrier face, 2 = plain dark parts.
uniform vec3 amber : source_color = vec3(1.0, 0.62, 0.06);
uniform float day = 0.0;
varying vec3 along;
varying vec3 at;

void vertex() {
	along = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float aa_step(float e, float v) {
	float w = fwidth(v) + 0.0005;
	return smoothstep(e - w, e + w, v);
}

void fragment() {
	vec3 base = vec3(0.012, 0.013, 0.018);
	vec3 glow = vec3(0.0);
	// the arrows run away from whoever looks at them, so every driver is shown the way on
	float way = dot(along, at - CAMERA_POSITION_WORLD) >= 0.0 ? 1.0 : -1.0;
	float x = UV.x;
	float v = UV.y;
	if (UV2.x < 0.5) {
		if (FRONT_FACING) {
			// two slim blades, then a gap; the tip leads
			float u = way * x + abs(v - 0.5) * 0.95;
			float p = 2.1;
			float f = fract((u - TIME * 2.6) / p);
			float soft = clamp(1.0 - fwidth(u / p) * 2.2, 0.0, 1.0);
			float e = fwidth(u / p) + 0.004;
			float a = smoothstep(0.0, e, f) * (1.0 - smoothstep(0.20, 0.20 + e, f));
			float b = smoothstep(0.29, 0.29 + e, f) * (1.0 - smoothstep(0.37, 0.37 + e, f));
			float blade = mix(0.29, a + b * 0.75, soft) * smoothstep(0.10, 0.13, v) * (1.0 - smoothstep(0.87, 0.90, v));
			float wave = 0.65 + 0.35 * sin((way * x - TIME * 9.0) * 0.32);
			float rim = 1.0 - smoothstep(0.035, 0.05, min(v, 1.0 - v));
			glow = amber * (blade * wave * 1.9 + rim * 1.5);
			glow = mix(glow, vec3(1.6, 1.35, 0.9), blade * wave * 0.22);
		}
	} else if (UV2.x < 1.5) {
		// graphite barrier with slanted white blocks and a thin light at its foot
		float d = fract((x + v * 0.55) / 1.8);
		float e = fwidth((x + v * 0.55) / 1.8) + 0.002;
		float s = smoothstep(0.0, e, d) * (1.0 - smoothstep(0.5, 0.5 + e, d));
		s = mix(0.5, s, clamp(1.0 - e * 2.0, 0.0, 1.0)) * smoothstep(0.30, 0.33, v) * (1.0 - smoothstep(0.86, 0.89, v));
		base = mix(vec3(0.030, 0.032, 0.040), vec3(0.72, 0.73, 0.74), s);
		glow = amber * (1.0 - smoothstep(0.05, 0.08, abs(v - 0.14))) * 1.3 + base * s * 0.10;
	}
	ALBEDO = base;
	EMISSION = glow * mix(1.0, 1.25, day);
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
}
