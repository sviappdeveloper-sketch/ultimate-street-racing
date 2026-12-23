shader_type sky;
#include "res://shaders/color.gdshaderinc"
#include "res://shaders/sky_common.gdshaderinc"

void sky() {
	COLOR = out_col(sky_color(EYEDIR, TIME));
}
