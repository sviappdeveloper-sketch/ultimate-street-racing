shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/color.gdshaderinc"

// Trees. UV2.x = 0 leaf card, 1 bark, 2 solid dark core; UV2.y = wind weight.
// COLOR = vertex shade * instance tint; INSTANCE_CUSTOM.r = warm light from the street below.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 leaf_mul = vec3(1.0);   // autumn or frosted leaves
uniform float glow_scale = 1.0;      // 0 by day
uniform float snow = 0.0;

varying float v_warm;
varying float v_h;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = wp.x * 0.31 + wp.z * 0.23;
	float w = UV2.y;
	VERTEX.x += (sin(TIME * 1.5 + ph) * 0.09 + sin(TIME * 4.3 + ph * 4.0) * 0.025) * w;
	VERTEX.z += cos(TIME * 1.2 + ph) * 0.06 * w;
	v_warm = INSTANCE_CUSTOM.r;
	v_h = VERTEX.y;
}

void fragment() {
	vec4 t = texture(atlas, UV);
	vec3 c = tex_lin(t.rgb);
	float a = 1.0;
	if (UV2.x > 0.5) {
		c = mix(c, vec3(dot(c, vec3(0.33))), 0.45);
	}
	if (UV2.x < 0.5) {
		// keep the leaf coverage in the smaller mips
		vec2 px = UV * 1024.0;
		float lod = 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px))) + 0.0001);
		a = t.a * (1.0 + clamp(lod, 0.0, 5.0) * 0.32);
	} else if (UV2.x > 1.5) {
		c = vec3(0.020, 0.045, 0.024);
	}
	if (UV2.x < 0.5) {
		c *= leaf_mul;
		c = mix(c, vec3(0.62, 0.68, 0.80), snow * smoothstep(0.02, 0.16, dot(t.rgb, vec3(0.33))) * 0.75);
	}
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	// undo the back-face flip: normals are spherical around the crown
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 alb = c * pow(COLOR.rgb, vec3(2.2)) * (UV2.x > 0.5 && UV2.x < 1.5 ? 0.6 : 1.0);
	ALBEDO = alb;
	ROUGHNESS = 0.95;
	float low = 1.0 - smoothstep(1.5, 6.5, v_h);
	EMISSION = alb * (vec3(0.07, 0.09, 0.15) + vec3(1.0, 0.52, 0.18) * v_warm * (0.12 + 1.3 * low)) * glow_scale;
	ALBEDO = out_col(ALBEDO);
	EMISSION = out_col(EMISSION);
}
