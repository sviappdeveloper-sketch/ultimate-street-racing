shader_type sky;
#include "res://shaders/color.gdshaderinc"
#include "res://shaders/sky_common.gdshaderinc"

// No TIME here: it would make the engine re-render the reflection map every frame, which phones pay dearly for.
uniform float sky_time = 40.0;

void sky() {
	COLOR = out_col(sky_color(EYEDIR, sky_time));
}
