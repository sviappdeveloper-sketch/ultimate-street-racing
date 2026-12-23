shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled, blend_mix;
#include "res://shaders/color.gdshaderinc"
// Snow flakes or blowing sand in a box round the camera (same seed mesh as the rain).
uniform vec3 box = vec3(30.0, 14.0, 34.0);
uniform vec3 wind = vec3(0.6, -2.2, 0.3);
uniform float stretch = 0.0;     // 0 = round flake, >0 = streak length in metres
uniform float size = 0.035;
uniform float swirl = 0.6;
uniform vec3 tint = vec3(0.9, 0.93, 1.0);
uniform float alpha = 0.8;
uniform float density = 0.7;
uniform float open_sky = 1.0;

varying float v_a;

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
	vec3 centre = cam + fwd * box.z * 0.38;
	float speed = 0.75 + UV2.y * 0.5;
	vec3 drift = wind * TIME * speed + vec3(sin(TIME * 1.3 + VERTEX.x * 40.0), 0.0, cos(TIME * 1.1 + VERTEX.z * 33.0)) * swirl;
	vec3 p = mod(VERTEX * box + drift - centre, box) - box * 0.5 + centre;
	vec3 to_cam = cam - p;
	float dist = length(to_cam);
	float wid = (size * (0.6 + UV2.y * 0.8)) * (1.0 + dist * 0.03);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 wp = p + right * wid * UV.x + up * wid * (UV.y - 0.5) * 2.0;
	if (stretch > 0.0) {
		vec3 d = normalize(wind);
		vec3 side = normalize(cross(d, to_cam) + vec3(1e-4, 0.0, 0.0));
		wp = p + d * stretch * (0.5 + UV2.y) * (UV.y - 0.5) + side * wid * UV.x;
	}
	if (UV2.x > density) {
		wp = cam - fwd * 10.0;
	}
	v_a = smoothstep(1.4, 4.0, dist) * (1.0 - smoothstep(box.x * 0.35, box.x * 0.62, dist)) * open_sky;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec2 q = vec2(UV.x, UV.y * 2.0 - 1.0);
	ALBEDO = out_col(tint);
	ALPHA = v_a * alpha * clamp(1.0 - length(q), 0.0, 1.0) * 1.6;
}
