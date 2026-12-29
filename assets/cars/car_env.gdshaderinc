global uniform float car_env_mix;                 // 1 in the daylight motorway world
global uniform sampler2D car_env_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
global uniform vec3 car_env_shift;

// Photo-like surroundings: panorama of the motorway (sky, trees, road). Sharp when lod is 0.
vec3 real_env(vec3 r, vec3 wp, float lod) {
	vec2 uv = vec2((atan(r.x, -r.z) - car_env_shift.x) / 6.28318531 + 0.5, acos(clamp(r.y, -1.0, 1.0)) / 3.14159265);
	vec3 c = textureLod(car_env_tex, uv, lod).rgb;
	return c * c * 8.0;
}

// Cheap analytic environment: dusk sky, sun side and rows of street lights that slide over the body as it moves.
const vec3 SUN = vec3(-0.80, 0.25, 0.50);

vec3 fake_env(vec3 r, vec3 wp) {
	if (car_env_mix > 0.5) {
		return real_env(r, wp, 0.0);
	}
	float h = r.y;
	vec3 sky = mix(vec3(1.0, 0.50, 0.32), vec3(0.16, 0.26, 0.72), smoothstep(-0.02, 0.55, h));
	float sd = max(dot(r, normalize(SUN)), 0.0);
	sky += vec3(1.0, 0.55, 0.25) * (pow(sd, 5.0) * 0.8 + pow(sd, 60.0) * 3.0);
	vec3 ground = mix(vec3(0.10, 0.08, 0.13), vec3(0.28, 0.17, 0.16), smoothstep(-0.5, 0.0, h));
	vec3 c = mix(ground, sky, smoothstep(-0.10, 0.12, h));
	// lit windows and shops as a broken band just above the horizon
	float az = atan(r.x, r.z) * 7.0 + (wp.x + wp.z) * 0.05;
	float band = smoothstep(0.02, 0.06, h) * (1.0 - smoothstep(0.16, 0.24, h));
	c += vec3(1.0, 0.72, 0.42) * band * smoothstep(0.1, 0.7, sin(az) * sin(az * 2.3 + 1.0)) * 0.9;
	// overhead lamps: intersect with a plane 7 m up
	if (h > 0.12) {
		vec2 p = wp.xz + r.xz / h * 7.0;
		vec2 g = abs(fract(p / vec2(16.0, 22.0)) - 0.5) * vec2(16.0, 22.0);
		float l = smoothstep(3.2, 1.2, g.x) * smoothstep(4.6, 2.6, g.y);
		c += vec3(1.0, 0.88, 0.72) * l * 1.6 * smoothstep(0.12, 0.35, h);
	}
	return c;
}

// Showroom: one large soft box overhead, a long light panel along each flank and a low horizon glow.
// Edges are wide and soft on purpose: they draw the shape of the panels without showing their triangles.
vec3 studio_env(vec3 r) {
	float h = r.y;
	vec3 c = mix(vec3(0.020, 0.022, 0.030), vec3(0.11, 0.125, 0.16), smoothstep(-0.35, 0.5, h));
	if (h > 0.05) {
		vec2 p = abs(r.xz) / h * 4.0;
		float box = smoothstep(2.6, 0.9, p.x) * smoothstep(5.2, 2.6, p.y);
		float slit = 1.0 - 0.55 * smoothstep(0.42, 0.12, abs(p.x - 0.75));
		c += vec3(0.90, 0.95, 1.0) * box * slit * 1.35;
	}
	float side = smoothstep(0.35, 0.85, abs(r.x));
	float panel = smoothstep(0.03, 0.16, h) * smoothstep(0.52, 0.26, h);
	c += mix(vec3(1.0, 0.84, 0.66), vec3(0.72, 0.84, 1.0), smoothstep(-0.4, 0.4, r.x)) * side * panel * 1.25;
	float ends = smoothstep(0.55, 0.95, abs(r.z)) * smoothstep(0.0, 0.12, h) * smoothstep(0.40, 0.2, h);
	c += vec3(0.85, 0.92, 1.0) * ends * 0.7;
	return c;
}
