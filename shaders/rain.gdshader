shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;
#include "res://shaders/color.gdshaderinc"
// Falling streaks in a box that wraps round the camera. VERTEX = random seed, UV = quad corner.
uniform vec3 box = vec3(30.0, 16.0, 34.0);
uniform vec3 cam_vel;
uniform vec3 tint = vec3(0.42, 0.5, 0.66);
uniform float density = 0.7;
uniform float open_sky = 1.0;

varying float v_a;

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
	vec3 fall = vec3(1.4, -17.0 - UV2.y * 5.0, 0.6);
	vec3 centre = cam + fwd * box.z * 0.38;
	vec3 p = mod(VERTEX * box + fall * TIME - centre, box) - box * 0.5 + centre;
	// streaks lean with the drop's motion relative to the camera
	vec3 rel = fall - cam_vel;
	vec3 d = normalize(rel);
	float len = clamp(length(rel) * 0.024, 0.35, 1.3);
	vec3 to_cam = cam - p;
	vec3 side = normalize(cross(d, to_cam) + vec3(1e-4, 0.0, 0.0));
	float dist = length(to_cam);
	float wid = 0.005 + dist * 0.00055;
	vec3 wp = p + d * len * (UV.y - 0.5) + side * wid * UV.x;
	if (UV2.x > density) {
		wp = cam - fwd * 10.0;
	}
	v_a = smoothstep(1.2, 4.0, dist) * (1.0 - smoothstep(box.x * 0.35, box.x * 0.62, dist)) * open_sky;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	float a = v_a * (1.0 - abs(UV.x)) * sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	ALBEDO = tint * a * 0.75;
	ALBEDO = out_col(ALBEDO);
}
