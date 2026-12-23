shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/color.gdshaderinc"
#include "res://shaders/sky_common.gdshaderinc"

uniform sampler2D normal_tex : repeat_enable, filter_linear_mipmap_anisotropic;
// bridge plane for its reflection: x, z from, z to, deck height
uniform vec4 bridge = vec4(420.0, -330.0, 200.0, 29.0);
uniform vec2 towers = vec2(-250.0, 50.0);
uniform vec3 deep_col = vec3(0.004, 0.014, 0.030);
uniform float shore_lights = 1.0;

varying vec3 v_pos;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(cam - v_pos);
	vec2 a = texture(normal_tex, v_pos.xz / 63.0 + TIME * vec2(0.012, 0.007)).rg - 0.5;
	vec2 b = texture(normal_tex, v_pos.zx / 23.0 - TIME * vec2(0.021, -0.011)).rg - 0.5;
	float dist = distance(cam, v_pos);
	float amp = 0.20 / (1.0 + dist * 0.004);
	vec3 n = normalize(vec3((a.x + b.x) * amp, 1.0, (a.y + b.y) * amp));
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	float fres = 0.06 + 0.94 * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 4.0);
	vec3 deep = deep_col * (1.0 - 0.75 * night);
	vec3 col = mix(deep, sky_color(r, TIME), fres);
	// glittering columns of shore light
	float az = atan(r.x, r.z) * 75.0;
	float cell = floor(az);
	float h = fract(sin(cell * 91.7) * 43758.5);
	float streak = step(0.62, h) * smoothstep(0.5, 0.1, abs(fract(az) - 0.5)) * smoothstep(0.16, 0.015, r.y) * smoothstep(0.0, 0.012, r.y);
	vec3 sc = h > 0.9 ? vec3(0.2, 0.7, 1.0) : (h > 0.82 ? vec3(1.0, 0.2, 0.5) : vec3(1.0, 0.55, 0.18));
	col += sc * streak * 0.75 * smoothstep(40.0, 220.0, dist) * shore_lights;
	// bridge deck and towers mirrored in the water
	if (abs(r.x) > 0.02) {
		float t = (bridge.x - v_pos.x) / r.x;
		if (t > 0.0) {
			float y = t * r.y;
			float z = v_pos.z + t * r.z + (a.x - b.y) * 30.0;
			y += (a.y + b.x) * 16.0;
			if (z > bridge.y && z < bridge.z) {
				float wv = 0.5 + 0.5 * sin(z * 0.02 + TIME * 0.7);
				vec3 bc = mix(vec3(0.1, 0.35, 1.0), vec3(0.9, 0.1, 0.75), wv);
				float deck = exp(-pow((y - bridge.w) / 4.0, 2.0));
				float tw = (exp(-pow((z - towers.x) / 4.0, 2.0)) + exp(-pow((z - towers.y) / 4.0, 2.0))) * step(y, 100.0);
				float cz = floor(z / 5.0);
				float glint = step(0.62, fract(sin(cz * 57.3) * 4375.85)) * smoothstep(0.5, 0.15, abs(fract(z / 5.0) - 0.5));
				col += bc * (deck * glint * 0.16 + tw * 0.4);
			}
		}
	}
	ALBEDO = col;
	ALBEDO = out_col(ALBEDO);
}
