shader_type spatial;
#include "res://shaders/color.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D interior : source_color, filter_linear_mipmap;
uniform float lit_ratio = 0.40;
uniform float energy = 1.15;
uniform float base_glow = 1.0;

varying vec4 v_col;
varying vec3 v_pos;
varying vec3 v_nrm;

void vertex() {
	v_col = COLOR;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// UV in window units (v grows downward), UV2 = (style 0..3, seed)
	int style = int(UV2.x + 0.5);
	vec2 origin = vec2(float(style % 2), float(style / 2)) * 0.5;
	vec2 tuv = origin + clamp(fract(UV / 4.0), 0.004, 0.996) * 0.5;
	vec4 t = textureGrad(atlas, tuv, dFdx(UV / 8.0), dFdy(UV / 8.0));
	vec2 win = floor(UV);
	float seed = floor(UV2.y * 97.0);
	float h = hash12(win + seed);
	float h2 = hash12(win.yx + seed * 0.7 + 13.0);
	float h3 = hash12(win + seed * 1.3 + 41.0);
	float h4 = hash12(win.yx + seed * 2.1 + 7.0);
	float blur = clamp(max(fwidth(UV.x), fwidth(UV.y)) * 2.2 - 0.45, 0.0, 1.0);

	// position inside this style's glazing, 0..1
	vec4 rects[4] = vec4[](vec4(40.0, 30.0, 88.0, 98.0), vec4(3.0, 8.0, 125.0, 104.0), vec4(18.0, 24.0, 110.0, 100.0), vec4(47.0, 41.0, 81.0, 87.0));
	vec4 rc = rects[style] / 128.0;
	vec2 g = clamp((fract(UV) - rc.xy) / (rc.zw - rc.xy), 0.0, 1.0);

	// the room is set back behind the glass: shift it with the view direction
	vec3 n = normalize(v_nrm);
	vec3 v = normalize(INV_VIEW_MATRIX[3].xyz - v_pos);
	vec3 tg = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec2 par = vec2(-dot(v, tg), v.y) / max(dot(v, n), 0.35);
	vec2 room = clamp((g - 0.5) * 0.72 + 0.5 + par * 0.17, 0.02, 0.98);
	if (h4 > 0.5) {
		room.x = 1.0 - room.x;
	}
	vec2 cell = vec2(floor(h3 * 4.0), floor(h4 * 4.0));
	float inside = tex_lin(textureGrad(interior, (cell + room) / 4.0, dFdx(UV / 5.0), dFdy(UV / 5.0)).rgb).r;

	// lamp colour: amber, warm white, cool white, television blue; a few rose
	vec3 lc = vec3(1.0, 0.47, 0.13);
	if (h2 > 0.45) { lc = vec3(1.0, 0.72, 0.40); }
	if (h2 > 0.74) { lc = vec3(0.66, 0.78, 1.0); }
	if (h2 > 0.88) { lc = vec3(0.20, 0.35, 0.95); }
	if (h2 > 0.95) { lc = vec3(1.0, 0.40, 0.42); }
	float bright = mix(0.22, 1.05, h3 * h3);

	// curtains or blinds, on lit and dark windows alike
	float drape = 0.0;
	float folds = 1.0;
	if (h4 < 0.30) {
		float cw = 0.12 + 0.22 * h2;
		drape = max(1.0 - step(cw, g.x), step(1.0 - cw * (0.5 + h), g.x));
		folds = 0.72 + 0.28 * sin(g.x * 62.0);
	} else if (h4 < 0.48) {
		float drop = 0.2 + 0.6 * h3;
		drape = 1.0 - step(drop, g.y);
		folds = 0.65 + 0.35 * step(0.35, fract(g.y * 11.0));
	} else if (h4 < 0.55) {
		drape = 1.0;
		folds = 0.8 + 0.2 * sin(g.x * 40.0 + h * 6.0);
	}
	drape *= 1.0 - blur;
	float lit = step(h, lit_ratio);
	vec3 glow = lc * lit * bright * mix(inside * 1.15, 0.42 * folds, drape);
	// shadow of the reveal along the top and one side of the opening
	float reveal = mix(0.35, 1.0, smoothstep(0.0, 0.12, g.y)) * mix(0.6, 1.0, smoothstep(0.0, 0.10, g.x));
	glow *= mix(reveal, 0.9, blur);
	vec3 average = vec3(1.0, 0.62, 0.30) * lit_ratio * 0.34;
	glow = mix(glow, average, blur);

	float glass = t.a;
	vec3 wall = tex_lin(t.rgb) * pow(v_col.rgb, vec3(2.2)) * 1.3;
	// dirt and darkening streaks break up flat plaster
	wall *= 0.86 + 0.28 * hash12(floor(UV * vec2(2.0, 1.0)) * 0.37 + seed);
	vec3 pane = mix(vec3(0.012, 0.022, 0.045), vec3(0.055, 0.085, 0.15), (1.0 - g.y) * h2);
	pane = mix(pane, vec3(0.11, 0.09, 0.10) * folds * (0.4 + h), drape * (1.0 - lit));
	ALBEDO = mix(wall, pane * reveal, glass);
	ROUGHNESS = mix(0.85, mix(0.10, 0.8, drape), glass);
	METALLIC = glass * 0.35 * (1.0 - drape);
	// distant towns stay bright, windows next to the track stay below the cars
	float e = mix(energy, energy * 1.8, blur);
	float up = exp(UV.y * 0.9);
	EMISSION = glow * glass * e + (wall * vec3(1.0, 0.55, 0.25) * up * 0.38 + wall * 0.02) * base_glow;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
