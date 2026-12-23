// Fake street lamps: heads every 32 m, alternating sides (must match TrackWorld.LAMP_STEP).
const vec3 LAMP_COL = vec3(1.0, 0.56, 0.22);

float lamp_pool(float lat, float s, float hw) {
	float acc = 0.0;
	for (int i = 0; i < 2; i++) {
		float side = i == 0 ? 1.0 : -1.0;
		float off = i == 0 ? 16.0 : 48.0;
		float ds = mod(s - off + 32.0, 64.0) - 32.0;
		float dl = lat - side * (hw - 2.2);
		acc += exp(-(dl * dl / 34.0 + ds * ds / 52.0));
	}
	return acc;
}
