shader_type spatial;
render_mode cull_back;
#include "res://shaders/color.gdshaderinc"
#include "res://shaders/lamps.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float track_len = 3335.0;
uniform float crosswalks[5];
uniform float wetness = 0.0;
uniform float night = 0.0;
uniform float dry_rough = 0.46;
uniform float lamp_on = 1.0;
uniform vec3 base_mul = vec3(1.0);
uniform vec3 kerb_a = vec3(0.55, 0.015, 0.012);
uniform vec3 kerb_b = vec3(0.65, 0.65, 0.62);
uniform vec3 drift_col = vec3(0.5);       // linear: sand or snow blown over the edges
uniform float drift_amt = 0.0;
uniform float snow = 0.0;
uniform float dry = 0.0;          // 1 = bone dry day: matt, warm grey, no sky mirror, no puddles
uniform float patches = 0.0;      // extra repair patches (old town streets)

varying vec3 v_right;
varying vec3 v_up;
varying vec3 v_pos;
varying vec3 v_flags;

void vertex() {
	v_right = (MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz;
	v_up = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_flags = COLOR.rgb;   // lamps, tunnel, bridge
}

float band(float d, float half_w, float fw) {
	return clamp((half_w - abs(d)) / max(fw, 0.001) + 0.5, 0.0, 1.0);
}

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Raindrop hits in a grid of cells: xy = surface slope of the spreading ring, z = the brief flash of the splash.
vec3 ripple(vec2 p, float aa) {
	vec2 cell = floor(p);
	float clock = TIME * 1.7 + hash12(cell) * 7.0;
	float t = fract(clock);
	float h = hash12(cell + floor(clock) * 0.37);
	if (h < 0.45) {
		return vec3(0.0);
	}
	vec2 c = vec2(0.25 + 0.5 * hash12(cell + floor(clock) + 2.1), 0.25 + 0.5 * hash12(cell + floor(clock) + 5.3));
	vec2 q = fract(p) - c;
	float d = length(q);
	float ring = (1.0 - smoothstep(0.0, 0.035 + aa, abs(d - t * 0.24))) * (1.0 - t);
	float flash = (1.0 - smoothstep(0.015, 0.045 + aa, d)) * step(t, 0.18);
	return vec3(q / max(d, 0.001) * ring * sign(d - t * 0.24), flash);
}

void fragment() {
	float lat = UV.x;
	float s = UV.y;
	float hw = UV2.x;
	float kerb = UV2.y;
	float fl = fwidth(lat);
	float fs = fwidth(s);
	vec2 wp = vec2(lat, s);
	vec4 n_big = texture(noise_tex, v_pos.xz / 47.0);
	vec4 n_mid = texture(noise_tex, v_pos.xz / 13.0);
	float grain = texture(noise_tex, v_pos.xz / 3.1).b;

	vec3 col = vec3(0.058, 0.057, 0.062) * (0.75 + 0.5 * n_mid.g) + vec3(0.03) * (grain - 0.5);
	// repaired patches and seams
	vec2 pc = floor(vec2(lat / 3.4, s / 11.0));
	float patch_on = step(0.93 - patches * 0.22, hash12(pc));
	col *= 1.0 - patch_on * (hash12(pc + 7.0) > 0.7 ? -0.22 : 0.14 + patches * 0.12);
	col *= 1.0 - 0.5 * band(mod(s, 38.0) - 19.0, 0.04, fs);
	col *= 1.0 - 0.3 * band(lat - 1.7 + (n_mid.g - 0.5) * 0.7, 0.025, fl) * step(0.55, n_big.g);
	// rubbered-in tyre lanes
	float groove = exp(-pow(abs(lat) - hw * 0.34, 2.0) * 1.3) + exp(-pow(abs(lat) - hw * 0.64, 2.0) * 1.3);
	col *= 1.0 - 0.16 * groove;

	float rain = wetness * (1.0 - v_flags.g);
	if (dry > 0.0) {
		col *= mix(vec3(1.0), vec3(1.62, 1.52, 1.38), dry);
		// visible stones, gone before they could shimmer in the distance
		float agg = texture(noise_tex, v_pos.xz / 0.83).b;
		col *= 1.0 + (agg - 0.5) * 0.85 * dry * clamp(1.0 - max(fl, fs) * 9.0, 0.0, 1.0);
		// old braking marks
		vec2 sc = vec2(floor(s / 46.0), floor((lat + hw) / (hw * 0.5)));
		float h = hash12(sc + 3.7);
		if (h > 0.72) {
			float mid = (sc.y + 0.5) * hw * 0.5 - hw + (h - 0.86) * 4.0 + sin(s * 0.05 + h * 40.0) * 0.5;
			float along = smoothstep(2.0, 12.0, mod(s, 46.0)) * (1.0 - smoothstep(24.0, 44.0, mod(s, 46.0)));
			float two = band(abs(lat - mid) - 0.8, 0.13, fl);
			col *= 1.0 - 0.38 * two * along * dry;
		}
	}
	float puddle = smoothstep(0.54 - 0.12 * rain, 0.70 - 0.10 * rain, n_big.r * 0.8 + n_mid.r * 0.25) * (1.0 - v_flags.g) * (1.0 - dry);
	float rough = mix(mix(mix(dry_rough, 0.95, dry), 0.17, rain), 0.05, puddle);
	col *= 1.0 - 0.45 * puddle;
	col *= 1.0 - 0.28 * rain;

	col *= base_mul;

	// paint
	float paint = 0.0;
	paint = max(paint, band(abs(lat) - (hw - 0.55), 0.09, fl));
	float dash = band(mod(s, 9.0) - 2.0, 2.0, fs) * step(s, track_len - 48.0);
	paint = max(paint, band(abs(lat) - hw / 3.0, 0.08, fl) * dash);
	for (int i = 0; i < 5; i++) {
		float ds = s - crosswalks[i];
		if (abs(ds) < 6.0) {
			float zebra = band(ds, 2.2, fs) * band(mod(lat, 1.3) - 0.65, 0.34, fl) * step(abs(lat), hw - 1.0);
			paint = max(paint * step(3.4, abs(ds)), zebra);
			paint = max(paint, band(ds + 3.6, 0.22, fs) * step(abs(lat), hw - 0.6));
		}
	}
	// grid slots behind the start line
	float back = track_len - s;
	if (back > 2.0 && back < 46.0) {
		float g = mod(back - 3.0, 9.0);
		float lane = abs(abs(lat) - 3.2);
		paint = max(paint, band(g - 0.2, 0.14, fs) * step(lane, 1.4));
		paint = max(paint, band(lane - 1.4, 0.07, fl) * step(g, 1.6));
	}
	paint *= 0.82 + 0.3 * grain;
	vec3 white = vec3(0.62, 0.62, 0.58);
	col = mix(col, white, paint);
	rough = mix(rough, 0.3, paint);
	// chequered start line
	float sd = s > track_len * 0.5 ? s - track_len : s;
	float chk_on = band(sd, 1.5, fs) * step(abs(lat), hw - 0.1);
	float chk = mod(floor(lat / 0.75) + floor(sd / 0.75), 2.0);
	col = mix(col, mix(vec3(0.015), vec3(0.75), chk), chk_on);
	// kerbs in corners
	float kz = band(abs(lat) - (hw - 0.55), 0.55, fl) * step(0.5, abs(kerb));
	float stripe = step(1.6, mod(s, 3.2));
	vec3 kcol = mix(kerb_a, kerb_b, stripe);
	col = mix(col, kcol, kz);
	rough = mix(rough, 0.28, kz);
	// bridge expansion joints
	float joint = band(mod(s, 25.0) - 12.5, 0.22, fs) * v_flags.b;
	col = mix(col, vec3(0.12, 0.125, 0.13), joint);

	// drifts along the edges, a dusting between the wheel tracks when it snows
	if (drift_amt > 0.0 || snow > 0.0) {
		float ragged = (n_mid.g - 0.5) * 2.6 + (grain - 0.5) * 1.4;
		float edge = smoothstep(hw - 2.2, hw + 0.2, abs(lat) + ragged) * max(drift_amt, snow);
		float dust = snow * smoothstep(0.35, 0.75, n_mid.r) * (1.0 - min(groove, 1.0)) * 0.55;
		float cover = clamp(edge + dust, 0.0, 0.92) * (1.0 - v_flags.g);
		vec3 dc = mix(drift_col, vec3(0.62, 0.66, 0.74), step(0.01, snow));
		col = mix(col, dc * (0.75 + 0.5 * grain), cover);
		rough = mix(rough, 0.7, cover);
		paint *= 1.0 - cover * 0.7;
		kz *= 1.0 - cover * 0.7;
	}

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.12, dry);
	vec3 nm = texture(normal_tex, v_pos.xz / 2.6).rgb;
	NORMAL_MAP = mix(nm, vec3(0.5, 0.5, 1.0), max(puddle * 0.93, paint * 0.5));
	NORMAL_MAP_DEPTH = mix(0.75, 1.0, dry);
	float splash = 0.0;
	if (rain > 0.01) {
		float near_f = 1.0 - smoothstep(7.0, 20.0, distance(INV_VIEW_MATRIX[3].xyz, v_pos));
		if (near_f > 0.0) {
			vec2 rc = v_pos.xz * 3.3;
			float aa = min(fwidth(rc.x) + fwidth(rc.y), 0.08);
			vec3 rp = ripple(rc, aa) + ripple(rc * 0.77 + 17.3, aa);
			NORMAL_MAP.xy += rp.xy * 0.16 * near_f * (0.3 + 0.7 * puddle);
			splash = rp.z * near_f;
		}
	}

	// ---- fake lights
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 v = normalize(cam - v_pos);
	vec3 up = normalize(v_up);
	vec3 rt = normalize(v_right);
	vec3 fw = cross(up, rt);
	vec3 r = reflect(-v, up);
	r += rt * (n_mid.b - 0.5) * 0.02 * (1.0 - puddle) + up * (grain - 0.5) * 0.02 * (1.0 - puddle);
	float ry = max(dot(r, up), 0.015);
	float fres = 0.08 + 0.92 * pow(1.0 - clamp(dot(v, up), 0.0, 1.0), 4.0);
	float wet = mix(mix(0.28, 0.75, rain), 1.0, puddle) * (1.0 - 0.8 * dry);
	vec3 emit = vec3(0.0);
	if (v_flags.r > 0.01) {
		float pool = lamp_pool(lat, s, hw) * v_flags.r * (1.0 + 0.35 * night) * lamp_on;
		emit += (col * 3.6 + vec3(0.006)) * LAMP_COL * pool * (1.0 - paint * 0.65);
		float t = 8.0 / ry;
		float hl = lat + dot(r, rt) * t;
		float hs = s + dot(r, fw) * t;
		float streak = 0.0;
		for (int i = 0; i < 2; i++) {
			float side = i == 0 ? 1.0 : -1.0;
			float off = i == 0 ? 16.0 : 48.0;
			float ds = mod(hs - off + 32.0, 64.0) - 32.0;
			float dl = hl - side * (hw - 1.0);
			streak += exp(-(dl * dl / 0.5 + ds * ds / 22.0));
		}
		emit += LAMP_COL * streak * wet * fres * 3.2 * (1.0 + 0.9 * rain) * v_flags.r * smoothstep(0.015, 0.06, ry) * lamp_on;
	}
	if (v_flags.g > 0.01) {
		float ds = mod(s, 6.0) - 3.0;
		float near = 0.75 + 0.45 * exp(-ds * ds * 0.35);
		emit += col * vec3(1.0, 0.72, 0.42) * near * 1.1 * v_flags.g;
		float t = 7.0 / ry;
		float hl = abs(lat + dot(r, rt) * t) - 4.0;
		float hs = mod(s + dot(r, fw) * t, 6.0) - 3.0;
		float streak = exp(-hl * hl * 3.0) * exp(-hs * hs * 0.8);
		emit += vec3(1.0, 0.8, 0.55) * streak * fres * 0.8 * v_flags.g;
	}
	if (v_flags.b > 0.01) {
		// coloured bridge lighting spilling on the deck edges
		float edge = smoothstep(hw - 4.0, hw, abs(lat));
		vec3 bc = mix(vec3(0.15, 0.3, 1.0), vec3(0.8, 0.1, 0.8), 0.5 + 0.5 * sin(s * 0.02 + TIME * 0.6));
		emit += bc * edge * edge * (0.05 + 0.25 * puddle * fres) * v_flags.b;
	}
	// markings stay legible in the dark and the wet
	emit += (paint * white * 0.05 + kz * kcol * 0.06) * (1.0 - v_flags.g) * (1.0 + 0.9 * night + 0.5 * rain);
	emit += mix(vec3(0.22, 0.25, 0.34), vec3(0.12, 0.17, 0.30), night) * splash;
	// low sky sheen on the wet surface
	emit += mix(vec3(0.040, 0.038, 0.055), vec3(0.020, 0.028, 0.058), night) * rain * fres * wet;
	EMISSION = emit;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
