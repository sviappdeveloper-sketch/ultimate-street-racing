// All shaders compute in linear light. The Compatibility renderer expects sRGB from
// ALBEDO / EMISSION / sky COLOR and does not linearise source_color samples.
vec3 out_col(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
#else
	return c;
#endif
}

vec3 tex_lin(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pow(c, vec3(2.2));
#else
	return c;
#endif
}
