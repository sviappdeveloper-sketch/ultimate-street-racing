shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform float sway = 0.03;
uniform float cut = 0.42;
uniform float px = 512.0;
varying float v_h;
varying vec3 v_w;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_h = fract(sin(dot(floor(w.xz * 10.0), vec2(0.129898, 0.78233))) * 437.585);
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.7 + w.x + VERTEX.y * 1.3) * sway * max(VERTEX.y, 0.0) * 0.12;
}

void fragment() {
	vec4 t = texture(tex, UV);
	// keep the leaf coverage in the smaller mips
	vec2 q = UV * px;
	float lod = 0.5 * log2(max(dot(dFdx(q), dFdx(q)), dot(dFdy(q), dFdy(q))) + 0.0001);
	ALPHA = clamp(t.a * (1.0 + clamp(lod, 0.0, 5.0) * 0.30), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = cut;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;          // the crown keeps its own round normals
	}
	vec3 c = t.rgb * COLOR.rgb * 1.3 * mix(vec3(0.80, 0.88, 0.80), vec3(1.20, 1.08, 0.92), v_h) * tint;
	ALBEDO = c;
	ROUGHNESS = 0.9;
	EMISSION = c * vec3(0.20, 0.22, 0.10);          // light shining through
}
